/** Remote Config parameter as returned by the `adminGetRemoteConfig` callable. */
export interface RcParam {
  key: string;
  group: string | null;
  value: string | null;
  valueType: 'STRING' | 'NUMBER' | 'BOOLEAN' | 'JSON';
  description: string;
  conditions: string[];
  bounds: { min: number; max: number } | null;
}

export interface RcChange {
  key: string;
  before: string | null;
  after: string;
  valueType: RcParam['valueType'];
  isNew: boolean;
  error: string | null;
}

/** Client mirror of functions `rcValueError` (the server validates again before publishing). */
export function rcValueError(valueType: RcParam['valueType'], value: string, bounds: RcParam['bounds']): string | null {
  if (bounds) {
    if (!/^-?\d+$/.test(value.trim())) return 'Tam sayı olmalı';
    const n = Number(value);
    return n < bounds.min || n > bounds.max ? `${bounds.min}–${bounds.max} aralığında olmalı` : null;
  }
  switch (valueType) {
    case 'BOOLEAN': return value === 'true' || value === 'false' ? null : 'Açık (true) ya da kapalı (false) olmalı';
    case 'NUMBER': return value.trim() !== '' && Number.isFinite(Number(value)) ? null : 'Sayı olmalı';
    case 'JSON':
      try {
        JSON.parse(value);
        return null;
      } catch {
        return 'Geçerli JSON değil';
      }
    default: return value.length <= 10_000 ? null : 'En fazla 10.000 karakter';
  }
}

/** Edited values that differ from the template (new keys included), each validated. */
export function rcDiff(params: RcParam[], edits: Record<string, string>): RcChange[] {
  const byKey = new Map(params.map((p) => [p.key, p]));
  return Object.entries(edits).flatMap(([key, after]) => {
    const p = byKey.get(key);
    const before = p?.value ?? null;
    if (p && before === after) return [];
    const valueType = p?.valueType ?? 'STRING';
    return [{ key, before, after, valueType, isNew: !p, error: rcValueError(valueType, after, p?.bounds ?? null) }];
  });
}
