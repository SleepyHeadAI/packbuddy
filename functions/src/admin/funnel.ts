import { defineSecret, defineString } from 'firebase-functions/params';
import { onCall } from 'firebase-functions/v2/https';
import { fail, requireAdmin, requireObject } from '../core/guard';

/**
 * Paywall funnel for the web admin panel from PostHog (the app sends events only after analytics
 * consent). Set up once:
 *   firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY   # personal key, scope query:read
 *   POSTHOG_PROJECT_ID / POSTHOG_API_HOST in functions/.env.<project>
 */
const POSTHOG_API_KEY = defineSecret('POSTHOG_PERSONAL_API_KEY');
const POSTHOG_PROJECT_ID = defineString('POSTHOG_PROJECT_ID', { default: '' });
const POSTHOG_API_HOST = defineString('POSTHOG_API_HOST', { default: 'https://eu.posthog.com' });

/** Same event names as TelemetryService in the app. */
export const FUNNEL_EVENTS = ['paywall_viewed', 'purchase_started', 'purchase_completed'] as const;
export const FUNNEL_DAYS = [7, 30, 90] as const;

export function funnelQuery(days: number): string {
  const events = FUNNEL_EVENTS.map((e) => `'${e}'`).join(', ');
  return `SELECT event, count() AS total, count(DISTINCT person_id) AS persons FROM events ` +
    `WHERE event IN (${events}) AND timestamp >= now() - INTERVAL ${Math.trunc(days)} DAY GROUP BY event`;
}

export function parseFunnel(rows: unknown[][]): Array<{ event: string; total: number; persons: number }> {
  const byEvent = new Map(rows.map((r) => [String(r[0]), r]));
  return FUNNEL_EVENTS.map((event) => {
    const r = byEvent.get(event);
    return { event, total: Number(r?.[1] ?? 0) || 0, persons: Number(r?.[2] ?? 0) || 0 };
  });
}

/** Injection point; tests replace it. */
export const funnelDeps = {
  async hogql(query: string): Promise<unknown[][]> {
    const res = await fetch(`${POSTHOG_API_HOST.value()}/api/projects/${encodeURIComponent(POSTHOG_PROJECT_ID.value())}/query/`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${POSTHOG_API_KEY.value()}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({ query: { kind: 'HogQLQuery', query } }),
    });
    if (!res.ok) fail('unavailable', 'posthog_error', `PostHog ${res.status}`);
    const body = await res.json() as { results?: unknown[][] };
    return Array.isArray(body.results) ? body.results : [];
  },
  configured: () => isConfigured(POSTHOG_PROJECT_ID.value(), POSTHOG_API_KEY.value()),
};

/** The secret holds the placeholder `unset` until a real PostHog key is stored. */
export function isConfigured(projectId: string, apiKey: string): boolean {
  const key = apiKey.trim();
  return projectId.trim() !== '' && key !== '' && key !== 'unset';
}

export const adminPaywallFunnel = onCall({ secrets: [POSTHOG_API_KEY] }, async (req) => {
  requireAdmin(req);
  const days = Number(requireObject(req.data).days ?? 30);
  if (!(FUNNEL_DAYS as readonly number[]).includes(days)) fail('invalid-argument', 'invalid_days');
  if (!funnelDeps.configured()) return { days, configured: false, steps: [] };
  return { days, configured: true, steps: parseFunnel(await funnelDeps.hogql(funnelQuery(days))) };
});
