import { RemoteConfigParameter, RemoteConfigParameterValue, RemoteConfigTemplate } from 'firebase-admin/remote-config';
import { onCall } from 'firebase-functions/v2/https';
import { deps } from '../core/deps';
import { LIMITS } from '../core/entitlement';
import { enforceRateLimit, fail, requireAdmin, requireObject, requireString } from '../core/guard';
import { writeAudit } from './audit';

const MB = 1024 * 1024;

/**
 * Integer bounds of the app's Remote Config parameters, same as `RemoteConfigService` in the app
 * (lib/core/services/remote_config_service.dart). Vault limits can only tighten the server caps.
 * Parameters not listed here are validated by their `valueType` only.
 */
export const RC_BOUNDS: Record<string, { min: number; max: number }> = {
  free_max_trips: { min: 0, max: 50 },
  free_max_active_trips: { min: 1, max: 50 },
  free_max_itinerary_activities_per_day: { min: 1, max: 100 },
  free_max_vault_docs: { min: 1, max: LIMITS.freeMaxVaultDocs },
  free_max_cloud_mb: { min: 1, max: LIMITS.freeMaxBytes / MB },
  max_single_file_mb: { min: 1, max: LIMITS.maxSingleFileBytes / MB },
  pro_max_cloud_gb: { min: 1, max: LIMITS.proMaxBytes / (1024 * MB) },
  update_min_build: { min: 0, max: 2_100_000_000 },
  update_recommended_build: { min: 0, max: 2_100_000_000 },
};

const VALUE_TYPES = ['STRING', 'NUMBER', 'BOOLEAN', 'JSON'] as const;
type ValueType = typeof VALUE_TYPES[number];
const KEY = /^[a-z][a-z0-9_]{0,99}$/;

/** Returns an error reason, or null when [value] is valid for the parameter. */
export function rcValueError(key: string, valueType: string, value: string): string | null {
  const bounds = RC_BOUNDS[key];
  if (bounds) {
    const n = Number(value);
    if (!/^-?\d+$/.test(value.trim()) || n < bounds.min || n > bounds.max) return 'out_of_bounds';
    return null;
  }
  switch (valueType) {
    case 'BOOLEAN': return value === 'true' || value === 'false' ? null : 'not_boolean';
    case 'NUMBER': return value.trim() !== '' && Number.isFinite(Number(value)) ? null : 'not_number';
    case 'JSON':
      try {
        JSON.parse(value);
        return null;
      } catch {
        return 'not_json';
      }
    default: return value.length <= 10_000 ? null : 'too_long';
  }
}

function explicit(v: RemoteConfigParameterValue | undefined): string | null {
  return v && 'value' in v ? v.value : null;
}

/** Top-level parameters and the ones inside parameter groups. */
function allParameters(t: RemoteConfigTemplate): Array<{ key: string; group: string | null; p: RemoteConfigParameter }> {
  const out = Object.entries(t.parameters ?? {}).map(([key, p]) => ({ key, group: null as string | null, p }));
  for (const [group, g] of Object.entries(t.parameterGroups ?? {})) {
    for (const [key, p] of Object.entries(g.parameters ?? {})) out.push({ key, group, p });
  }
  return out;
}

export const adminGetRemoteConfig = onCall(async (req) => {
  requireAdmin(req);
  const t = await deps.remoteConfig().getTemplate();
  return {
    etag: t.etag,
    version: t.version ? { number: t.version.versionNumber ?? null, updateTime: t.version.updateTime ?? null, updateUser: t.version.updateUser?.email ?? null } : null,
    parameters: allParameters(t).map(({ key, group, p }) => ({
      key,
      group,
      value: explicit(p.defaultValue),
      valueType: p.valueType ?? 'STRING',
      description: p.description ?? '',
      conditions: Object.keys(p.conditionalValues ?? {}),
      bounds: RC_BOUNDS[key] ?? null,
    })),
  };
});

/**
 * Publishes default-value changes. `etag` must be the one the admin reviewed (diff screen), so a
 * concurrent console edit is never overwritten. New keys need a `valueType`.
 */
export const adminPublishRemoteConfig = onCall(async (req) => {
  const admin = requireAdmin(req);
  const data = requireObject(req.data);
  const etag = requireString(data, 'etag', /^[\s\S]+$/, 256);
  const changes = Array.isArray(data.changes) ? data.changes : [];
  if (changes.length === 0 || changes.length > 50) fail('invalid-argument', 'invalid_changes');
  await enforceRateLimit(admin.uid, 'admin_rc_publish', 30, 3600);

  const rc = deps.remoteConfig();
  const t = await rc.getTemplate();
  if (t.etag !== etag) fail('aborted', 'stale_template');
  const existing = new Map(allParameters(t).map((e) => [e.key, e]));
  const diff: Array<{ key: string; before: string | null; after: string }> = [];

  for (const raw of changes) {
    if (!raw || typeof raw !== 'object') fail('invalid-argument', 'invalid_changes');
    const change = raw as Record<string, unknown>;
    const key = requireString(change, 'key', KEY, 100);
    if (typeof change.value !== 'string') fail('invalid-argument', 'invalid_value');
    const value = change.value;
    const found = existing.get(key);
    const valueType: ValueType = (found?.p.valueType as ValueType | undefined) ??
      (VALUE_TYPES.includes(change.valueType as ValueType) ? change.valueType as ValueType : 'STRING');
    if (!found && !VALUE_TYPES.includes(change.valueType as ValueType)) fail('invalid-argument', 'value_type_required');
    const error = rcValueError(key, valueType, value);
    if (error) fail('invalid-argument', `${key}:${error}`);

    if (found) {
      diff.push({ key, before: explicit(found.p.defaultValue), after: value });
      found.p.defaultValue = { value };
    } else {
      const description = typeof change.description === 'string' ? change.description.slice(0, 256) : '';
      t.parameters[key] = { defaultValue: { value }, valueType, ...(description ? { description } : {}) };
      diff.push({ key, before: null, after: value });
    }
  }

  const published = await rc.publishTemplate(t);
  await writeAudit(admin, {
    action: 'remote_config_publish',
    actionTitle: 'Remote Config yayınlandı',
    targetUid: 'remote_config',
    details: { changes: diff, versionNumber: published.version?.versionNumber ?? null },
  });
  return { etag: published.etag, versionNumber: published.version?.versionNumber ?? null };
});
