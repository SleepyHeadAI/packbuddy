import type { WhereFilterOp } from 'firebase/firestore';

/**
 * Declarative feature registry. One entry = KPI cards + charts on its analytics page (and on the
 * overview when `overview: true`) + Remote Config controls on the Remote Config page.
 * See admin-panel/README.md → "Yeni özellik / metrik ekleme".
 *
 * Value sources (Blaze-safe by construction):
 *  - { live }      server-side count() / sum() / average() over a filtered collection (cached, Yenile)
 *  - { stat }      a number in the nightly summary doc `admin_stats/latest` (1 read for all)
 *  - { statSum }   the sum of a summary distribution (e.g. every subscription state)
 */
export type Section = 'growth' | 'revenue' | 'usage' | 'health';

/** Values resolved when the query runs (date cutoffs move with time). */
export type Dyn = { isoDaysAgo: number } | { tsDaysAgo: number } | { nowIso: true };
export type Clause = readonly [field: string, op: WhereFilterOp, value: string | number | boolean | Dyn];

export interface LiveMetric { live: string; where?: readonly Clause[]; sum?: string; avg?: string }
export interface StatValue { stat: string }
export interface StatSum { statSum: string }
export type ValueSpec = LiveMetric | StatValue | StatSum;

export interface KpiDef {
  id: string;
  label: string;
  value: ValueSpec;
  /** Denominator: the card shows the share next to the number. */
  of?: ValueSpec;
  format?: 'number' | 'bytes' | 'decimal';
  hint?: string;
  overview?: boolean;
}

export type SeriesKey = 'signups' | 'trips' | 'dau' | 'wau' | 'mau' | 'pro';
export type Labels = Record<string, string> | 'language' | 'region';

export type ChartSource =
  | { dist: string; labels?: Labels; top?: number }
  | { series: readonly SeriesKey[]; days?: number; bucketToggle?: boolean }
  | { buckets: ReadonlyArray<{ label: string; value: LiveMetric }> }
  | { funnel: true };

export interface ChartDef {
  id: string;
  title: string;
  subtitle?: string;
  kind: 'bar' | 'line' | 'area' | 'funnel';
  source: ChartSource;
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

export const SECTIONS: Record<Section, { title: string; description: string }> = {
  growth: { title: 'Büyüme', description: 'Kullanıcılar, etkinlik, platform / sürüm ve kayıp' },
  revenue: { title: 'Gelir & Pro', description: 'Abonelikler, plan kırılımı, deneme / iptal / iade ve paywall hunisi' },
  usage: { title: 'Kullanım', description: 'Seyahat, bütçe, bavul, aktivite ve Kasa' },
  health: { title: 'Sağlık & Uyum', description: 'Rıza oranları, moderasyon, teslimat ve sistem özeti' },
};

const USERS = { live: 'users' } as const;
const STATE_LABELS = {
  ACTIVE: 'Aktif', CANCELED: 'İptal (dönem sonuna kadar)', IN_GRACE_PERIOD: 'Ödeme ek süresi', ON_HOLD: 'Askıda',
  PAUSED: 'Duraklatıldı', EXPIRED: 'Süresi doldu', VOIDED: 'İade / iptal edildi', PENDING: 'Beklemede', UNKNOWN: 'Bilinmiyor',
};
const RESTRICTIONS: Record<string, string> = {
  ban_temporary: 'Geçici ban', ban_permanent: 'Kalıcı ban', restrict_trip_create: 'Kısıt: seyahat oluşturma',
  restrict_expense_add: 'Kısıt: harcama', restrict_vault_upload: 'Kısıt: kasa yükleme', restrict_cloud_sync: 'Kısıt: bulut senkron',
  restrict_checklist_manage: 'Kısıt: bavul', restrict_travel_map_edit: 'Kısıt: harita', restrict_trip_share: 'Kısıt: paylaşım',
  restrict_export_data: 'Kısıt: dışa aktarma', restrict_ai_features: 'Kısıt: AI',
};

export const featureRegistry: readonly FeatureDef[] = [
  // ---- Büyüme --------------------------------------------------------------------------------
  {
    id: 'users', section: 'growth', title: 'Kullanıcılar & etkinlik',
    kpis: [
      { id: 'totalUsers', label: 'Toplam kullanıcı', value: USERS, overview: true },
      { id: 'dau', label: 'DAU (24 saat)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 1 }]] }, of: USERS, overview: true },
      { id: 'wau', label: 'WAU (7 gün)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 7 }]] }, of: USERS },
      { id: 'mau', label: 'MAU (30 gün)', value: { live: 'users', where: [['lastActiveAt', '>=', { isoDaysAgo: 30 }]] }, of: USERS, overview: true },
      { id: 'signups7', label: 'Yeni kayıt (7 gün)', value: { live: 'users', where: [['createdAt', '>=', { isoDaysAgo: 7 }]] }, overview: true },
      { id: 'signups30', label: 'Yeni kayıt (30 gün)', value: { live: 'users', where: [['createdAt', '>=', { isoDaysAgo: 30 }]] } },
      { id: 'verified', label: 'E-postası doğrulanmış', value: { live: 'users', where: [['emailVerified', '==', true]] }, of: USERS },
      { id: 'inactive150', label: '150+ gün inaktif', value: { live: 'users', where: [['lastActiveAt', '<', { isoDaysAgo: 150 }]] }, of: USERS, hint: 'İnaktiflik politikası: 150. günden itibaren haftalık uyarı, 180. günde silme.' },
    ],
    charts: [
      { id: 'signupsSeries', title: 'Yeni kayıtlar', kind: 'area', source: { series: ['signups'], days: 365, bucketToggle: true }, overview: true, wide: true },
      { id: 'activitySeries', title: 'DAU / WAU / MAU', subtitle: 'Gece özetinden günlük anlık görüntüler', kind: 'line', source: { series: ['dau', 'wau', 'mau'], days: 90 }, overview: true, wide: true },
    ],
  },
  {
    id: 'platform', section: 'growth', title: 'Platform & uygulama sürümü',
    kpis: [
      { id: 'belowMin', label: 'Zorunlu güncellemenin altında', value: { stat: 'rates.belowMinBuild' }, of: { stat: 'rates.knownBuild' }, hint: 'appBuild < update_min_build (sürümü bilinen kullanıcılar)' },
      { id: 'belowRecommended', label: 'Önerilen sürümün altında', value: { stat: 'rates.belowRecommendedBuild' }, of: { stat: 'rates.knownBuild' } },
    ],
    charts: [
      { id: 'platform', title: 'Platform dağılımı', kind: 'bar', source: { dist: 'platform', labels: { android: 'Android', ios: 'iOS', web: 'Web' } }, overview: true },
      { id: 'appVersion', title: 'Uygulama sürümleri', kind: 'bar', source: { dist: 'appVersion', top: 12 } },
      { id: 'language', title: 'Uygulama dili', kind: 'bar', source: { dist: 'language', labels: 'language', top: 20 } },
      { id: 'homeCountry', title: 'Ülke (profil)', kind: 'bar', source: { dist: 'homeCountry', labels: 'region', top: 15 } },
      { id: 'theme', title: 'Tema tercihi', kind: 'bar', source: { dist: 'theme', labels: { light: 'Açık', dark: 'Koyu', system: 'Sistem' } } },
    ],
  },
  {
    id: 'churn', section: 'growth', title: 'Silinen hesaplar (anonim arşiv)',
    kpis: [
      { id: 'deletedTotal', label: 'Silinen hesap', value: { live: 'deleted_accounts_archive' } },
      { id: 'deleted30', label: 'Son 30 gün', value: { live: 'deleted_accounts_archive', where: [['deletedAt', '>=', { tsDaysAgo: 30 }]] } },
      { id: 'deletedAvgTrips', label: 'Silmeden önce ort. seyahat', value: { live: 'deleted_accounts_archive', avg: 'tripCount' }, format: 'decimal' },
      { id: 'deletedAvgAge', label: 'Ort. hesap yaşı (gün)', value: { live: 'deleted_accounts_archive', avg: 'accountAgeDays' }, format: 'decimal' },
      { id: 'deletedPro', label: 'Silinenlerde Pro', value: { live: 'deleted_accounts_archive', where: [['isPro', '==', true]] }, of: { live: 'deleted_accounts_archive' } },
    ],
    charts: [
      { id: 'deletedLocale', title: 'Silinen hesapların dili', kind: 'bar', source: { dist: 'deletedLocale', labels: 'language' } },
    ],
  },

  // ---- Gelir -----------------------------------------------------------------------------------
  {
    id: 'pro', section: 'revenue', title: 'Pro abonelikler',
    kpis: [
      { id: 'pro', label: 'Pro kullanıcı', value: { stat: 'rates.pro' }, of: { stat: 'totals.users' }, overview: true, hint: 'Sunucu Pro tanımı: aktif Play aboneliği veya yönetici tanımı (gece özeti).' },
      { id: 'playActive', label: 'Aktif Play abonesi', value: { live: 'users', where: [['playSubscription.active', '==', true]] }, overview: true },
      { id: 'monthly', label: 'Aylık plan', value: { live: 'users', where: [['playSubscription.active', '==', true], ['playSubscription.productId', '==', 'packbuddy_pro_monthly']] }, overview: true },
      { id: 'annual', label: 'Yıllık plan', value: { live: 'users', where: [['playSubscription.active', '==', true], ['playSubscription.productId', '==', 'packbuddy_pro_annual']] }, overview: true },
      { id: 'adminGranted', label: 'Yönetici tanımlı Pro', value: { live: 'users', where: [['adminGrantedPro', '==', true]] } },
      { id: 'trial', label: 'Deneme süresinde', value: { stat: 'rates.inTrial' }, of: { stat: 'rates.playActive' } },
      { id: 'autoRenew', label: 'Otomatik yenileme açık', value: { stat: 'rates.autoRenewing' }, of: { stat: 'rates.playActive' } },
      { id: 'canceled', label: 'İptal oranı', value: { stat: 'dist.subscriptionState.CANCELED' }, of: { statSum: 'dist.subscriptionState' } },
      { id: 'refunded', label: 'İade oranı', value: { stat: 'dist.subscriptionState.VOIDED' }, of: { statSum: 'dist.subscriptionState' } },
      { id: 'onHold', label: 'Askıda / ek süre', value: { stat: 'dist.subscriptionState.ON_HOLD' }, of: { statSum: 'dist.subscriptionState' } },
    ],
    charts: [
      { id: 'funnel', title: 'Paywall dönüşüm hunisi', subtitle: 'PostHog · yalnızca analitik rızası veren kullanıcılar', kind: 'funnel', source: { funnel: true }, overview: true, wide: true },
      { id: 'plan', title: 'Ücretsiz / Pro plan kırılımı', kind: 'bar', source: { dist: 'plan', labels: { free: 'Ücretsiz', monthly: 'Pro aylık', annual: 'Pro yıllık', admin_granted: 'Pro (yönetici)' } }, overview: true },
      { id: 'subscriptionState', title: 'Play abonelik durumları', kind: 'bar', source: { dist: 'subscriptionState', labels: STATE_LABELS } },
      { id: 'proSeries', title: 'Pro kullanıcı sayısı', kind: 'line', source: { series: ['pro'], days: 180 } },
    ],
  },

  // ---- Kullanım --------------------------------------------------------------------------------
  {
    id: 'trips', section: 'usage', title: 'Seyahatler',
    kpis: [
      { id: 'trips', label: 'Toplam seyahat', value: { live: 'trips' } },
      { id: 'trips30', label: 'Son 30 günde oluşturulan', value: { live: 'trips', where: [['createdAt', '>=', { isoDaysAgo: 30 }]] } },
      { id: 'shared', label: 'Ortak seyahat', value: { live: 'trips', where: [['isShared', '==', true]] }, of: { live: 'trips' } },
      { id: 'upcoming', label: 'Yaklaşan', value: { live: 'trips', where: [['startDate', '>', { nowIso: true }]] } },
      { id: 'completed', label: 'Tamamlanan', value: { live: 'trips', where: [['endDate', '<', { nowIso: true }]] } },
    ],
    charts: [
      { id: 'tripsSeries', title: 'Oluşturulan seyahatler', kind: 'area', source: { series: ['trips'], days: 365, bucketToggle: true }, wide: true },
      { id: 'destinationCountry', title: 'Popüler destinasyon ülkeleri', subtitle: 'Yalnızca analitik rızası olan kullanıcılar', kind: 'bar', source: { dist: 'destinationCountry', labels: 'region', top: 15 } },
      { id: 'destinationCity', title: 'Popüler destinasyon şehirleri', subtitle: 'Yalnızca analitik rızası olan kullanıcılar', kind: 'bar', source: { dist: 'destinationCity', top: 15 } },
      { id: 'liveCountry', title: 'Kullanıcıların bulunduğu ülke', subtitle: 'IP konumu · yalnızca analitik rızası', kind: 'bar', source: { dist: 'liveCountry', labels: 'region', top: 15 } },
      { id: 'transportMode', title: 'Ulaşım tercihi', kind: 'bar', source: { dist: 'transportMode' } },
    ],
  },
  {
    id: 'budget', section: 'usage', title: 'Bütçe & harcamalar',
    kpis: [
      { id: 'expenses', label: 'Harcama kaydı', value: { live: 'expenses' } },
      { id: 'settlements', label: 'Hesaplaşma (ödendi)', value: { live: 'settlements' } },
    ],
    charts: [
      { id: 'expenseCurrency', title: 'Harcama para birimleri', kind: 'bar', source: { dist: 'expenseCurrency', top: 12 } },
      { id: 'tripCurrency', title: 'Seyahat ana para birimi', kind: 'bar', source: { dist: 'tripCurrency', top: 12 } },
    ],
  },
  {
    id: 'packing', section: 'usage', title: 'Bavul & aktiviteler',
    kpis: [
      { id: 'checklist', label: 'Bavul öğesi', value: { live: 'checklist_items' } },
      { id: 'packed', label: 'Bavul tamamlama', value: { live: 'checklist_items', where: [['isPacked', '==', true]] }, of: { live: 'checklist_items' } },
      { id: 'itinerary', label: 'Aktivite', value: { live: 'itinerary_items' } },
    ],
    charts: [
      { id: 'itineraryCategory', title: 'Aktivite kategorileri', kind: 'bar', source: { dist: 'itineraryCategory' } },
    ],
  },
  {
    id: 'vault', section: 'usage', title: 'Kasa (Vault)',
    kpis: [
      { id: 'documents', label: 'Kasa belgesi', value: { live: 'documents' } },
      { id: 'pdf', label: 'PDF belge', value: { live: 'documents', where: [['fileType', '==', 'pdf']] }, of: { live: 'documents' } },
      { id: 'storage', label: 'Toplam depolama', value: { live: 'users', sum: 'vaultUsage.bytes' }, format: 'bytes' },
    ],
    charts: [
      { id: 'vaultFill', title: 'Kasa doluluk (kota yüzdesi)', kind: 'bar', source: { dist: 'vaultFill', labels: { '0-25': '%0–25', '25-50': '%25–50', '50-75': '%50–75', '75-90': '%75–90', '90+': '%90+' } } },
      { id: 'vaultCategory', title: 'Belge kategorileri', kind: 'bar', source: { dist: 'vaultCategory' } },
    ],
  },
  {
    id: 'social', section: 'usage', title: 'Sosyal',
    kpis: [
      { id: 'friends', label: 'Arkadaşlık', value: { live: 'friendships', where: [['status', '==', 'accepted']] } },
      { id: 'friendRequests', label: 'Bekleyen istek', value: { live: 'friendships', where: [['status', '==', 'pending']] } },
      { id: 'usernames', label: '@kullanıcı adı', value: { live: 'usernames' }, of: USERS },
    ],
  },

  // ---- Sağlık & Uyum ---------------------------------------------------------------------------
  {
    id: 'consent', section: 'health', title: 'Rıza (KVKK / GDPR)',
    kpis: [
      { id: 'analyticsConsent', label: 'Analitik rızası', value: { live: 'users', where: [['legalAnalyticsConsent', '==', true]] }, of: USERS },
      { id: 'marketingOptIn', label: 'Pazarlama bildirimi izni', value: { live: 'users', where: [['marketingNotificationsOptIn', '==', true]] }, of: USERS },
    ],
    charts: [
      { id: 'analyticsConsentDist', title: 'Analitik rızası', kind: 'bar', source: { dist: 'analyticsConsent', labels: { granted: 'Verdi', denied: 'Reddetti', unset: 'Yanıt yok' } } },
      { id: 'marketingDist', title: 'Pazarlama izni', kind: 'bar', source: { dist: 'marketingOptIn', labels: { opted_in: 'İzin verdi', not_opted_in: 'İzin yok' } } },
    ],
  },
  {
    id: 'moderation', section: 'health', title: 'Moderasyon & destek',
    kpis: [
      { id: 'pendingDeletion', label: 'Silme bekleyen hesap', value: { live: 'users', where: [['deletionStatus', '==', 'pending_deletion']] } },
      { id: 'tempBans', label: 'Geçici ban', value: { live: 'users', where: [['banStatus', '==', 'temporary']] } },
      { id: 'permBans', label: 'Kalıcı ban', value: { live: 'users', where: [['banStatus', '==', 'permanent']] } },
      { id: 'feedbackNew', label: 'Yeni geri bildirim', value: { live: 'user_feedback', where: [['status', '==', 'new']] } },
      { id: 'audit30', label: 'Yönetici işlemi (30 gün)', value: { live: 'admin_audit_logs', where: [['createdAt', '>=', { tsDaysAgo: 30 }]] } },
    ],
    charts: [
      { id: 'moderationDist', title: 'Ban ve özellik kısıtları', kind: 'bar', source: { dist: 'moderation', labels: RESTRICTIONS } },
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
      { id: 'pushOk', label: 'Toplu push başarılı', value: { live: 'broadcast_announcements', sum: 'push.successCount' } },
      { id: 'pushFail', label: 'Toplu push başarısız', value: { live: 'broadcast_announcements', sum: 'push.failureCount' } },
      { id: 'mailError', label: 'E-posta hatası', value: { live: 'mail', where: [['delivery.state', '==', 'ERROR']] }, of: { live: 'mail' } },
    ],
    charts: [
      {
        id: 'mailStates', title: 'E-posta kuyruğu (Trigger Email)', kind: 'bar', source: {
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

  // ---- Remote Config parametreleri (Remote Config sayfası) ---------------------------------------
  {
    id: 'appUpdates', section: 'health', title: 'Uygulama güncelleme eşikleri',
    params: [
      { key: 'update_min_build', label: 'Zorunlu güncelleme (min build)', valueType: 'NUMBER', defaultValue: '0', description: 'Bu Android versionCode altındaki sürümler engelleyici güncelleme ekranı görür (0 = kapalı).' },
      { key: 'update_recommended_build', label: 'Önerilen güncelleme (build)', valueType: 'NUMBER', defaultValue: '0', description: 'Bu build altındakilere arka planda (Flexible) güncelleme önerilir.' },
    ],
  },
  {
    id: 'freeLimits', section: 'revenue', title: 'Ücretsiz plan limitleri',
    params: [
      { key: 'free_max_trips', label: 'Maks. seyahat', valueType: 'NUMBER', defaultValue: '2', description: 'Ücretsiz planda toplam seyahat.' },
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
