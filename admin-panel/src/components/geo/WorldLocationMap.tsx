import { PointerEvent, useMemo, useRef, useState } from 'react';
import type { GeoStats } from '../../data/posthog';
import { fmtNumber } from '../../lib/format';
import { countryName, flagEmoji, fmtShare } from '../../lib/geo';
import { WORLD_DOTS, WORLD_SHAPES, WORLD_VIEWBOX } from './worldShapes';

const { width: W, height: H } = WORLD_VIEWBOX;

/**
 * Accent mix for a share of 0–100 %. Square-root scale, so a 2 % country is still visible next to a
 * 90 % one; the legend marks 25 % at the middle of the ramp for that reason.
 */
const shade = (pct: number) => `color-mix(in srgb, var(--accent) ${Math.round(18 + 82 * Math.sqrt(Math.min(100, Math.max(0, pct)) / 100))}%, var(--surface-3))`;

interface Tip { code: string; x: number; y: number; left: boolean; up: boolean }

/**
 * World map (bundled Natural Earth outlines, no map server): countries with active people are shaded
 * by their share; hover or tap shows the country card. In the live view active countries pulse.
 */
export default function WorldLocationMap({ geo, live }: { geo: GeoStats; live: boolean }) {
  const byCode = useMemo(() => new Map(geo.countries.map((c) => [c.code, c])), [geo]);
  const wrap = useRef<HTMLDivElement>(null);
  const [tip, setTip] = useState<Tip | null>(null);

  const show = (e: PointerEvent<SVGSVGElement>) => {
    const code = (e.target as Element).getAttribute('data-code');
    const box = wrap.current?.getBoundingClientRect();
    if (!code || !byCode.has(code) || !box) return setTip(null);
    const x = e.clientX - box.left;
    const y = e.clientY - box.top;
    setTip({ code, x, y, left: x > box.width / 2, up: y > box.height / 2 });
  };

  const anchors = [...WORLD_SHAPES, ...WORLD_DOTS].filter((s) => s.code && byCode.has(s.code));
  const c = tip ? byCode.get(tip.code) : undefined;
  return (
    // A finger "leaves" right after the tap: only a mouse / pen leaving hides the card.
    <div className="geo-map" ref={wrap} onPointerLeave={(e) => e.pointerType !== 'touch' && setTip(null)}>
      <svg viewBox={`0 0 ${W} ${H}`} role="img" aria-label={`Dünya haritası: ${fmtNumber(geo.countries.length)} ülkede aktif kullanıcı. Ayrıntılar Liste görünümünde.`}
        onPointerMove={show} onPointerDown={show}>
        {WORLD_SHAPES.map((s, i) => {
          const hit = byCode.get(s.code);
          return (
            <path key={s.code || `land-${i}`} d={s.d} data-code={hit ? s.code : undefined}
              className={hit ? `on${tip?.code === s.code ? ' active' : ''}` : undefined} style={hit ? { fill: shade(hit.userSharePct) } : undefined} />
          );
        })}
        {WORLD_DOTS.map((s) => {
          const hit = byCode.get(s.code);
          return (
            <circle key={s.code} cx={s.cx} cy={s.cy} r={hit ? 4 : 1.6} data-code={hit ? s.code : undefined}
              className={hit ? `dot on${tip?.code === s.code ? ' active' : ''}` : 'dot'} style={hit ? { fill: shade(hit.userSharePct) } : undefined} />
          );
        })}
        {live && anchors.map((s) => (
          <g key={`ping-${s.code}`} className="ping" aria-hidden="true">
            <circle className="ping-ring" cx={s.cx} cy={s.cy} r={4} />
            <circle className="ping-core" cx={s.cx} cy={s.cy} r={2.6} />
          </g>
        ))}
      </svg>
      {tip && c && (
        <div className="chart-tip geo-tip" role="status" style={{
          left: tip.x, top: tip.y,
          transform: `translate(${tip.left ? 'calc(-100% - 14px)' : '14px'}, ${tip.up ? 'calc(-100% - 14px)' : '14px'})`,
        }}>
          <div className="tl"><span className="flag" aria-hidden="true">{flagEmoji(c.code)}</span> <b>{countryName(c.code, c.name)}</b></div>
          <div className="tr">Aktif kullanıcı<b>{fmtNumber(c.users)}</b></div>
          <div className="tr">Kullanıcı payı<b>{fmtShare(c.userSharePct)}</b></div>
          <div className="tr">Oturum<b>{fmtNumber(c.sessions)}</b></div>
          {c.topCities.length > 0 && <div className="geo-tip-cities">En aktif şehirler: {c.topCities.join(', ')}</div>}
        </div>
      )}
      <div className="geo-legend" aria-hidden="true">
        <span>%0</span>
        <span className="ramp"><i style={{ background: `linear-gradient(90deg, ${shade(0)}, ${shade(25)}, ${shade(100)})` }} /><em>%25</em></span>
        <span>%100</span>
      </div>
    </div>
  );
}
