import { Fragment, KeyboardEvent, useId, useState } from 'react';
import { fmtNumber } from '../../lib/format';
import type { Row } from '../../lib/series';
import { areaPath, fmtBucket, linePath, nearestIndex, niceTicks, SERIES_COLORS, tickIndexes, useWidth, valueAt } from './chartMath';

const M = { top: 10, right: 16, bottom: 28, left: 56 };
const compact = new Intl.NumberFormat('tr-TR', { notation: 'compact', maximumFractionDigits: 1 });

export interface TrendChartProps {
  rows: Row[];
  /** Series drawn in SERIES_COLORS order; `prev_<key>` is the same series one period earlier. */
  keys: string[];
  names: Record<string, string>;
  compare: boolean;
  /** Accessible name of the chart. */
  label: string;
  format?: (v: number) => string;
  height?: number;
  /** Integer y ticks (counts); off for averages and durations. */
  integer?: boolean;
}

/**
 * Time-series chart for analytics pages and the detail view: the current period as thick lines
 * (area under a single series), the previous period dashed. Pointer (mouse / pen / touch drag) or
 * the arrow keys move a vertical guide that shows both periods' values at once.
 */
export function InteractiveTrendChart({ rows, keys, names, compare, label, format = fmtNumber, height = 280, integer = true }: TrendChartProps) {
  const id = useId();
  const [ref, width] = useWidth<HTMLDivElement>();
  const [hover, setHover] = useState<number | null>(null);
  const n = rows.length;
  const plotW = Math.max(0, width - M.left - M.right);
  const plotH = height - M.top - M.bottom;
  const shown = compare ? keys.flatMap((k) => [k, `prev_${k}`]) : keys;
  const ticks = niceTicks(Math.max(0, ...rows.flatMap((r) => shown.map((k) => valueAt(r, k) ?? 0))), 4, integer);
  const yMax = ticks[ticks.length - 1];
  const x = (i: number) => (n <= 1 ? plotW / 2 : (i / (n - 1)) * plotW);
  const y = (v: number) => plotH - (v / yMax) * plotH;
  const tick = (v: number) => (v >= 10_000 ? compact.format(v) : format(v));
  const dots = n <= 31;

  const onKey = (e: KeyboardEvent) => {
    const next = { ArrowLeft: (hover ?? n) - 1, ArrowRight: (hover ?? -1) + 1, Home: 0, End: n - 1 }[e.key];
    if (next === undefined || !n) return;
    e.preventDefault();
    setHover(Math.max(0, Math.min(n - 1, next)));
  };

  const h = hover === null || !rows[hover] ? null : rows[hover];
  const right = hover !== null && x(hover) > plotW / 2;

  return (
    <div ref={ref} className="trend" style={{ height }} tabIndex={0} role="group"
      aria-label={`${label}: grafik. Değerleri okumak için sol / sağ ok tuşlarını kullanın; tüm veriler Tablo görünümünde.`}
      onKeyDown={onKey} onBlur={() => setHover(null)}>
      {width > 0 && n > 0 && (
        <svg width={width} height={height} aria-hidden="true"
          onPointerMove={(e) => setHover(nearestIndex(e.clientX - e.currentTarget.getBoundingClientRect().left - M.left, plotW, n))}
          onPointerLeave={() => setHover(null)}>
          <defs>
            <linearGradient id={`tg${id}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" style={{ stopColor: SERIES_COLORS[0], stopOpacity: 0.24 }} />
              <stop offset="100%" style={{ stopColor: SERIES_COLORS[0], stopOpacity: 0 }} />
            </linearGradient>
          </defs>
          <g transform={`translate(${M.left},${M.top})`}>
            {ticks.map((t) => (
              <g key={t}>
                <line x1={0} x2={plotW} y1={y(t)} y2={y(t)} stroke={t === 0 ? 'var(--axis)' : 'var(--grid)'} />
                <text className="axis-t" x={-10} y={y(t)} dy="0.32em" textAnchor="end">{tick(t)}</text>
              </g>
            ))}
            {tickIndexes(n, Math.max(2, Math.min(7, Math.floor(plotW / 72)))).map((i) => (
              <text key={i} className="axis-t" x={x(i)} y={plotH + 19} textAnchor={n > 1 && i === 0 ? 'start' : n > 1 && i === n - 1 ? 'end' : 'middle'}>
                {fmtBucket(rows[i].label)}
              </text>
            ))}
            {keys.length === 1 && <path d={areaPath(rows.map((r) => valueAt(r, keys[0])), x, y, plotH)} fill={`url(#tg${id})`} />}
            {compare && keys.map((k, i) => (
              <path key={`p${k}`} d={linePath(rows.map((r) => valueAt(r, `prev_${k}`)), x, y)} fill="none"
                stroke={SERIES_COLORS[i]} strokeOpacity={0.5} strokeWidth={1.5} strokeDasharray="5 4" />
            ))}
            {keys.map((k, i) => {
              const vs = rows.map((r) => valueAt(r, k));
              return (
                <g key={k}>
                  <path d={linePath(vs, x, y)} fill="none" stroke={SERIES_COLORS[i]} strokeWidth={2.5} strokeLinejoin="round" strokeLinecap="round" />
                  {dots && vs.map((v, j) => v !== null && <circle key={j} cx={x(j)} cy={y(v)} r={2.5} fill={SERIES_COLORS[i]} />)}
                </g>
              );
            })}
            {hover !== null && h && (
              <>
                <line x1={x(hover)} x2={x(hover)} y1={0} y2={plotH} stroke="var(--ink-3)" strokeDasharray="4 4" />
                {keys.map((k, i) => {
                  const v = valueAt(h, k);
                  const pv = compare ? valueAt(h, `prev_${k}`) : null;
                  return (
                    <Fragment key={k}>
                      {pv !== null && <circle cx={x(hover)} cy={y(pv)} r={3.5} fill="var(--surface)" stroke={SERIES_COLORS[i]} strokeWidth={1.5} />}
                      {v !== null && <circle cx={x(hover)} cy={y(v)} r={5} fill={SERIES_COLORS[i]} stroke="var(--surface)" strokeWidth={2} />}
                    </Fragment>
                  );
                })}
              </>
            )}
            <rect width={plotW} height={plotH} fill="transparent" />
          </g>
        </svg>
      )}
      {hover !== null && h && (
        <div className={`chart-tip floating${right ? ' left' : ''}`} style={{ left: M.left + x(hover) + (right ? -14 : 14) }}>
          <div className="tl">{fmtBucket(h.label, true)}</div>
          {keys.map((k, i) => {
            const v = valueAt(h, k);
            const pv = valueAt(h, `prev_${k}`);
            return (
              <Fragment key={k}>
                <div className="tr"><span className="swatch" style={{ background: SERIES_COLORS[i] }} />{names[k] ?? k}<b>{v === null ? '—' : format(v)}</b></div>
                {compare && (
                  <div className="tr prev">
                    <span className="swatch dashed" style={{ borderColor: SERIES_COLORS[i] }} />Önceki · {fmtBucket(String(h.prevLabel ?? ''), true)}<b>{pv === null ? '—' : format(pv)}</b>
                  </div>
                )}
              </Fragment>
            );
          })}
        </div>
      )}
    </div>
  );
}
