import { exportRows } from '../../lib/export';
import { PeriodKey, PERIODS, UNIT_AVERAGE } from '../../lib/period';
import type { Row } from '../../lib/series';
import { Icon, Modal } from '../ui';
import { fmtBucket, seriesStats, valueAt } from './chartMath';
import { InteractiveTrendChart } from './InteractiveTrendChart';

export interface MetricDetail {
  /** Metric name (title of the window, name of the series in the tip). */
  title: string;
  /** Buckets of the selected period: `value`, and `prev_value` / `prevLabel` one period earlier. */
  rows: Row[];
  period: PeriodKey;
  compare: boolean;
  format: (v: number) => string;
  integer: boolean;
  /** The period's own number when it is not the sum of the buckets (unique people, averages). */
  total?: { label: string; value: number | null };
  source: string;
  /** File name stem of the CSV. */
  file: string;
}

/** Full-size chart of one metric: summary strip, interactive chart, per-bucket table and CSV. Escape or a click outside closes it. */
export function MetricDetailModal({ detail, onClose }: { detail: MetricDetail | null; onClose: () => void }) {
  const d = detail;
  const stats = d ? seriesStats(d.rows) : null;
  const fmt = (v: number | null | undefined) => (v === null || v === undefined ? '—' : d!.format(v));
  const csv = () => d && exportRows(d.file, d.rows.map((r) => ({
    zaman: fmtBucket(r.label, true),
    deger: valueAt(r, 'value'),
    ...(d.compare ? { onceki_zaman: r.prevLabel ? fmtBucket(String(r.prevLabel), true) : '', onceki_deger: valueAt(r, 'prev_value') } : {}),
    zaman_iso: r.label,
  })), 'csv');
  return (
    <Modal open={d !== null} wide dismissable onClose={onClose}
      title={d ? <>{d.title}<span className="modal-sub"> · {PERIODS[d.period].span}</span></> : ''}
      footer={<><button className="btn" onClick={csv} disabled={!d?.rows.length}><Icon name="download" />CSV İndir</button><button className="btn primary" onClick={onClose}>Kapat</button></>}>
      {d && stats && (
        <>
          <div className="stat-strip">
            <div><span>{d.total?.label ?? 'Dönem toplamı'}</span><b>{fmt(d.total ? d.total.value : stats.total)}</b></div>
            <div><span>{UNIT_AVERAGE[PERIODS[d.period].unit]}</span><b>{fmt(stats.avg === null ? null : Math.round(stats.avg * 10) / 10)}</b></div>
            <div><span>En yüksek (zirve)</span><b>{fmt(stats.max?.value)}</b><small>{stats.max ? fmtBucket(stats.max.label, true) : ''}</small></div>
            <div><span>En düşük</span><b>{fmt(stats.min?.value)}</b><small>{stats.min ? fmtBucket(stats.min.label, true) : ''}</small></div>
          </div>
          {d.compare && (
            <div className="legend">
              <span><i className="swatch" style={{ background: 'var(--series-1)' }} />{PERIODS[d.period].span}</span>
              <span><i className="swatch dashed" />Önceki dönem ({PERIODS[d.period].prev}, kesikli)</span>
            </div>
          )}
          <InteractiveTrendChart rows={d.rows} keys={['value']} names={{ value: d.title }} compare={d.compare} label={d.title}
            format={d.format} integer={d.integer} height={320} />
          <div className="table-wrap" style={{ maxHeight: 300 }}>
            <table>
              <thead>
                <tr>
                  <th>Zaman</th><th className="num">Değer</th>
                  {d.compare && <><th>Önceki dönem</th><th className="num">Önceki değer</th></>}
                </tr>
              </thead>
              <tbody>
                {[...d.rows].reverse().map((r) => (
                  <tr key={r.label}>
                    <td>{fmtBucket(r.label, true)}</td>
                    <td className="num">{fmt(valueAt(r, 'value'))}</td>
                    {d.compare && <><td className="date">{r.prevLabel ? fmtBucket(String(r.prevLabel), true) : '—'}</td><td className="num">{fmt(valueAt(r, 'prev_value'))}</td></>}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="src">{d.source}</p>
        </>
      )}
    </Modal>
  );
}
