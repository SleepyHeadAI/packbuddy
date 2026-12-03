/**
 * Raw PostHog event / screen names → Turkish titles for the panel. The raw name stays available as
 * a hover hint. Groups colour the "most used" bars by what an event is about (EVENT_GROUPS order =
 * categorical colour slot), so a colour always means the same feature area.
 */
export const EVENT_GROUPS = ['Seyahat', 'Bütçe', 'Bavul', 'Kasa', 'Pro & satın alma', 'Uygulama', 'Hesap & ayarlar'] as const;
export type EventGroup = (typeof EVENT_GROUPS)[number];

/** Events of the app's TelemetryService and the PostHog SDK's lifecycle events. */
const EVENTS: Record<string, [label: string, group: EventGroup]> = {
  'Application Opened': ['Uygulama Açılışı', 'Uygulama'],
  'Application Backgrounded': ['Arka Plana Alındı', 'Uygulama'],
  'Application Installed': ['Uygulama Yüklendi', 'Uygulama'],
  'Application Updated': ['Uygulama Güncellendi', 'Uygulama'],
  'Deep Link Opened': ['Bağlantıyla Açıldı', 'Uygulama'],
  $screen: ['Ekran Görüntüleme', 'Uygulama'],
  $exception: ['Uygulama Hatası', 'Uygulama'],
  trip_created: ['Seyahat Oluşturma', 'Seyahat'],
  expense_logged: ['Harcama Kaydı', 'Bütçe'],
  checklist_action: ['Bavul Öğesi', 'Bavul'],
  document_uploaded: ['Kasa İşlemi', 'Kasa'],
  paywall_viewed: ['Pro Ekranı Görüntüleme', 'Pro & satın alma'],
  pro_gate_hit: ['Pro Özelliğine Takılma', 'Pro & satın alma'],
  purchase_started: ['Satın Alma Başlatma', 'Pro & satın alma'],
  purchase_completed: ['Satın Alma Tamamlama', 'Pro & satın alma'],
  purchase_restored: ['Satın Alımı Geri Yükleme', 'Pro & satın alma'],
  pro_status_changed: ['Pro Durumu Değişikliği', 'Pro & satın alma'],
  onboarding_started: ['Tanıtım Başlangıcı', 'Hesap & ayarlar'],
  onboarding_step_viewed: ['Tanıtım Adımı', 'Hesap & ayarlar'],
  onboarding_completed: ['Tanıtım Tamamlama', 'Hesap & ayarlar'],
  preference_changed: ['Ayar Değişikliği', 'Hesap & ayarlar'],
};

/** Screen names come from the Flutter route observer (`/` = first route) and the Android SDK (activity names). */
const SCREENS: Record<string, string> = {
  '/': 'Ana Ekran',
  MainActivity: 'Uygulama Penceresi (Android)',
};

export function eventLabel(raw: string): { label: string; group: EventGroup | null } {
  const known = EVENTS[raw];
  return known ? { label: known[0], group: known[1] } : { label: raw, group: null };
}

export const screenLabel = (raw: string) => SCREENS[raw] ?? raw;
