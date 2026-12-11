/**
 * K8: the paywall funnel split by entry point. The rows come with the `adminPaywallFunnel`
 * callable answer (PostHog), so this costs no Firestore read and stays outside the reads.ts budget.
 */

/** One paywall event per `trigger_source` × `feature_key` (functions/src/admin/funnel.ts BreakdownRow). */
export interface BreakdownRow { event: string; triggerSource: string; featureKey: string; total: number; persons: number }

export type BreakdownBy = 'triggerSource' | 'featureKey';

/** Unique people per paywall step for one entry point or highlighted feature. */
export interface FunnelSplit {
  key: string;
  viewed: number;
  started: number;
  completed: number;
  dismissed: number;
  failed: number;
  cancelled: number;
  /** Completed / viewed in percent with one decimal; null without a paywall view. */
  conversionPct: number | null;
}

type Step = Exclude<keyof FunnelSplit, 'key' | 'conversionPct'>;
const STEP_OF: Record<string, Step> = {
  paywall_viewed: 'viewed',
  purchase_started: 'started',
  purchase_completed: 'completed',
  paywall_dismissed: 'dismissed',
  purchase_failed: 'failed',
  purchase_cancelled: 'cancelled',
};

/** Turkish names of the app's `trigger_source` / `feature_key` values (PaywallSheet.show callers). */
export const SOURCE_NAMES: Record<string, string> = {
  settings: 'Ayarlar',
  trip_limit: 'Seyahat limiti',
  vault_limit: 'Kasa limiti',
  itinerary_limit: 'Plan limiti',
  theme_locked: 'Kilitli tema',
  story_theme_locked: 'Hikâye teması',
  story_layout_locked: 'Hikâye düzeni',
  widget_theme_locked: 'Widget teması',
  export_locked: 'Dışa aktarma',
  none: 'Belirtilmemiş',
  unknown: 'Bilinmiyor (eski sürüm)',
};

/**
 * One row per entry point (or feature), most viewed first.
 * shortcut: people are summed over the other dimension, so someone who saw the paywall from two
 * features counts twice in one entry point; query PostHog per dimension if that ever matters.
 */
export function splitFunnel(rows: BreakdownRow[], by: BreakdownBy): FunnelSplit[] {
  const out = new Map<string, FunnelSplit>();
  for (const r of rows) {
    const step = STEP_OF[r.event];
    if (!step) continue;
    const key = r[by];
    const split = out.get(key) ?? { key, viewed: 0, started: 0, completed: 0, dismissed: 0, failed: 0, cancelled: 0, conversionPct: null };
    split[step] += r.persons;
    out.set(key, split);
  }
  return [...out.values()]
    .map((s) => ({ ...s, conversionPct: s.viewed ? Math.round((s.completed / s.viewed) * 1000) / 10 : null }))
    .sort((a, b) => b.viewed - a.viewed || b.completed - a.completed || a.key.localeCompare(b.key));
}
