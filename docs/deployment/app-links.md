# App Links — `packbuddy.sleepyheadai.co`

Buddy QR kodları `https://packbuddy.sleepyheadai.co/buddy/@kullaniciadi` adresini taşır. Uygulama bu adresi ve
`packbuddy://buddy/@kullaniciadi` biçimini zaten işler (`lib/features/profile/domain/buddy_link.dart`).
Doğrulanmış App Link olunca bağlantı, seçici göstermeden doğrudan uygulamayı açar.

Şablonlar: [`app-links/.well-known/assetlinks.json`](app-links/.well-known/assetlinks.json),
[`app-links/buddy/index.html`](app-links/buddy/index.html).

## 1. `assetlinks.json` hazırlığı

1. Play Console → Kurulum → Uygulama bütünlüğü → **Uygulama imzalama**: “Uygulama imzalama anahtarı sertifikası”
   SHA-256 parmak izini kopyalayın (Play’den indirilen sürümler bu anahtarla imzalanır).
2. Yerel/yan yükleme testleri için yükleme anahtarının parmak izini de ekleyin:
   `keytool -list -v -keystore <upload-keystore.jks> -alias <alias>`
3. Şablondaki `REPLACE_WITH_...` değerlerini bu parmak izleriyle (büyük harf, `:` ayraçlı) değiştirin.

## 2. Barındırma (Firebase Hosting — Spark’ta da çalışır)

Gereksinimler: HTTPS, yönlendirmesiz `200`, `Content-Type: application/json`, yol tam olarak
`/.well-known/assetlinks.json`.

Ayrı bir klasör (örn. `hosting/`) oluşturup şablonları kopyalayın:
```
hosting/.well-known/assetlinks.json
hosting/buddy/index.html
```
`firebase.json`’a ekleyin:
```json
"hosting": {
  "public": "hosting",
  "ignore": ["firebase.json", "**/node_modules/**"],
  "rewrites": [{ "source": "/buddy/**", "destination": "/buddy/index.html" }],
  "headers": [{
    "source": "/.well-known/assetlinks.json",
    "headers": [{ "key": "Content-Type", "value": "application/json" }]
  }]
}
```
Sonra Console → Hosting → Özel alan adı ekle → `packbuddy.sleepyheadai.co` (DNS’e verilen TXT/A kayıtlarını girin)
ve `firebase deploy --only hosting --project packbuddy-1`.

Doğrulama:
```bash
curl -sI https://packbuddy.sleepyheadai.co/.well-known/assetlinks.json   # 200 + application/json, Location yok
```
Google aracı: `https://digitalassetlinks.googleapis.com/v1/statements:list?source.web.site=https://packbuddy.sleepyheadai.co&relation=delegate_permission/common.handle_all_urls`

## 3. `/buddy/` yönlendirme sayfası

`app-links/buddy/index.html` uygulama yüklü değilken (veya doğrulama tamamlanmadan) açılan sayfadır:
- Android’de `intent://buddy/@handle#Intent;scheme=packbuddy;package=com.sleepyhead.packbuddy;…` ile uygulamayı açmayı dener,
  yüklü değilse Play Store’a düşer.
- Diğer platformlarda Play Store bağlantısı ve kullanıcı adını gösterir.
- Kullanıcı adını yalnızca `^[a-z0-9_]{3,20}$` (uygulamadaki kural) sağlıyorsa kullanır; sayfaya ham metin yazmaz.

## 4. Android manifest’te `autoVerify` etkinleştirme

`assetlinks.json` canlıya alındıktan **sonra** `android/app/src/main/AndroidManifest.xml` içindeki https
intent-filter’ına `android:autoVerify="true"` ekleyin:
```xml
<intent-filter android:autoVerify="true">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="https" android:host="packbuddy.sleepyheadai.co" android:pathPrefix="/buddy/" />
</intent-filter>
```
(Dosya canlı değilken eklemek zararsızdır ama doğrulama başarısız olur ve Android 12+ bağlantıyı tarayıcıda açar.)

Cihazda kontrol (Android 12+):
```bash
adb shell pm verify-app-links --re-verify com.sleepyhead.packbuddy
adb shell pm get-app-links com.sleepyhead.packbuddy        # packbuddy.sleepyheadai.co: verified
adb shell am start -a android.intent.action.VIEW -d "https://packbuddy.sleepyheadai.co/buddy/@test"
```
