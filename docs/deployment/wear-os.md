# Canlı ilerleme bildirimi ve Wear OS (U5-B)

## Telefon: canlı ilerleme bildirimi

- Seyahat detayı → "Canlı ilerleme bildirimi" anahtarı (yalnızca Android, bitmemiş seyahatler). Bildirimdeki
  **Kapat** düğmesi de kapatır; anahtar uygulamaya dönünce gerçek durumu yeniden okur.
- İçerik: başlık = seyahat adı, metin = aşama (`Kalan gün: N` / yolculuk günü / seyahatte) · bavul yüzdesi.
  Android 16+ (API 36) `Notification.ProgressStyle`, altında standart `setProgress`.
- Sessiz kanal (`packbuddy_live_trip`, IMPORTANCE_LOW). Aşama gece yarısından sonra kendiliğinden ilerler
  (inexact alarm), yeniden başlatmadan sonra geri gelir, seyahat bitince kalkar. Kod: `TripCompanion.kt`,
  `lib/core/services/trip_companion_service.dart`.

## Saat: `android/wear` modülü

- Compose for Wear OS ekranı + kutucuk (Tile) + Data Layer dinleyicisi. Telefon bir sonraki seyahatin
  özetini `/packbuddy/trip` yoluna yazar: başlık, tarih günleri, bavul yüzdesi, en fazla 3 bilet satırı
  (belge başlığı + notu, ör. PNR/koltuk; 140 karakter). **Görsel, dosya yolu, depolama yolu ve PIN gönderilmez;
  "Özel" belgeler hiç gönderilmez.**
- Telefon yalnızca saatte PackBuddy yüklüyse (`packbuddy_wear` capability) yazar. Çıkışta ve hesap silmede
  veri silinir.
- Data Layer yalnızca **aynı paket adı ve aynı imza** ile çalışır: `:wear` release derlemesi telefonla aynı
  `android/key.properties` yükleme anahtarını kullanır.

## Yayın (tek seferlik)

1. Play Console → Uygulama → **Form faktörleri** → Wear OS ekleyin (ekran görüntüleri, Wear OS kalite
   yönergeleri onayı).
2. Saat paketi: `cd android && ./gradlew :wear:bundleRelease` → `build/wear/outputs/bundle/release/wear-release.aab`.
   Wear OS'a özel sürüm kanalına (track) yükleyin. `versionCode` = 300000000 + pubspec build numarası,
   telefonla çakışmaz.
3. Not: `flutter build apk/appbundle` Gradle'da `assemble*/bundle*` görevini tüm modüllerde çalıştırdığı için
   `:wear` da derlenir; Flutter yalnızca telefon çıktısını kullanır.
