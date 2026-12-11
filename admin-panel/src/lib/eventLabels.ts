/**
 * Raw PostHog event / screen names → Turkish titles for the panel. The raw name stays available as
 * a hover hint. Groups colour the "most used" bars by what an event is about (EVENT_GROUPS order =
 * categorical colour slot), so a colour always means the same feature area.
 * A new app event shows up readable before it is added here (see `humanize`); add it to EVENTS to
 * give it a Turkish title and a group.
 */
export const EVENT_GROUPS = ['Seyahat', 'Bütçe', 'Bavul', 'Kasa', 'Pro & satın alma', 'Uygulama', 'Hesap & ayarlar'] as const;
export type EventGroup = (typeof EVENT_GROUPS)[number];

/** Events of the app's TelemetryService and the PostHog SDK's lifecycle events. */
const EVENTS: Record<string, [label: string, group: EventGroup]> = {
  'Application Opened': ['Uygulama Açıldı', 'Uygulama'],
  'Application Backgrounded': ['Arka Plana Alındı', 'Uygulama'],
  'Application Installed': ['Uygulama Yüklendi', 'Uygulama'],
  'Application Updated': ['Uygulama Güncellendi', 'Uygulama'],
  'Deep Link Opened': ['Bağlantıyla Açıldı', 'Uygulama'],
  $screen: ['Ekran Görüntülendi', 'Uygulama'],
  $exception: ['Uygulama Hatası', 'Uygulama'],
  trip_created: ['Seyahat Oluşturuldu', 'Seyahat'],
  expense_logged: ['Harcama Kaydedildi', 'Bütçe'],
  // add / pack / unpack / bulk add / template import (property `action`)
  checklist_action: ['Bavul Öğesi Eklendi / İşaretlendi', 'Bavul'],
  document_uploaded: ['Kasa Belgesi Yüklendi', 'Kasa'],
  paywall_viewed: ['Pro Ekranı Görüntülendi', 'Pro & satın alma'],
  pro_gate_hit: ['Pro Özelliğine Takıldı', 'Pro & satın alma'],
  purchase_started: ['Satın Alma Başlatıldı', 'Pro & satın alma'],
  purchase_completed: ['Satın Alma Tamamlandı', 'Pro & satın alma'],
  paywall_dismissed: ['Pro Ekranı Kapatıldı', 'Pro & satın alma'],
  purchase_failed: ['Satın Alma Başarısız', 'Pro & satın alma'],
  purchase_cancelled: ['Satın Alma İptal Edildi', 'Pro & satın alma'],
  purchase_restored: ['Satın Alım Geri Yüklendi', 'Pro & satın alma'],
  pro_status_changed: ['Pro Durumu Değişti', 'Pro & satın alma'],
  onboarding_started: ['Tanıtım Başladı', 'Hesap & ayarlar'],
  onboarding_step_viewed: ['Tanıtım Adımı Görüntülendi', 'Hesap & ayarlar'],
  onboarding_completed: ['Tanıtım Tamamlandı', 'Hesap & ayarlar'],
  preference_changed: ['Ayar Değiştirildi', 'Hesap & ayarlar'],
  admin_action: ['Yönetici İşlemi', 'Uygulama'],
  'Admin Action': ['Yönetici İşlemi', 'Uygulama'],
};

/**
 * Screen keys the app sends (`AppScreens` in lib/core/services/telemetry_service.dart) and the
 * Android SDK's activity names. Before named routes every tab was reported as the root route.
 */
const LEGACY_ROOT = 'Ana Kök Ekran (Eski Sürüm)';
const SCREENS: Record<string, string> = {
  home: 'Ana Sayfa',
  trips: 'Seyahatlerim',
  trip_detail: 'Seyahat Detayı',
  packing_list: 'Bavul Listesi',
  budget: 'Bütçe & Harcamalar',
  vault: 'Kasa (Belgeler)',
  map: 'Seyahat Haritası',
  travel_buddy: 'Seyahat Arkadaşı',
  emergency_guide: 'Acil Durum Rehberi',
  paywall: 'Pro Satın Alma Ekranı',
  settings: 'Ayarlar',
  trip_comparison: 'Seyahat Karşılaştırma',
  itinerary: 'Gezi Programı',
  document_viewer: 'Belge Görüntüleyici (Kasa)',
  global_search: 'Genel Arama',
  sync_status: 'Senkronizasyon Durumu',
  profile: 'Profil',
  friend_profile: 'Arkadaş Profili',
  buddy_qr_scanner: 'Arkadaş QR Tarayıcı',
  help: 'Yardım',
  legal_consent: 'Yasal Onay & Gizlilik',
  onboarding_replay: 'Tanıtım Turu (Tekrar)',
  '/': LEGACY_ROOT,
  root: LEGACY_ROOT,
  "root ('/')": LEGACY_ROOT,
  MainActivity: 'Uygulama Penceresi (Android)',
};

/**
 * Fallback for names not in EVENTS: `vault_item_shared` / `vaultItemShared` / `$app_crash` →
 * "Vault Item Shared" / "App Crash". Letters are upper-cased without the Turkish locale on purpose:
 * code names are English ("item" must not become "İtem").
 */
export function humanize(raw: string): string {
  const words = raw.replace(/([a-z0-9])([A-Z])/g, '$1 $2').split(/[\s_\-.:/$]+/).filter(Boolean);
  return words.length ? words.map((w) => w[0].toUpperCase() + w.slice(1)).join(' ') : raw;
}

export function eventLabel(raw: string): { label: string; group: EventGroup | null } {
  const known = EVENTS[raw];
  return known ? { label: known[0], group: known[1] } : { label: humanize(raw), group: null };
}

export const screenLabel = (raw: string) => SCREENS[raw] ?? raw;
