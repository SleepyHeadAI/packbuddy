import { useMemo, useState } from 'react';
import { ErrorNotice, InfoTip, Modal } from '../components/ui';
import { registryParams, TERMS } from '../config/featureRegistry';
import { callAdmin } from '../firebase';
import { fmtDate } from '../lib/format';
import { RcParam, rcDiff } from '../lib/rc';
import { useAsync } from '../lib/reads';

const declared = registryParams();
const meta = new Map(declared.map((d) => [d.key, d]));
const TYPES: Record<RcParam['valueType'], string> = { NUMBER: 'Sayı', BOOLEAN: 'Açık / kapalı', STRING: 'Metin', JSON: 'JSON' };

interface Template { etag: string; version: { number: string | null; updateTime: string | null; updateUser: string | null } | null; parameters: RcParam[] }

/**
 * Remote Config editor: every template parameter (current and future keys) plus the registry's
 * declared parameters that are not in the template yet. Publishing shows the diff first and sends
 * the reviewed ETag, so a concurrent console edit is never overwritten.
 */
export function RemoteConfigPage() {
  const { data, error, loading, reload } = useAsync(() => callAdmin<Template>('adminGetRemoteConfig'), []);
  const [edits, setEdits] = useState<Record<string, string>>({});
  const [reviewing, setReviewing] = useState(false);
  const [busy, setBusy] = useState(false);
  const [publishError, setPublishError] = useState<unknown>(null);
  const [done, setDone] = useState('');

  const params = useMemo(() => {
    const inTemplate = data?.parameters ?? [];
    const known = new Set(inTemplate.map((p) => p.key));
    const missing: RcParam[] = declared.filter((d) => !known.has(d.key)).map((d) => ({
      key: d.key, group: null, value: null, valueType: d.valueType, description: d.description, conditions: [], bounds: null,
    }));
    return [...inTemplate, ...missing];
  }, [data]);
  const inTemplate = new Set((data?.parameters ?? []).map((p) => p.key));
  // Registry parameters missing from the template are validated with their declared type and added on publish.
  const changes = rcDiff(params, edits).map((c) => ({ ...c, isNew: !inTemplate.has(c.key) }));
  const invalid = changes.some((c) => c.error);

  const publish = async () => {
    if (!data) return;
    setBusy(true);
    setPublishError(null);
    try {
      const res = await callAdmin<{ versionNumber: string | null }>('adminPublishRemoteConfig', {
        etag: data.etag,
        changes: changes.map((c) => ({ key: c.key, value: c.after, ...(c.isNew ? { valueType: c.valueType, description: meta.get(c.key)?.description ?? '' } : {}) })),
      });
      setDone(`Yayınlandı · sürüm ${res.versionNumber ?? '?'}. Uygulamalar ayarları bir sonraki yenilemede alır.`);
      setEdits({});
      setReviewing(false);
      reload();
    } catch (err) {
      setPublishError(err);
    } finally {
      setBusy(false);
    }
  };

  const value = (p: RcParam) => edits[p.key] ?? p.value ?? meta.get(p.key)?.defaultValue ?? '';
  const set = (p: RcParam, v: string) => setEdits((e) => ({ ...e, [p.key]: v }));

  return (
    <>
      <div className="section-head">
        <div><h1>Uzaktan Ayarlar<InfoTip label="Uzaktan Ayarlar" text={TERMS.remoteConfig} /></h1><p>Zorunlu güncelleme eşikleri, ücretsiz plan limitleri ve özellik anahtarları</p></div>
        <div className="row">
          {data?.version && <span className="pill">Sürüm <b>{data.version.number}</b> · {fmtDate(data.version.updateTime)}{data.version.updateUser ? ` · ${data.version.updateUser}` : ''}</span>}
          <button className="btn primary" disabled={!changes.length} onClick={() => setReviewing(true)}>Değişiklikleri incele ({changes.length})</button>
        </div>
      </div>
      {done && <div className="notice success" role="status">{done}</div>}
      <ErrorNotice error={error} />
      {loading && !data ? <span className="skeleton" style={{ width: '100%', height: 240 }} /> : (
        <div className="card">
          <div className="table-wrap">
            <table>
              <thead><tr><th>Parametre</th><th>Değer</th><th className="hide-sm">Açıklama</th></tr></thead>
              <tbody>
                {params.map((p) => {
                  const m = meta.get(p.key);
                  const present = inTemplate.has(p.key);
                  const err = edits[p.key] !== undefined ? rcDiff([p], { [p.key]: edits[p.key] })[0]?.error : null;
                  return (
                    <tr key={p.key}>
                      <td>
                        <b>{m?.label ?? p.key}</b> <code className="muted">{p.key}</code>
                        <div className="row" style={{ gap: 4, marginTop: 6 }}>
                          <span className="badge">{TYPES[p.valueType] ?? p.valueType}</span>
                          {p.bounds && <span className="badge">{p.bounds.min}–{p.bounds.max}</span>}
                          {!present && <span className="badge warning">Şablonda yok · yayınlayınca eklenir</span>}
                          {p.conditions.length > 0 && <span className="badge warning" title={p.conditions.join(', ')}>Koşullu değerler var</span>}
                          {p.group && <span className="badge" title="Parametre grubu">{p.group}</span>}
                        </div>
                      </td>
                      <td style={{ width: 280 }}>
                        {p.valueType === 'BOOLEAN' ? (
                          <label className="switch"><input type="checkbox" aria-label={p.key} checked={value(p) === 'true'} onChange={(e) => set(p, String(e.target.checked))} />{value(p) === 'true' ? 'Açık' : 'Kapalı'}</label>
                        ) : (
                          <input value={value(p)} aria-label={p.key} aria-invalid={!!err} onChange={(e) => set(p, e.target.value)}
                            inputMode={p.valueType === 'NUMBER' ? 'numeric' : undefined} />
                        )}
                        {err && <div className="error-text">{err}</div>}
                        {p.value === null && present && <div className="sub-line">Uygulama içi varsayılan kullanılıyor</div>}
                      </td>
                      <td className="hide-sm muted">{m?.description ?? p.description}</td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </div>
      )}
      <Modal open={reviewing} title="Uzaktan Ayarlar değişiklikleri" onClose={() => setReviewing(false)} footer={
        <><button className="btn" onClick={() => setReviewing(false)}>Vazgeç</button><button className="btn primary" disabled={invalid || busy || !changes.length} onClick={publish}>{busy ? 'Yayınlanıyor…' : 'Onayla ve yayınla'}</button></>
      }>
        <div className="table-wrap">
          <table>
            <thead><tr><th>Parametre</th><th>Önce</th><th>Sonra</th></tr></thead>
            <tbody>
              {changes.map((c) => (
                <tr key={c.key}>
                  <td><code>{c.key}</code>{c.isNew && <span className="badge warning" style={{ marginLeft: 6 }}>yeni</span>}</td>
                  <td className="mono">{c.before ?? '—'}</td>
                  <td className="mono">{c.after}{c.error && <div className="error-text">{c.error}</div>}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {changes.some((c) => params.find((p) => p.key === c.key)?.conditions.length) && <div className="notice warning small">Koşullu değerleri olan parametrelerde yalnızca varsayılan değer değişir.</div>}
        <p className="small muted">Yayın, incelediğiniz ayar sürümüne bağlıdır; bu arada Firebase konsolundan değişiklik yapıldıysa reddedilir. İşlem denetim kaydına yazılır.</p>
        <ErrorNotice error={publishError} />
      </Modal>
    </>
  );
}
