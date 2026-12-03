# PackBuddy Admin Panel

Bağımsız web yönetim paneli (React + Vite + TypeScript). Firebase Hosting hedefi **`packbuddy-admin`** →
`https://packbuddy-admin-panel.web.app`. Mobil uygulamada admin kodu yoktur; tüm yönetim buradan yapılır.

## Kurulum

```bash
cd admin-panel
npm ci
cp .env.example .env          # web uygulaması yapılandırmasını doldurun (aşağıya bakın)
npm run dev                   # http://localhost:5175
npm run typecheck && npm run lint && npm test && npm run build
```

Tek seferlik Firebase hazırlığı (proje sahibi):

1. Web uygulaması: `firebase apps:create web "PackBuddy Admin" --project packbuddy-1`, ardından
   `firebase apps:sdkconfig web <appId>` → değerleri `.env` dosyasına yazın.
2. Hosting sitesi: `firebase hosting:sites:create packbuddy-admin-panel --project packbuddy-1`
   (hedef `.firebaserc` içinde tanımlı).
3. Auth → Ayarlar → **Yetkili alan adları**: `packbuddy-admin-panel.web.app` ekleyin; Google sağlayıcısı açık olmalı.
4. Admin yetkisi: `cd functions && npm run admin:claim -- grant <e-posta> --project packbuddy-1`
   (çıkış yapıp yeniden giriş gerekir).
5. Kasa önizlemesi için Storage CORS: `gcloud storage buckets update gs://packbuddy-1.firebasestorage.app --cors-file=admin-panel/storage-cors.json`
6. PostHog analitiği (AB, proje 305038): `firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY --project packbuddy-1`
   (kişisel anahtar, `query:read` yetkisi) ve ardından `adminPaywallFunnel` fonksiyonunu yeniden yayınlayın.
   `POSTHOG_HOST` / `POSTHOG_PROJECT_ID` `functions/.env.packbuddy-1` içinde değiştirilebilir. Anahtar `unset` iken panel
   “PostHog bağlı değil” gösterir. Tüm PostHog kartları tek callable'dan gelir: `period`
   `live_30m | today_24h | 7d | 30d | 90d` (eski `days: 7|30|90` da kabul edilir); sunucu önbelleği canlı için 45 sn,
   diğerleri için 5 dk; “PostHog’dan taze veri çek” / canlı “Yenile” = `forceRefresh`. Yeni fonksiyon eklenmez.
7. Deploy: `firebase deploy --only firestore,functions,hosting:packbuddy-admin --project packbuddy-1`
   (indeksler + kurallar + fonksiyonlar + panel). İlk gece özetini Bakım → “Analitik özeti üret” ile hemen oluşturun.

Emülatörle yerel çalışma: `.env` içinde `VITE_USE_EMULATORS=true`, sonra kök dizinde
`firebase emulators:start --only auth,firestore,functions,storage`.

## Güvenlik modeli

- **Giriş kapısı:** yalnızca Google ile giriş + ID token’da `admin: true` ve `email_verified: true`
  (`firestore.rules` `isAdmin()` ile aynı test). Aksi hâlde oturum anında kapatılır. Oturum sekme kapanınca biter.
- **Kurallar** her yazmayı yeniden doğrular; panel ek bir yetki katmanı değildir.
- **Denetim kaydı** (`admin_audit_logs`): ekleme-yalnızca; kurallar `createdAt == request.time` ve
  `adminEmail == token.email` ister. Kullanıcıya dokunan her işlem kaydını aynı `writeBatch` içinde yazar.
- **Kasa görüntüleyici:** destek no + gerekçe girilmeden hiçbir anahtar/dosya çekilmez; önce denetim kaydı
  yazılır. Çözme Web Crypto ile yalnızca tarayıcı belleğinde yapılır (PBENC2 = AES-256-GCM, PBENC1 = eski
  AES-CBC); pencere kapanınca object URL iptal edilir ve tamponlar sıfırlanır.
- **Sunucu işlemleri** (callable, `functions/src/admin/`): kalıcı silme, kullanıcı bildirimi/e-postası,
  inaktiflik taraması, istatistik özeti, Remote Config okuma/yayınlama, PostHog hunisi — hepsi `requireAdmin`.
- Hosting başlıkları: sıkı CSP, `frame-ancestors 'none'`, `no-referrer`, `noindex`.

## Blaze maliyet koruması

| Kural | Nasıl zorlanıyor |
|---|---|
| Tam koleksiyon `.get()` / `onSnapshot` yok | ESLint `no-restricted-imports`: Firestore okuma fonksiyonları yalnızca `src/lib/reads.ts` içinde |
| Listeler 25’lik sayfalar | `pageOf()` her sorguya `limit(25)` + cursor ekler (`usePager`) |
| Sayımlar sunucuda | `countOf()` / `aggregateOf()` → `getCountFromServer` / `getAggregateFromServer` |
| Dağılımlar tek dokümandan | gece özeti `admin_stats/latest` (1 okuma) — `adminStatsNightly` 03:30 TR |
| Tekrarlı okuma yok | oturum içi TTL önbellek (10 dk); üst çubuktaki **Yenile** önbelleği temizler |
| Görünürlük | üst çubukta **Oturum okuma** sayacı (aggregation = 1 okuma / 1000 kayıt, min 1) |
| Dönem seçici (Canlı 30 dk / Bugün 24 sa / 7 / 30 / 90 gün) okuma eklemez | karşılaştırmalar gece özetinin `daily` serisinden (yalnızca gün bazlı dönemler), uygulama içi analitik ve saatlik / dakikalık seriler PostHog'dan gelir |
| Pro sayısı anlık | tek `count()` (OR: `adminGrantedPro` / `playSubscription.active`) − süresi dolmuş tanımlar; yalnızca tek alanlı otomatik indeksler |

Gece özeti her gün users/trips/expenses/itinerary/documents dokümanı başına ~1 okuma yapar (`select()` ile).
Koleksiyonlar ~1M dokümanı geçince `server_updated_at` delta’larına geçin (`functions/src/admin/stats.ts`).

## Yeni özellik / metrik ekleme

Tek dosya: **`src/config/featureRegistry.ts`**. Bir `FeatureDef` girdisi; panel KPI kartlarını, grafikleri ve
Remote Config kontrollerini otomatik üretir.

```ts
{
  id: 'tripNotes', section: 'usage', title: 'Seyahat notları',
  kpis: [
    // canlı count(): koleksiyon + filtre (değer zamanla değişiyorsa { isoDaysAgo | tsDaysAgo | nowIso })
    { id: 'notes', label: 'Not', value: { live: 'trip_notes' } },
    { id: 'notes7', label: 'Son 7 gün', value: { live: 'trip_notes', where: [['createdAt', '>=', { isoDaysAgo: 7 }]] }, of: { live: 'trip_notes' } },
  ],
  charts: [
    // yüksek kardinaliteli dağılım → gece özetinden (dist.<anahtar>)
    { id: 'noteLang', title: 'Not dili', kind: 'bar', source: { dist: 'noteLanguage', labels: 'language' } },
  ],
  params: [
    // BOOLEAN → Remote Config sayfasında özellik bayrağı anahtarı; şablonda yoksa yayınlayınca eklenir
    { key: 'trip_notes_enabled', label: 'Seyahat notları', valueType: 'BOOLEAN', defaultValue: 'false', description: 'Özellik bayrağı' },
  ],
}
```

- `overview: true` → KPI / grafik Genel Bakış’ta da görünür.
- Kart altı mini grafik (ve tıklayınca açılan detay penceresi) yalnızca gerçek zaman serisi olan kartlarda çıkar:
  PostHog değerleri, `{ period }` akışları ya da `history: { posthog: 'users' }`. Tekil sayaçlarda grafik yoktur.
- Grafik bileşenleri `src/components/charts/` altında (harici grafik kütüphanesi yok): `InteractiveSparkline`,
  `InteractiveTrendChart`, `MetricDetailModal`; satırlar `{ label, value, prev_value, prevLabel }` biçimindedir.
- Yeni uygulama olayları panelde ham ad yerine okunur başlıkla görünür (`humanize`); Türkçe adı ve grubu için
  `src/lib/eventLabels.ts` → `EVENTS` sözlüğüne bir satır ekleyin.
- Değer kaynakları: `{ live }` canlı aggregation (`anyOf` = tek alanlı filtrelerin OR’u, `less` = çıkarılacak sayım),
  `{ stat: 'rates.x' }` gece özetinden sayı, `{ statSum: 'dist.x' }` dağılım toplamı.
- Yeni bir **dağılım** için `functions/src/admin/stats.ts` içinde ilgili `scan(...)` bloğuna tek satır
  `count(c('noteLanguage'), ...)` ekleyin; panel `dist.noteLanguage` olarak okur.
- Yeni bir **koleksiyon** için `src/lib/lib.test.ts` içindeki izinli koleksiyon listesini güncelleyin ve
  `firestore.rules` admin okumasını kontrol edin. Sayısal bir RC parametresine sınır gerekiyorsa
  `functions/src/admin/remoteConfig.ts` `RC_BOUNDS` (ve uygulamadaki `RemoteConfigService`) güncellenir.

## Mobil ↔ panel şema sözleşmesi

Panelin okuduğu `users/{uid}` alanları uygulama tarafından yazılır: `appPlatform`, `appVersion`, `appBuild`
(her girişte/aktiflikte), `lastActiveAt`, `createdAt` (ISO), `legalAnalyticsConsent`,
`marketingNotificationsOptIn`, `fcmTokens`; rızaya bağlı `liveCity` / `liveCountryCode` / `sessionCount`.
Sunucu yazar: `playSubscription` (`active`, `state`, `productId`, `autoRenewing`, `inTrial`, `basePlanId`),
`vaultUsage`. Sözleşme testleri: `test/admin_panel/admin_schema_contract_test.dart` (uygulama) ve
`functions/test/admin_panel.test.ts` (sunucu + kurallar).
