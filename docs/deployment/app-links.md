# App Links ve içerik CDN'i — `packbuddy.sleepyheadai.co`

Aynı Firebase Hosting sitesi (`firebase.json` → hosting hedefi `packbuddy-web`, klasör `hosting/public/`) üç işi yapar:

| Yol | Ne |
|---|---|
| `/.well-known/assetlinks.json` | Android App Links doğrulaması |
| `/buddy/@kullaniciadi` | Buddy QR bağlantısı (uygulama yoksa yönlendirme sayfası) |
| `/invite/PB-XXXX-XXXX` | Seyahat daveti (U8-A; WhatsApp/Telegram'dan doğrudan uygulamayı açar) |
| `/content/manifest.json`, `/content/<ad>.v<n>.json` | Havayolu / varış rehberi içerik paketi (U4-A, `serveContent` fonksiyonuna rewrite, CDN önbellekli) |

Uygulama tarafı: `lib/features/profile/domain/buddy_link.dart`, `lib/features/budget/domain/invite_link.dart`,
`lib/core/services/remote_content_service.dart`. Manifest'teki `https` intent-filter'ı `android:autoVerify="true"` ile
`/buddy/` ve `/invite/` yollarını kapsar.

## 1. Tek seferlik: `assetlinks.json` parmak izleri

1. Play Console → Kurulum → Uygulama bütünlüğü → **Uygulama imzalama**: "Uygulama imzalama anahtarı sertifikası"
   SHA-256 parmak izini kopyalayın (Play'den indirilen sürümler bu anahtarla imzalanır).
2. Yerel/yan yükleme testleri için yükleme anahtarının parmak izi:
   `keytool -list -v -keystore <upload-keystore.jks> -alias <alias>`
3. `hosting/public/.well-known/assetlinks.json` içindeki `REPLACE_WITH_...` değerlerini bu parmak izleriyle
   (büyük harf, `:` ayraçlı) değiştirin. Yer tutucu kalırsa doğrulama başarısız olur ve Android 12+ bağlantıyı
   tarayıcıda açar (yönlendirme sayfası yine `packbuddy://` ile uygulamayı açmayı dener).

## 2. Tek seferlik: Hosting sitesi ve alan adı

- `.firebaserc`: `packbuddy-web` hedefi `packbuddy-1` (varsayılan site) sitesine bağlı. Başka bir site kullanılacaksa
  `firebase target:apply hosting packbuddy-web <site-id>`.
- Console → Hosting → bu site → Özel alan adı ekle → `packbuddy.sleepyheadai.co` (DNS TXT/A kayıtları).
- `serveContent` fonksiyonu `europe-west1`'de; Hosting rewrite'ı bölgeyi `firebase.json`'dan alır.
- Dağıtım (önce fonksiyonlar, sonra hosting):
  ```bash
  firebase deploy --only functions:serveContent,functions:adminPublishContent,functions:adminGetContent --project packbuddy-1
  firebase deploy --only hosting:packbuddy-web --project packbuddy-1
  ```

Doğrulama:
```bash
curl -sI https://packbuddy.sleepyheadai.co/.well-known/assetlinks.json   # 200 + application/json, Location yok
curl -s  https://packbuddy.sleepyheadai.co/content/manifest.json          # ilk yayından sonra 200
```
Google aracı: `https://digitalassetlinks.googleapis.com/v1/statements:list?source.web.site=https://packbuddy.sleepyheadai.co&relation=delegate_permission/common.handle_all_urls`

## 3. Yönlendirme sayfaları

`hosting/public/buddy/index.html` ve `hosting/public/invite/index.html` uygulama yüklü değilken (veya doğrulama
tamamlanmadan) açılır:
- Android'de `intent://…#Intent;scheme=packbuddy;package=com.sleepyhead.packbuddy;…` ile uygulamayı açmayı dener,
  yüklü değilse Play Store'a düşer.
- Yalnızca uygulamanın kuralına uyan değeri kullanır (kullanıcı adı `^[a-z0-9_]{3,20}$`, davet kodu sunucunun
  alfabesi); sayfaya ham metin yazmaz. Davet sayfası `Referrer-Policy: no-referrer` ile kodu dışarı sızdırmaz.

## 4. Davetler sunucu fonksiyonuna bağlı

Davet ile katılma `joinTripByInvite` fonksiyonundan geçer; uygulama `--dart-define=PB_SERVER_FUNCTIONS=true` ile
derlenmedikçe davet bağlantısı yakalanır ama yok sayılır (docs/deployment/blaze-rollout-checklist.md). Bağlantı
katılımı kendiliğinden yapmaz: kod dolu "Seyahate katıl" penceresini açar, kullanıcı onaylar.

## 5. Cihazda kontrol (Android 12+)

```bash
adb shell pm verify-app-links --re-verify com.sleepyhead.packbuddy
adb shell pm get-app-links com.sleepyhead.packbuddy        # packbuddy.sleepyheadai.co: verified
adb shell am start -a android.intent.action.VIEW -d "https://packbuddy.sleepyheadai.co/invite/PB-ABCD-EF23"
```

## 6. İçerik yayını (U4-A)

Yönetim paneli → **İçerik**: JSON düzenle → Yayınla. Sunucu yeniden doğrular, değiştirilemez `<ad>.v<n>.json`
dosyasını ve SHA-256'lı manifesti Cloud Storage `content/` altına yazar. Telefonlar manifesti günde en fazla bir
kez okur, yalnızca sürüm değiştiyse dosyayı indirir, SHA-256'yı doğrular ve bir sonraki açılışta uygular; ağ yoksa
veya özet uyuşmazsa gömülü veriyle devam eder. Firestore okuması yoktur.
