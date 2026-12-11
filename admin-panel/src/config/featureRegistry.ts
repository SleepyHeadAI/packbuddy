import type { WhereFilterOp } from 'firebase/firestore';

/**
 * Declarative feature registry. One entry = KPI cards + charts on its analytics page (and on the
 * overview when `overview: true`) + Remote Config controls on the Remote Config page.
 * See admin-panel/README.md → "Yeni özellik / metrik ekleme".
 *
 * Value sources (Blaze-safe by construction):
 *  - { live }      server-side count() / sum() / average() over a filtered collection (cached, Yenile);
 *                  `anyOf` = OR of single-field filters, `less` = another count subtracted (still no scan)
 *  - { stat }      a number in the nightly summary doc `admin_stats/latest` (1 read for all)
 *  - { statSum }   the sum of a summary distribution (e.g. every subscription state)
 *  - { period }    a summary daily series over the selected period vs the period before (no extra read)
 *  - { posthog }   app analytics from PostHog via the `adminPaywallFunnel` callable (no Firestore read)
 * `hint` is the plain-Turkish meaning shown in the (i) tip next to a card title.
 * A KPI card draws a sparkline (and opens the detail chart) only from a real time series: PostHog
 * values, `period` flows, or `history`. Nightly stock snapshots (`trend`) feed the change badge only.
 */
export type Section = 'growth' | 'revenue' | 'usage' | 'health';

/** Values resolved when the query runs (date cutoffs move with time). */
export type Dyn = { isoDaysAgo: number } | { tsDaysAgo: number } | { nowIso: true };
export type Clause = readonly [field: string, op: WhereFilterOp, value: string | number | boolean | Dyn];

export interface LiveMetric {
  live: string;
  where?: readonly Clause[];
  /** OR of single-field filters: each needs only its automatic single-field index. */
  anyOf?: readonly Clause[];
  /** Count subtracted from this one (e.g. expired grants). */
  less?: LiveMetric;
  sum?: string;
  avg?: string;
}
export interface StatValue { stat: string }
export interface StatSum { statSum: string }
export interface PeriodValue { period: SeriesKey }
export interface PosthogValue { posthog: 'users' | 'sessions' | 'avgSessionSeconds' | 'avgDailyUsers' | 'retention' }
export type FirestoreValue = LiveMetric | StatValue | StatSum;
export type ValueSpec = FirestoreValue | PeriodValue | PosthogValue;

export interface KpiDef {
  id: string;
  label: string;
  value: ValueSpec;
  /** Denominator: the card shows the share next to the number. */
  of?: FirestoreValue;
  /** Nightly summary series behind the change badge and comparison text (day periods only). */
  trend?: SeriesKey;
  /** PostHog series behind the sparkline and the detail chart of a Firestore number. */
  history?: { posthog: 'users' | 'sessions' | 'avgSessionSeconds' };
  format?: 'number' | 'bytes' | 'decimal' | 'duration' | 'percent' | 'usd';
  hint?: string;
  overview?: boolean;
}

export type SeriesKey = 'signups' | 'trips' | 'dau' | 'wau' | 'mau' | 'pro';
export type Labels = Record<string, string> | 'language' | 'region';

export type ChartSource =
  | { dist: string; labels?: Labels; top?: number }
  | { series: readonly SeriesKey[] }
  | { buckets: ReadonlyArray<{ label: string; value: LiveMetric }> }
  | { posthog: 'activity' | 'events' | 'screens' }
  | { funnel: true }
  /** The active-location module (map / bars / list) from PostHog `geoStats`; it has its own period tabs. */
  | { geo: true };

export interface ChartDef {
  id: string;
  title: string;
  subtitle?: string;
  hint?: string;
  kind: 'bar' | 'line' | 'area' | 'funnel' | 'map';
  source: ChartSource;
  /** Summary data the app writes only for users with analytics consent (the source note says so). */
  consentOnly?: boolean;
  overview?: boolean;
  wide?: boolean;
}

/** Remote Config parameter the app reads; BOOLEAN ones render as feature-flag switches. */
export interface ParamDef {
  key: string;
  label: string;
  valueType: 'NUMBER' | 'BOOLEAN' | 'STRING' | 'JSON';
  defaultValue: string;
  description: string;
}

export interface FeatureDef {
  id: string;
  section: Section;
  title: string;
  description?: string;
  kpis?: readonly KpiDef[];
  charts?: readonly ChartDef[];
  params?: readonly ParamDef[];
}

/** Plain-Turkish meaning of the panel's terms, shown in (i) tips. */
/** functions/src/core/app.ts LIST_PRICES: the revenue cards are estimates in USD. */
const REVENUE_BASIS = 'Tahmini: Google Play abone başına fiyat bildirmez; hesap, liste fiyatı (aylık $0,99 · yıllık $4,99, gece özeti) ile yapılır ve bölgesel fiyat / kampanyaları içermez.';

export const TERMS = {
  dau: 'DAU (Günlük Aktif Kullanıcı): son 24 saatte uygulamayı açan tekil kişi sayısı.',
  wau: 'WAU (Haftalık Aktif Kullanıcı): son 7 günde uygulamayı kullanan tekil kişi sayısı.',
  mau: 'MAU (Aylık Aktif Kullanıcı): son 30 günde uygulamayı kullanan tekil kişi sayısı.',
  paywall: 'Paywall (Pro Satın Alma Ekranı): kullanıcıların Pro üyelik teklifini gördüğü ve satın almaya geçtiği ekran.',
  remoteConfig: 'Remote Config (Uzaktan Ayarlar): mağaza güncellemesi gerektirmeden uzaktan değiştirilen uygulama ayarları.',
  sessionDuration: 'Oturum Süresi: kullanıcının uygulamayı açıp kapatana kadar geçirdiği ortalama süre (örn. 3 dk 46 sn).',
  retention: 'Tutunma Oranı (Retention): kayıt olduktan sonra uygulamaya tekrar geri dönen kullanıcı oranı. Burada: önceki dönemde ilk kez görülen kişilerden bu dönem yeniden gelenlerin payı.',
  session: 'Oturum: uygulamanın açılışından kapanışına kadar süren tek bir kullanım. Aynı kişi gün içinde birden çok oturum açabilir.',
  activeUser: 'Aktif kullanıcı: seçili dönemde uygulamada en az bir işlem yapan tekil kişi.',
} as const;

export const SECTIONS: Record<Section, { title: string; description: string }> = {
  growth: { title: 'Büyüme', description: 'Kullanıcılar, uygulama içi etkinlik, platform / sürüm ve kayıp' },
  revenue: { title: 'Gelir & Pro', description: 'Abonelikler, plan kırılımı, deneme / iptal / iade ve Pro satın alma hunisi' },
  usage: { title: 'Kullanım', description: 'En çok kullanılan özellikler ve ekranlar, seyahat, bütçe, bavul, aktivite ve Kasa' },
  health: { title: 'Sağlık & Uyum', description: 'Rıza oranları, moderasyon, teslimat ve sistem özeti' },
};

const USERS = { live: 'users' } as const;
/**
 * Pro right now, as one live count (no nightly summary): an admin grant or an active Play subscription
 * (one OR query, each matching user once), minus time-limited grants that ran out — the panel's
 * revoke sets `proExpiresAt` to null, so a past date means an expired grant still flagged.
 * shortcut: misses users with only a legacy flag (isPremium/isPro/pro without adminGrantedPro) and
 * subtracts an expired grant whose owner later bought Play; both are 0 today (the panel writes all
 * flags together). Upgrade to a composite-index query if either shows up in the nightly `rates.pro`.
 */
const PRO_NOW: LiveMetric = {
  live: 'users',
  anyOf: [['adminGrantedPro', '==', true], ['playSubscription.active', '==', true]],
  less: { live: 'users', where: [['proExpiresAt', '<', { tsDaysAgo: 0 }]] },
};
export const STATE_LABELS: Record<string, string> = {
  ACTIVE: 'Aktif', CANCELED: 'İptal (dönem sonuna kadar)', IN_GRACE_PERIOD: 'Ödeme ek süresi', ON_HOLD: 'Askıda',
  PAUSED: 'Duraklatıldı', EXPIRED: 'Süresi doldu', VOIDED: 'İade / iptal edildi', PENDING: 'Beklemede', UNKNOWN: 'Bilinmiyor',
};
/** Raw category keys the app stores (lower-cased by the nightly summary) → Turkish. */
const TRANSPORT = {
  plane: 'Uçak', flight: 'Uçak', car: 'Araba', train: 'Tren', bus: 'Otobüs', ship: 'Gemi', ferry: 'Feribot', boat: 'Tekne',
  walking: 'Yürüyüş', bike: 'Bisiklet', bicycle: 'Bisiklet', motorcycle: 'Motosiklet', mixed: 'Karma',
};
const ACTIVITY = { sightseeing: 'Gezi', food: 'Yeme-içme', transit: 'Ulaşım', activity: 'Etkinlik', lodging: 'Konaklama', shopping: 'Alışveriş' };
const VAULT = {
  passport: 'Pasaport', ticket: 'Bilet', tickets: 'Bilet', booking: 'Rezervasyon', accommodation: 'Konaklama', health: 'Sağlık',
  insurance: 'Sigorta', privatephotos: 'Özel fotoğraflar', visa: 'Vize', id: 'Kimlik',
};
const RESTRICTIONS: Record<string, string> = {
  ban_temporary: 'Geçici engel', ban_permanent: 'Kalıcı engel', restrict_trip_create: 'Kısıt: seyahat oluşturma',
  restrict_expense_add: 'Kısıt: harcama', restrict_vault_upload: 'Kısıt: kasa yükleme', restrict_cloud_sync: 'Kısıt: bulut eşitleme',
  restrict_checklist_manage: 'Kısıt: bavul', restrict_travel_map_edit: 'Kısıt: harita', restrict_trip_share: 'Kısıt: paylaşım',
  restrict_export_data: 'Kısıt: dışa aktarma', restrict_ai_features: 'Kısıt: yapay zekâ',
};

export const featureRegistry: readonly FeatureDef[] = [
  // ---- Büyüme --------------------------------------------------------------------------------
  {
    id: 'users', section: 'growth', title: 'Kullanıcılar & etkinlik',
    kpis: [
      { id: 'totalUsers', label: 'Toplam kullanıcı', value: USERS, overview: true, hint: 'Hesabı bulunan tüm kullanıcılar (silinen hesaplar hariç).' },
      { id: 'dau', label: 'Günlük aktif kullanıcı (DAU)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 1 }]] }, of: USERS, trend: 'dau', history: { posthog: 'users' }, overview: true, hint: `${TERMS.dau} Sayı Firestore’dan canlı; değişim rozeti gece özetinin günlük ortalamasını önceki dönemle karşılaştırır; grafik PostHog’un gün/saat bazlı aktif kullanıcı serisidir.` },
      { id: 'wau', label: 'Haftalık aktif kullanıcı (WAU)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 7 }]] }, of: USERS, trend: 'wau', hint: TERMS.wau },
      { id: 'mau', label: 'Aylık aktif kullanıcı (MAU)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 30 }]] }, of: USERS, trend: 'mau', overview: true, hint: TERMS.mau },
      { id: 'signupsPeriod', label: 'Yeni kayıt · seçili dönem', value: { period: 'signups' }, overview: true, hint: 'Seçili dönemde (ör. son 7 gün) hesap açan kişi sayısı, önceki aynı uzunluktaki dönemle karşılaştırılır. Gece özetinden gelir; bugünün kayıtları gece 03:30 özetiyle eklenir.' },
      { id: 'signups7', label: 'Yeni kayıt (son 7 gün)', value: { live: 'users', where: [['createdAt', '>=', { isoDaysAgo: 7 }]] }, hint: 'Şu andan geriye son 7 günde hesap açan kişi sayısı; canlı sayım.' },
      { id: 'signups30', label: 'Yeni kayıt (son 30 gün)', value: { live: 'users', where: [['createdAt', '>=', { isoDaysAgo: 30 }]] }, hint: 'Şu andan geriye son 30 günde hesap açan kişi sayısı; canlı sayım.' },
      { id: 'verified', label: 'E-postası doğrulanmış', value: { live: 'users', where: [['emailVerified', '==', true]] }, of: USERS, hint: 'E-posta adresini doğrulama bağlantısıyla onaylamış kullanıcılar.' },
      { id: 'inactive150', label: '150+ gün inaktif', value: { live: 'users', where: [['lastActiveAt', '<', { isoDaysAgo: 150 }]] }, of: USERS, hint: '150 günden uzun süredir uygulamayı açmayan kullanıcılar. İnaktiflik politikası: 150. günden itibaren haftalık uyarı e-postası, 180. günde hesap silinir.' },
    ],
    charts: [
      { id: 'signupsSeries', title: 'Yeni kayıtlar', hint: 'Gün gün yeni açılan hesaplar. Kesikli çizgi, önceki dönemin aynı günlerini gösterir.', kind: 'area', source: { series: ['signups'] }, overview: true, wide: true },
      { id: 'activitySeries', title: 'Günlük / haftalık / aylık aktif kullanıcı', subtitle: 'Gece özetinden günlük anlık görüntüler', hint: `${TERMS.dau} ${TERMS.wau} ${TERMS.mau}`, kind: 'line', source: { series: ['dau', 'wau', 'mau'] }, overview: true, wide: true },
    ],
  },
  {
    id: 'appActivity', section: 'growth', title: 'Uygulama içi etkinlik (PostHog)',
    kpis: [
      { id: 'phUsers', label: 'Aktif kullanıcı', value: { posthog: 'users' }, overview: true, hint: TERMS.activeUser },
      { id: 'phAvgDaily', label: 'Günlük ortalama aktif kullanıcı', value: { posthog: 'avgDailyUsers' }, format: 'decimal', hint: 'Seçili dönemdeki her günün tekil aktif kullanıcı sayısının ortalaması.' },
      { id: 'phSessions', label: 'Oturum', value: { posthog: 'sessions' }, overview: true, hint: TERMS.session },
      { id: 'phAvgSession', label: 'Ortalama oturum süresi', value: { posthog: 'avgSessionSeconds' }, format: 'duration', overview: true, hint: TERMS.sessionDuration },
      { id: 'phRetention', label: 'Tutunma oranı', value: { posthog: 'retention' }, format: 'percent', overview: true, hint: TERMS.retention },
    ],
    charts: [
      { id: 'phActivity', title: 'Aktif kullanıcı ve oturum', hint: `${TERMS.activeUser} ${TERMS.session} Kesikli çizgiler önceki dönemdir.`, kind: 'line', source: { posthog: 'activity' }, overview: true, wide: true },
    ],
  },
  {
    id: 'location', section: 'growth', title: 'Konum',
    charts: [
      {
        id: 'activeLocations', title: 'Aktif Konum İstatistikleri (Gerçek Bağlantı Konumu)', kind: 'map', source: { geo: true }, wide: true,
        hint: 'Kullanıcıların profilinde seçtiği ülke yerine, uygulamaya bağlandıkları andaki gerçek IP tabanlı şehir ve ülke konumunu gösterir. Kaynak: PostHog (Analitik onayı veren kullanıcılar).',
      },
      { id: 'homeCountry', title: 'Ülke (profil)', hint: 'Kullanıcının profilinde seçtiği ülke.', kind: 'bar', source: { dist: 'homeCountry', labels: 'region', top: 15 } },
    ],
  },
  {
    id: 'platform', section: 'growth', title: 'Platform & uygulama sürümü',
    kpis: [
      { id: 'belowMin', label: 'Zorunlu güncellemenin altında', value: { stat: 'rates.belowMinBuild' }, of: { stat: 'rates.knownBuild' }, hint: 'Uygulama sürümü, Uzaktan Ayarlar’daki zorunlu güncelleme eşiğinin altında kalan kullanıcılar; güncellemeden uygulamayı kullanamazlar. Oran, sürümü bilinen kullanıcılara göredir.' },
      { id: 'belowRecommended', label: 'Önerilen sürümün altında', value: { stat: 'rates.belowRecommendedBuild' }, of: { stat: 'rates.knownBuild' }, hint: 'Önerilen güncelleme eşiğinin altında kalan kullanıcılar; uygulama güncellemeyi önerir ama zorlamaz.' },
    ],
    charts: [
      { id: 'platform', title: 'Platform dağılımı', hint: 'Kullanıcıların uygulamayı en son açtığı cihaz platformu.', kind: 'bar', source: { dist: 'platform', labels: { android: 'Android', ios: 'iOS', web: 'Web' } }, overview: true },
      { id: 'appVersion', title: 'Uygulama sürümleri', hint: 'Cihazlarda kurulu uygulama sürümü (en çok kullanılan 12).', kind: 'bar', source: { dist: 'appVersion', top: 12 } },
      { id: 'language', title: 'Uygulama dili', kind: 'bar', source: { dist: 'language', labels: 'language', top: 20 } },
      { id: 'theme', title: 'Tema tercihi', kind: 'bar', source: { dist: 'theme', labels: { light: 'Açık', dark: 'Koyu', system: 'Sistem' } } },
    ],
  },
  {
    id: 'churn', section: 'growth', title: 'Silinen hesaplar (anonim arşiv)',
    kpis: [
      { id: 'deletedTotal', label: 'Silinen hesap', value: { live: 'deleted_accounts_archive' }, hint: 'Bugüne kadar silinen hesaplar. Arşivde kişisel veri yoktur, yalnızca anonim özet bilgiler kalır.' },
      { id: 'deleted30', label: 'Son 30 günde silinen', value: { live: 'deleted_accounts_archive', where: [['deletedAt', '>=', { tsDaysAgo: 30 }]] } },
      { id: 'deletedAvgTrips', label: 'Silmeden önce ort. seyahat', value: { live: 'deleted_accounts_archive', avg: 'tripCount' }, format: 'decimal', hint: 'Silinen hesapların silinmeden önce oluşturduğu ortalama seyahat sayısı.' },
      { id: 'deletedAvgAge', label: 'Ort. hesap yaşı (gün)', value: { live: 'deleted_accounts_archive', avg: 'accountAgeDays' }, format: 'decimal', hint: 'Hesabın açılışından silinmesine kadar geçen ortalama gün.' },
      { id: 'deletedPro', label: 'Silinenlerde Pro', value: { live: 'deleted_accounts_archive', where: [['isPro', '==', true]] }, of: { live: 'deleted_accounts_archive' }, hint: 'Silindiği anda Pro üyeliği olan hesaplar.' },
    ],
    charts: [
      { id: 'deletedLocale', title: 'Silinen hesapların dili', kind: 'bar', source: { dist: 'deletedLocale', labels: 'language' } },
    ],
  },

  // ---- Gelir -----------------------------------------------------------------------------------
  {
    id: 'pro', section: 'revenue', title: 'Pro abonelikler',
    kpis: [
      { id: 'pro', label: 'Pro kullanıcı', value: PRO_NOW, of: USERS, trend: 'pro', overview: true, hint: 'Pro üyeliği olan kullanıcılar: aktif Google Play aboneliği veya yöneticinin tanımladığı (süresi dolmamış) Pro. Firestore’dan anlık sayılır; panelden Pro verildiğinde hemen güncellenir. Değişim rozeti, gece özetindeki günlük ortalamayı önceki dönemle karşılaştırır.' },
      { id: 'playActive', label: 'Aktif Google Play abonesi', value: { live: 'users', where: [['playSubscription.active', '==', true]] }, overview: true, hint: 'Google Play üzerinden ücretli aboneliği şu an geçerli olan kullanıcılar.' },
      { id: 'monthly', label: 'Aylık plan', value: { live: 'users', where: [['playSubscription.active', '==', true], ['playSubscription.productId', '==', 'packbuddy_pro_monthly']] }, overview: true, hint: 'Aktif aboneliği aylık Pro planı olanlar.' },
      { id: 'annual', label: 'Yıllık plan', value: { live: 'users', where: [['playSubscription.active', '==', true], ['playSubscription.productId', '==', 'packbuddy_pro_annual']] }, overview: true, hint: 'Aktif aboneliği yıllık Pro planı olanlar.' },
      { id: 'adminGranted', label: 'Yönetici tanımlı Pro', value: { live: 'users', where: [['adminGrantedPro', '==', true]] }, hint: 'Destek amacıyla bu panelden ücretsiz Pro verilen kullanıcılar.' },
      { id: 'trial', label: 'Deneme süresinde', value: { stat: 'rates.inTrial' }, of: { stat: 'rates.playActive' }, hint: 'Ücretsiz deneme dönemindeki aboneler; oran aktif abonelere göredir.' },
      { id: 'autoRenew', label: 'Otomatik yenileme açık', value: { stat: 'rates.autoRenewing' }, of: { stat: 'rates.playActive' }, hint: 'Dönem sonunda aboneliği kendiliğinden yenilenecek aboneler.' },
      { id: 'canceled', label: 'İptal oranı', value: { stat: 'dist.subscriptionState.CANCELED' }, of: { statSum: 'dist.subscriptionState' }, hint: 'Aboneliğini iptal etmiş ama ödenmiş dönemi henüz bitmemiş kullanıcıların tüm abonelik kayıtlarına oranı.' },
      { id: 'refunded', label: 'İade oranı', value: { stat: 'dist.subscriptionState.VOIDED' }, of: { statSum: 'dist.subscriptionState' }, hint: 'Ödemesi iade edilen veya geçersiz sayılan aboneliklerin oranı.' },
      { id: 'onHold', label: 'Askıda / ek süre', value: { stat: 'dist.subscriptionState.ON_HOLD' }, of: { statSum: 'dist.subscriptionState' }, hint: 'Ödemesi alınamadığı için askıya alınan abonelikler.' },
      { id: 'mrr', label: 'Tahmini MRR', value: { stat: 'revenue.mrr' }, format: 'usd', overview: true, hint: `${REVENUE_BASIS} Aylık tekrarlayan gelir: ücret ödeyen aylık aboneler × aylık fiyat + yıllık aboneler × yıllık fiyat / 12. Deneme süresindekiler sayılmaz.` },
      { id: 'arr', label: 'Tahmini ARR', value: { stat: 'revenue.arr' }, format: 'usd', hint: `${REVENUE_BASIS} Yıllık tekrarlayan gelir = 12 × MRR.` },
      { id: 'net30', label: 'Net gelir · 30 gün', value: { stat: 'revenue.net30' }, format: 'usd', overview: true, hint: `${REVENUE_BASIS} Son 30 günün MRR’ından aynı dönemde iade edilen (Play: VOIDED) ödemeler düşülür, kalan tutardan Google Play’in %15 payı çıkarılır.` },
      { id: 'refunds30', label: 'İade · 30 gün', value: { stat: 'revenue.refunds30' }, format: 'usd', hint: `${REVENUE_BASIS} Son 30 günde iade edilen aboneliklerin liste fiyatı toplamı.` },
    ],
    charts: [
      { id: 'funnel', title: 'Pro satın alma hunisi (paywall)', subtitle: 'Pro ekranını görenlerden satın almayı tamamlayanlara', hint: `${TERMS.paywall} Her adımdaki tekil kişi sayısı ve bir önceki adıma göre dönüşüm yüzdesi.`, kind: 'funnel', source: { funnel: true }, overview: true, wide: true },
      { id: 'plan', title: 'Ücretsiz / Pro plan kırılımı', hint: 'Kullanıcıların şu anki planı.', kind: 'bar', source: { dist: 'plan', labels: { free: 'Ücretsiz', monthly: 'Pro aylık', annual: 'Pro yıllık', admin_granted: 'Pro (yönetici)' } }, overview: true },
      { id: 'subscriptionState', title: 'Google Play abonelik durumları', hint: 'Google Play’in bildirdiği son abonelik durumu.', kind: 'bar', source: { dist: 'subscriptionState', labels: STATE_LABELS } },
      { id: 'proSeries', title: 'Pro kullanıcı sayısı', hint: 'Her gece alınan Pro kullanıcı sayısı. Kesikli çizgi önceki dönemdir.', kind: 'line', source: { series: ['pro'] } },
    ],
  },

  // ---- Kullanım --------------------------------------------------------------------------------
  {
    id: 'appFeatures', section: 'usage', title: 'Özellik ve ekran kullanımı (PostHog)',
    charts: [
      { id: 'phEvents', title: 'En çok kullanılan özellikler & olaylar', hint: 'Seçili dönemde uygulamada yapılan işlemler ve kaç kez yapıldıkları. Renk, işlemin ait olduğu özellik alanını gösterir; teknik adı görmek için satırın üzerine gelin. Sistem kayıtları ($identify, $set vb.) sayılmaz.', kind: 'bar', source: { posthog: 'events' }, overview: true },
      { id: 'phScreens', title: 'En çok görüntülenen ekranlar', hint: 'Seçili dönemde en çok açılan uygulama ekranları ve görüntülenme sayıları.', kind: 'bar', source: { posthog: 'screens' }, overview: true },
    ],
  },
  {
    id: 'trips', section: 'usage', title: 'Seyahatler',
    kpis: [
      { id: 'tripsPeriod', label: 'Yeni seyahat · seçili dönem', value: { period: 'trips' }, hint: 'Seçili dönemde oluşturulan seyahatler, önceki aynı uzunluktaki dönemle karşılaştırılır (gece özeti).' },
      { id: 'trips', label: 'Toplam seyahat', value: { live: 'trips' }, hint: 'Uygulamada oluşturulmuş tüm seyahatler.' },
      { id: 'trips30', label: 'Son 30 günde oluşturulan', value: { live: 'trips', where: [['createdAt', '>=', { isoDaysAgo: 30 }]] } },
      { id: 'shared', label: 'Ortak seyahat', value: { live: 'trips', where: [['isShared', '==', true]] }, of: { live: 'trips' }, hint: 'Başka kullanıcılarla paylaşılan seyahatler.' },
      { id: 'upcoming', label: 'Yaklaşan', value: { live: 'trips', where: [['startDate', '>', { nowIso: true }]] }, hint: 'Başlangıç tarihi henüz gelmemiş seyahatler.' },
      { id: 'completed', label: 'Tamamlanan', value: { live: 'trips', where: [['endDate', '<', { nowIso: true }]] }, hint: 'Bitiş tarihi geçmiş seyahatler.' },
    ],
    charts: [
      { id: 'tripsSeries', title: 'Oluşturulan seyahatler', hint: 'Gün gün oluşturulan seyahatler. Kesikli çizgi önceki dönemdir.', kind: 'area', source: { series: ['trips'] }, wide: true },
      { id: 'destinationCountry', title: 'Popüler destinasyon ülkeleri', kind: 'bar', source: { dist: 'destinationCountry', labels: 'region', top: 15 }, consentOnly: true },
      { id: 'destinationCity', title: 'Popüler destinasyon şehirleri', kind: 'bar', source: { dist: 'destinationCity', top: 15 }, consentOnly: true },
      { id: 'liveCountry', title: 'Kullanıcıların bulunduğu ülke', subtitle: 'IP adresinden tahmini konum', kind: 'bar', source: { dist: 'liveCountry', labels: 'region', top: 15 }, consentOnly: true },
      { id: 'transportMode', title: 'Ulaşım tercihi', kind: 'bar', source: { dist: 'transportMode', labels: TRANSPORT } },
    ],
  },
  {
    id: 'budget', section: 'usage', title: 'Bütçe & harcamalar',
    kpis: [
      { id: 'expenses', label: 'Harcama kaydı', value: { live: 'expenses' }, hint: 'Seyahatlere girilen tüm harcama kayıtları.' },
      { id: 'settlements', label: 'Hesaplaşma (ödendi)', value: { live: 'settlements' }, hint: 'Ortak seyahatlerde kişiler arası borçların ödendi olarak işaretlendiği kayıtlar.' },
    ],
    charts: [
      { id: 'expenseCurrency', title: 'Harcama para birimleri', kind: 'bar', source: { dist: 'expenseCurrency', top: 12 } },
      { id: 'tripCurrency', title: 'Seyahat ana para birimi', kind: 'bar', source: { dist: 'tripCurrency', top: 12 } },
    ],
  },
  {
    id: 'packing', section: 'usage', title: 'Bavul & aktiviteler',
    kpis: [
      { id: 'checklist', label: 'Bavul öğesi', value: { live: 'checklist_items' }, hint: 'Bavul listelerine eklenen tüm eşyalar.' },
      { id: 'packed', label: 'Bavul tamamlama', value: { live: 'checklist_items', where: [['isPacked', '==', true]] }, of: { live: 'checklist_items' }, hint: '“Bavula kondu” olarak işaretlenen eşyaların tüm eşyalara oranı.' },
      { id: 'itinerary', label: 'Aktivite', value: { live: 'itinerary_items' }, hint: 'Seyahat planlarına eklenen günlük aktiviteler.' },
    ],
    charts: [
      { id: 'itineraryCategory', title: 'Aktivite kategorileri', kind: 'bar', source: { dist: 'itineraryCategory', labels: ACTIVITY } },
    ],
  },
  {
    id: 'vault', section: 'usage', title: 'Kasa (şifreli belge deposu)',
    kpis: [
      { id: 'documents', label: 'Kasa belgesi', value: { live: 'documents' }, hint: 'Kasa’ya (şifreli belge deposu) yüklenen belgeler.' },
      { id: 'pdf', label: 'PDF belge', value: { live: 'documents', where: [['fileType', '==', 'pdf']] }, of: { live: 'documents' } },
      { id: 'storage', label: 'Toplam depolama', value: { live: 'users', sum: 'vaultUsage.bytes' }, format: 'bytes', hint: 'Tüm kullanıcıların Kasa’da kapladığı bulut alanı.' },
    ],
    charts: [
      { id: 'vaultFill', title: 'Kasa doluluk (kota yüzdesi)', hint: 'Kullanıcıların depolama kotasının ne kadarını kullandığı.', kind: 'bar', source: { dist: 'vaultFill', labels: { '0-25': '%0–25', '25-50': '%25–50', '50-75': '%50–75', '75-90': '%75–90', '90+': '%90+' } } },
      { id: 'vaultCategory', title: 'Belge kategorileri', kind: 'bar', source: { dist: 'vaultCategory', labels: VAULT } },
    ],
  },
  {
    id: 'social', section: 'usage', title: 'Sosyal',
    kpis: [
      { id: 'friends', label: 'Arkadaşlık', value: { live: 'friendships', where: [['status', '==', 'accepted']] }, hint: 'Kabul edilmiş arkadaşlık bağlantıları.' },
      { id: 'friendRequests', label: 'Bekleyen istek', value: { live: 'friendships', where: [['status', '==', 'pending']] }, hint: 'Henüz yanıtlanmamış arkadaşlık istekleri.' },
      { id: 'usernames', label: '@kullanıcı adı alan', value: { live: 'usernames' }, of: USERS, hint: 'Arkadaşlarının kendisini bulabilmesi için @kullanıcı adı belirlemiş kullanıcılar.' },
    ],
  },

  // ---- Sağlık & Uyum ---------------------------------------------------------------------------
  {
    id: 'consent', section: 'health', title: 'Rıza (KVKK / GDPR)',
    kpis: [
      { id: 'analyticsConsent', label: 'Analitik rızası', value: { live: 'users', where: [['legalAnalyticsConsent', '==', true]] }, of: USERS, hint: 'Kullanım verilerinin (PostHog) toplanmasına izin veren kullanıcılar. PostHog kartları yalnızca bu kişileri kapsar.' },
      { id: 'marketingOptIn', label: 'Pazarlama bildirimi izni', value: { live: 'users', where: [['marketingNotificationsOptIn', '==', true]] }, of: USERS, hint: 'Kampanya ve indirim bildirimlerine izin veren kullanıcılar (ETK / KVKK).' },
    ],
    charts: [
      { id: 'analyticsConsentDist', title: 'Analitik rızası', kind: 'bar', source: { dist: 'analyticsConsent', labels: { granted: 'Verdi', denied: 'Reddetti', unset: 'Yanıt yok' } } },
      { id: 'marketingDist', title: 'Pazarlama izni', kind: 'bar', source: { dist: 'marketingOptIn', labels: { opted_in: 'İzin verdi', not_opted_in: 'İzin yok' } } },
    ],
  },
  {
    id: 'firestoreCost', section: 'health', title: 'Firestore okuma maliyeti',
    kpis: [
      { id: 'docsReadPerUser', label: 'Aktif kullanıcı başına okuma · dün', value: { stat: 'rates.docsReadPerActiveUser' }, overview: true, hint: 'Dün (UTC) uygulamanın senkronizasyonunun okuduğu Firestore dokümanı, o gün senkron yapan kullanıcı başına ortalama. Cihaz sayacı saatlik profil yazımıyla gelir; günün son saati eksik kalabilir.' },
      { id: 'syncReadUsers', label: 'Ölçülen kullanıcı · dün', value: { stat: 'rates.syncReadUsers' }, hint: 'Dün senkron okuma sayacı gönderen kullanıcılar (ortalamanın paydası).' },
    ],
  },
  {
    id: 'moderation', section: 'health', title: 'Moderasyon & destek',
    kpis: [
      { id: 'pendingDeletion', label: 'Silme bekleyen hesap', value: { live: 'users', where: [['deletionStatus', '==', 'pending_deletion']] }, hint: 'Hesap silme talebinde bulunmuş, bekleme süresi dolmamış kullanıcılar.' },
      { id: 'tempBans', label: 'Geçici engel', value: { live: 'users', where: [['banStatus', '==', 'temporary']] }, hint: 'Belirli bir süre için uygulamaya erişimi engellenen kullanıcılar.' },
      { id: 'permBans', label: 'Kalıcı engel', value: { live: 'users', where: [['banStatus', '==', 'permanent']] } },
      { id: 'feedbackNew', label: 'Yeni geri bildirim', value: { live: 'user_feedback', where: [['status', '==', 'new']] }, hint: 'Henüz incelenmemiş kullanıcı mesajları.' },
      { id: 'audit30', label: 'Yönetici işlemi (30 gün)', value: { live: 'admin_audit_logs', where: [['createdAt', '>=', { tsDaysAgo: 30 }]] }, hint: 'Son 30 günde yöneticilerin yaptığı ve denetim kaydına yazılan işlemler.' },
    ],
    charts: [
      { id: 'moderationDist', title: 'Engel ve özellik kısıtları', kind: 'bar', source: { dist: 'moderation', labels: RESTRICTIONS } },
      {
        id: 'feedbackStatus', title: 'Geri bildirim durumları', kind: 'bar', source: {
          buckets: [
            { label: 'Yeni', value: { live: 'user_feedback', where: [['status', '==', 'new']] } },
            { label: 'İncelendi', value: { live: 'user_feedback', where: [['status', '==', 'reviewed']] } },
            { label: 'Arşivlendi', value: { live: 'user_feedback', where: [['status', '==', 'archived']] } },
          ],
        },
      },
    ],
  },
  {
    id: 'delivery', section: 'health', title: 'Bildirim & e-posta teslimi',
    kpis: [
      { id: 'pushOk', label: 'Toplu bildirim teslim edildi', value: { live: 'broadcast_announcements', sum: 'push.successCount' }, hint: 'Toplu duyurularla cihazlara başarıyla ulaşan anlık bildirimler (push).' },
      { id: 'pushFail', label: 'Toplu bildirim başarısız', value: { live: 'broadcast_announcements', sum: 'push.failureCount' }, hint: 'Cihaza ulaşamayan anlık bildirimler (çoğunlukla uygulamayı silmiş cihazlar).' },
      { id: 'mailError', label: 'E-posta hatası', value: { live: 'mail', where: [['delivery.state', '==', 'ERROR']] }, of: { live: 'mail' }, hint: 'Gönderilemeyen e-postaların kuyruktaki tüm e-postalara oranı.' },
    ],
    charts: [
      {
        id: 'mailStates', title: 'E-posta kuyruğu', hint: 'Sistemin gönderdiği e-postaların (uyarı, inaktiflik bildirimi) teslim durumu.', kind: 'bar', source: {
          buckets: [
            { label: 'Gönderildi', value: { live: 'mail', where: [['delivery.state', '==', 'SUCCESS']] } },
            { label: 'Hata', value: { live: 'mail', where: [['delivery.state', '==', 'ERROR']] } },
            { label: 'İşleniyor', value: { live: 'mail', where: [['delivery.state', '==', 'PROCESSING']] } },
            { label: 'Yeniden deneme', value: { live: 'mail', where: [['delivery.state', '==', 'RETRY']] } },
          ],
        },
      },
    ],
  },

  // ---- Uzaktan Ayarlar parametreleri (Uzaktan Ayarlar sayfası) -------------------------------------
  {
    id: 'appUpdates', section: 'health', title: 'Uygulama güncelleme eşikleri',
    params: [
      { key: 'update_min_build', label: 'Zorunlu güncelleme (en düşük derleme no.)', valueType: 'NUMBER', defaultValue: '0', description: 'Bu Android derleme numarasının (versionCode) altındaki sürümler, güncellemeden geçilemeyen bir ekran görür (0 = kapalı).' },
      { key: 'update_recommended_build', label: 'Önerilen güncelleme (derleme no.)', valueType: 'NUMBER', defaultValue: '0', description: 'Bu derleme numarasının altındakilere arka planda indirilen isteğe bağlı güncelleme önerilir.' },
    ],
  },
  {
    id: 'freeLimits', section: 'revenue', title: 'Ücretsiz plan limitleri',
    params: [
      { key: 'free_max_trips', label: 'Maks. toplam seyahat', valueType: 'NUMBER', defaultValue: '0', description: 'Ücretsiz planda toplam seyahat üst sınırı. 0 = sınırsız arşiv (yalnızca 1 aktif seyahat sınırı geçerli).' },
      { key: 'free_max_active_trips', label: 'Maks. aktif seyahat', valueType: 'NUMBER', defaultValue: '1', description: 'Aynı anda aktif seyahat.' },
      { key: 'free_max_itinerary_activities_per_day', label: 'Günlük maks. aktivite', valueType: 'NUMBER', defaultValue: '3', description: 'Gün başına plan aktivitesi.' },
      { key: 'free_max_vault_docs', label: 'Maks. kasa belgesi', valueType: 'NUMBER', defaultValue: '5', description: 'Sunucu kotası (5) yalnızca daraltılabilir.' },
      { key: 'free_max_cloud_mb', label: 'Bulut kotası (MB)', valueType: 'NUMBER', defaultValue: '50', description: 'Sunucu kotası (50 MB) yalnızca daraltılabilir.' },
      { key: 'max_single_file_mb', label: 'Tek dosya (MB)', valueType: 'NUMBER', defaultValue: '10', description: 'Sunucu sınırı 10 MB.' },
      { key: 'pro_max_cloud_gb', label: 'Pro bulut kotası (GB)', valueType: 'NUMBER', defaultValue: '5', description: 'Sunucu kotası (5 GB) yalnızca daraltılabilir.' },
    ],
  },
];

export const featuresIn = (section: Section) => featureRegistry.filter((f) => f.section === section && (f.kpis?.length || f.charts?.length));
export const overviewKpis = () => featureRegistry.flatMap((f) => f.kpis ?? []).filter((k) => k.overview);
export const overviewCharts = () => featureRegistry.flatMap((f) => f.charts ?? []).filter((c) => c.overview);
export const registryParams = () => featureRegistry.flatMap((f) => (f.params ?? []).map((p) => ({ ...p, feature: f.title })));
