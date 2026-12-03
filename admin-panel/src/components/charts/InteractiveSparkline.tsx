import { useId, useState } from 'react';
import type { Row } from '../../lib/series';
import { areaPath, fmtBucket, linePath, nearestIndex, useWidth, valueAt } from './chartMath';

const HEIGHT = 44;
const PAD = 5;

/**
 * KPI-card mini chart: hovering (mouse, pen or a finger dragging) locks onto the nearest point and
 * shows its time and value ("29 Kas · 18 oturum"). Drawn only from ≥ 2 real points; a click on the
 * card (not handled here) opens the detail chart. The y axis starts at 0, so a flat line means a
 * flat metric, never a zoomed-in wiggle.
 */
export function InteractiveSparkline({ rows, format, noun }: { rows: Row[]; format: (v: number) => string; noun?: string }) {
  const id = useId();
  const [ref, width] = useWidth<HTMLDivElement>();
  const [hover, setHover] = useState<number | null>(null);
  const values = rows.map((r) => valueAt(r, 'value'));
  if (rows.length < 2 || values.filter((v) => v !== null).length < 2) return null;

  const max = Math.max(0, ...values.map((v) => v ?? 0));
  const x = (i: number) => (i / (rows.length - 1)) * width;
  const y = (v: number) => HEIGHT - PAD - (max > 0 ? (v / max) * (HEIGHT - 2 * PAD) : 0);
  const h = hover === null ? null : { i: hover, v: values[hover], label: rows[hover].label };
  const tipLeft = h ? Math.min(Math.max(x(h.i), 70), Math.max(70, width - 70)) : 0;

  return (
    <div
      ref={ref}
      className="spark"
      aria-hidden="true"
      onPointerMove={(e) => setHover(nearestIndex(e.clientX - e.currentTarget.getBoundingClientRect().left, width, rows.length))}
      onPointerLeave={() => setHover(null)}
    >
      {width > 0 && (
        <svg className="spark-plot" width={width} height={HEIGHT}>
          <defs>
            <linearGradient id={`sg${id}`} x1="0" y1="0" x2="0" y2="1">
              <stop offset="0%" style={{ stopColor: 'var(--series-1)', stopOpacity: 0.22 }} />
              <stop offset="100%" style={{ stopColor: 'var(--series-1)', stopOpacity: 0 }} />
            </linearGradient>
          </defs>
          <path d={areaPath(values, x, y, HEIGHT)} fill={`url(#sg${id})`} />
          <path d={linePath(values, x, y)} fill="none" stroke="var(--series-1)" strokeWidth={1.5} strokeLinejoin="round" />
          {h && (
            <>
              <line x1={x(h.i)} x2={x(h.i)} y1={0} y2={HEIGHT} stroke="var(--axis)" strokeDasharray="3 3" />
              {h.v !== null && <circle cx={x(h.i)} cy={y(h.v)} r={3.5} fill="var(--series-1)" stroke="var(--surface)" strokeWidth={2} />}
            </>
          )}
        </svg>
      )}
      {h && (
        <span className="spark-tip" style={{ left: tipLeft }}>
          {fmtBucket(h.label)} · {h.v === null ? 'veri yok' : `${format(h.v)}${noun ? ` ${noun}` : ''}`}
        </span>
      )}
    </div>
  );
}
