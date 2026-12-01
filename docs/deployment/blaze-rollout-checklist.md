# Canlıya geçiş — tekleşmiş kontrol listesi (Faz 3–8)

Proje: `packbuddy-1` · Firestore: `eur3` · Functions: `europe-west1` (kota tetikleyicileri: Storage kovasının bölgesi)

Adımları **bu sırayla** uygulayın. Her adımın “Doğrula” maddesi tamamlanmadan bir sonrakine geçmeyin.
1–5. adımlar Spark planında yapılabilir; sunucu fonksiyonları 6. adımdaki Blaze geçişinden sonra gelir.

> Uygulama, `PB_SERVER_FUNCTIONS` bayrağı olmadan derlendiği sürece hiçbir sunucu fonksiyonunu çağırmaz;
> Spark akışları (yerel satın alma yetkisi, re-auth ile PIN sıfırlama, istemci taraflı hesap silme) aynen çalışır.
> Bayrağı açık sürüm, ancak 12. adımda yayına alınır.

| Faz | Sunucu / konsol tarafında gerektirdiği | Adım |
|---|---|---|
| 3 | Admin claim, kurallar, Blaze, Trigger Email, 11 fonksiyon, Play API + RTDN, TTL | 2, 6–10 |
| 4 | `firestore.rules` (owner / editor / viewer rolleri, `settlements`), composite indeksler, `deleteAccount` yeniden deploy | 2, 3, 8 |
| 5 | Sunucu değişikliği yok (hatırlatmalar cihazda); bildirim izni + Play “Veri güvenliği” kontrolü | 12 |
| 6 | `firestore.rules` (`server_updated_at` damgası), `server_updated_at` indeksleri, `joinTripByInvite` yeniden deploy | 2, 3, 8, 14 |
| 7 | `firestore.rules` alt koleksiyon düzeltmesi, Remote Config parametreleri, `entitlement` yeniden deploy, Play uygulama içi güncelleme | 2, 4, 8, 12, 14 |
| 8 | Release (R8) derlemesi + tam regresyon | 1 |

---

## 0. Ön koşullar

- [ ] Flutter 3.47.9 (CI ile aynı), Node.js 22+, `firebase-tools` ≥ 15 (`firebase --version`)
- [ ] JDK 21+ (yerel emülatör testleri için; örn. Android Studio JBR: `C:\Program Files\Android\Android Studio\jbr`)
- [ ] Google Cloud CLI (`gcloud`) — admin claim betiği, IAM ve TTL adımları için
- [ ] Play Console’da yönetici erişimi; `android/key.properties` + upload keystore (git’e girmez)
- [ ] `main` dalında GitHub Actions **CI** yeşil (Flutter + Functions işleri)

## 1. Sürüm öncesi yerel doğrulama (Faz 8 kalite kapısı)

```bash
flutter pub get
flutter gen-l10n && git diff --exit-code -- lib/l10n   # ARB ↔ üretilen dosyalar senkron
flutter analyze lib/ && flutter analyze test/          # 0 sorun
flutter test                                           # tüm test/ (20 dil × 3 boyut × açık/koyu × 1.3x matrisi dahil)
flutter build apk --release                            # R8 + kaynak küçültme; key.properties varsa imzalı

cd functions
npm ci && npm run build && npm run lint
npm test            # Auth + Firestore + Storage emülatörü: kurallar, roller, sync v2 damgaları
```
- [ ] Doğrula: release APK’yı gerçek cihaza kurun (`adb install -r build/app/outputs/flutter-apk/app-release.apk`) ve
      R8’in kırabileceği akışları elle deneyin: kasa QR / belge tarama (`mobile_scanner`), seyahat davet kodu, Pro
      satın alma ekranı, ikonlar ve offline fontlar, Remote Config sınırları (ör. 3. ücretsiz seyahat engeli).

## 2. Spark’tayken: admin custom claim → sonra kurallar (kendini kilitlememek için)

`firestore.rules` / `storage.rules` admin’i **yalnızca** `admin: true` claim’i ile tanır; sabit e-posta kaldırıldı.
Claim atanmadan kurallar deploy edilirse admin paneli ve kasa destek erişimi kapanır. Bu adım Blaze gerektirmez.
Bu deploy Faz 4 (roller, `settlements`), Faz 6 (`server_updated_at` damgası) ve Faz 7 (alt koleksiyon eşleşmesi)
kural değişikliklerini de birlikte yayına alır. Damga kuralı geriye uyumludur: alanı göndermeyen eski uygulama
sürümlerinin yazmaları reddedilmez.

1. [ ] Kimlik bilgisi (proje sahibi hesabıyla):
   ```bash
   gcloud auth application-default login
   gcloud auth application-default set-quota-project packbuddy-1
   ```
   gcloud yoksa: Console → Proje ayarları → Hizmet hesapları → yeni özel anahtar →
   `GOOGLE_APPLICATION_CREDENTIALS=<yol>` ile çalıştırın ve işiniz bitince anahtarı Console’dan **silin**.
2. [ ] Claim ata:
   ```bash
   cd functions
   npm run admin:claim -- grant sleepyheadaitr@gmail.com --project packbuddy-1
   npm run admin:claim -- list --project packbuddy-1   # hesap listede, verified=true
   ```
   Betik doğrulanmamış e-postaya claim vermez (kurallar `email_verified` ister).
3. [ ] Admin hesabı uygulamadan **çıkış yapıp tekrar girsin** (ID token claim’i taşısın; aksi hâlde ≤ 1 saat).
4. [ ] Ancak şimdi kuralları deploy edin:
   ```bash
   firebase deploy --only firestore:rules,storage --project packbuddy-1
   ```
   `storage.rules` Firestore’u okuduğu (kota) için CLI, Storage servis ajanına Firestore okuma izni vermeyi sorar → **Evet**.
   Reddedilirse kasa yüklemeleri reddedilir.
5. [ ] Doğrula: web admin paneli (15. adım) açılıyor, bir kullanıcının kasa belgesi görüntülenebiliyor, denetim kaydı yazılıyor;
   normal hesapla kasa yüklemesi çalışıyor; paylaşımlı seyahatte izleyici (viewer) rolündeki hesap harcama ekleyemiyor,
   düzenleyici (editor) ekleyebiliyor; “Ödendi” işaretlemesi `settlements` koleksiyonuna yazılıyor.

**Geri alma:** Console → Firestore/Storage → Rules → önceki sürüm “Publish”. Claim’i kaldırmak:
`npm run admin:claim -- revoke <e-posta> --project packbuddy-1` (refresh token’ları da iptal eder).

## 3. Firestore indeksleri (Faz 4 + Faz 6)

Sync v2, her koleksiyonu `server_updated_at` imlecine göre sayfalar; indeksler hazır olmadan bu sürümün sorguları
`FAILED_PRECONDITION` ile düşer. Bu yüzden indeksler **uygulama yayınından önce** deploy edilir ve tamamlanması beklenir.

```bash
firebase deploy --only firestore:indexes --project packbuddy-1
```
- `firestore.indexes.json`: 9 composite indeks — `trips`, `expenses`, `documents`, `checklist_items`,
  `itinerary_items` için `(user_id, server_updated_at)`; `trips (collaborators, server_updated_at)`;
  `expenses`, `itinerary_items`, `settlements` için `(trip_id, server_updated_at)` — ve `users.lastLoginAt` alan istisnası.
- CLI dosyada olmayan eski indeksleri (`userId` / `updated_at`) silmeyi sorarsa **Hayır** deyin: Play’de canlı eski
  bir sürüm varsa onun eşitlemesi bu indekslere dayanır. Temizlik 14. adımda yapılır.
- [ ] Doğrula: Console → Firestore → Indexes’te 9 indeksin durumu **Enabled** (oluşturma veri miktarına göre dakikalar sürebilir).

## 4. Remote Config parametreleri (Faz 7)

Console → Remote Config → her parametreyi **Number** tipinde, aşağıdaki varsayılanla oluşturun ve **Publish** edin.
Uygulama aynı değerleri gömülü varsayılan olarak taşır; çevrimdışı ve ilk açılışta bunlar geçerlidir.

| Parametre | Varsayılan | İzinli aralık (istemci kırpar) | Not |
|---|---|---|---|
| `free_max_trips` | 2 | 1–50 | Ücretsiz toplam seyahat |
| `free_max_active_trips` | 1 | 1–50 | Aynı anda aktif seyahat |
| `free_max_itinerary_activities_per_day` | 3 | 1–100 | Gün başına plan etkinliği |
| `free_max_vault_docs` | 5 | 1–5 | Sunucu `LIMITS` ile kırpılır: yalnızca sıkılaştırılabilir |
| `free_max_cloud_mb` | 50 | 1–50 | 〃 |
| `max_single_file_mb` | 10 | 1–10 | 〃 |
| `pro_max_cloud_gb` | 5 | 1–5 | 〃 |
| `update_min_build` | 0 | 0–2100000000 | Bu `versionCode`’un altı: zorunlu (Immediate) güncelleme + engelleyici ekran |
| `update_recommended_build` | 0 | 0–2100000000 | Bu `versionCode`’un altı: esnek (Flexible) güncelleme + yeniden başlat bandı |

- Güncelleme eşiklerini ilk yayında **0** bırakın (kapalı). Eşik yalnızca Play’de gerçekten yayımlanmış daha yeni bir
  `versionCode` varken etkilidir: Play güncelleme sunmuyorsa, çevrimdışıysa veya uygulama Play’den kurulmadıysa
  uygulama hiçbir zaman engellemez (fail-open).
- İstemci önbelleği release’te 12 saattir; değişiklikler kullanıcılara en geç bir sonraki çekimde ulaşır.
- [ ] Doğrula: Console’da 9 parametre yayında; test cihazında `free_max_trips` geçici olarak 1 yapılınca 2. seyahat
      Pro duvarına takılıyor (sonra 2’ye geri alın).

## 5. Spark kontrol noktası

- [ ] 2–4. adımlar tamam. Sunucu fonksiyonlarını kullanmayacaksanız (bayraksız sürüm) 12. adıma atlayabilirsiniz.

## 6. Blaze planına geçiş

- [ ] Console → Usage and billing → Modify plan → Blaze
- [ ] Bütçe uyarısı (örn. 10 USD, %50/%90/%100 e-posta)

## 7. Trigger Email eklentisi (e-posta OTP sağlayıcısı)

```bash
firebase ext:install firebase/firestore-send-email --project packbuddy-1
```
- Konum: `europe-west1` · Koleksiyon: `mail` · SMTP bağlantı URI’si (secret olarak) · Varsayılan FROM: `PackBuddy <no-reply@sleepyheadai.co>`
- [ ] Doğrula: Console’dan `mail` koleksiyonuna `{to: ["siz@..."], message: {subject: "test", text: "test"}}` ekleyin → e-posta gelir, dokümana `delivery.state: SUCCESS` yazılır.

> Not: Admin panelinin kuyruğa yazdığı uyarı e-postaları da bundan sonra gerçekten gönderilir. Kurulumdan önce
> kuyruğa yazılmış eski dokümanlar gönderilmez. Sağlayıcı değiştirmek için `functions/src/core/deps.ts` içindeki
> `EmailSender` uygulamasını değiştirmeniz yeterli.

## 8. Functions deploy — tek komut

```bash
firebase deploy --only functions --project packbuddy-1
```
Bu deploy Faz 4 (`deleteAccount` paylaşımlı seyahatlerdeki `settlements` ve rol kayıtlarını da siler), Faz 6
(`joinTripByInvite` `server_updated_at` damgası yazar) ve Faz 7 (`LIMITS` / yetki hesabı) değişikliklerini içerir.
Fonksiyonlar daha önce deploy edildiyse aynı komutla güncellenir.
- İlk deploy `VAULT_BUCKET_REGION` parametresini sorar: Console → Storage’da varsayılan kovanın konumunu girin
  (örn. `us-central1`). Değer `functions/.env.packbuddy-1` dosyasına kaydedilir; bu dosyayı commit edin.
- Gerekli API’leri (Cloud Functions, Cloud Build, Artifact Registry, Eventarc, Pub/Sub, Cloud Run) CLI etkinleştirir.
- `play-rtdn` Pub/Sub konusu bu deploy ile oluşur.
- [ ] Doğrula: `firebase functions:list --project packbuddy-1` → 11 fonksiyon:
  `verifyPurchase, playRtdn, vaultQuotaOnFinalize, vaultQuotaOnDelete, broadcastPush, userNotificationPush,
  deleteAccount, createTripInvite, joinTripByInvite, requestVaultPinResetCode, verifyVaultPinResetCode`

## 9. Google Play: anahtarsız API erişimi + RTDN

1. [ ] Google Play Android Developer API’yi etkinleştirin:
   `gcloud services enable androidpublisher.googleapis.com --project packbuddy-1`
2. [ ] Play Console → Kullanıcılar ve izinler → Yeni kullanıcı davet et:
   `719651073535-compute@developer.gserviceaccount.com` (Functions çalışma servis hesabı; JSON anahtar **oluşturmayın**).
   Uygulama izinleri: “Finansal verileri görüntüleme” + “Siparişleri ve abonelikleri yönetme”.
   İzinlerin yayılması 24–36 saat sürebilir; bu sürede `verifyPurchase` `play_unavailable` döner ve uygulama
   çevrimdışı yerel yetkiye düşer (kullanıcı Pro’yu kaybetmez).
3. [ ] RTDN yayıncı izni:
   ```bash
   gcloud pubsub topics add-iam-policy-binding play-rtdn --project packbuddy-1 \
     --member=serviceAccount:google-play-developer-notifications@system.gserviceaccount.com \
     --role=roles/pubsub.publisher
   ```
4. [ ] Play Console → Para kazanma kurulumu → Gerçek zamanlı geliştirici bildirimleri:
   Konu `projects/packbuddy-1/topics/play-rtdn`, içerik “Abonelikler, geçersiz kılınan satın alımlar …” → **Test bildirimi gönder**.
5. [ ] Doğrula: `firebase functions:log --only playRtdn --project packbuddy-1` → `RTDN: test notification received`.

## 10. Firestore TTL (önerilir, maliyet/temizlik)

```bash
for c in rate_limits vault_pin_otps trip_invites; do
  gcloud firestore fields ttls update expiresAt --collection-group=$c --enable-ttl --project packbuddy-1
done
```
Sunucu koleksiyonları için ek composite indeks gerekmez; uygulama indeksleri 3. adımdadır.

## 11. Sunucu duman testleri (lisans test hesabıyla, eski uygulama sürümüyle)

- [ ] Admin panelinden **announcement** tipi duyuru → uygulama kapalı cihaza push gelir.
- [ ] **discount** duyurusu → yalnızca bildirim ayarlarında pazarlama iznini açmış cihaza gelir; diğerine gelmez.
- [ ] Duyuru dokümanında `push: {recipients, successCount, marketing}` özeti yazılır.
- [ ] Admin “kullanıcı uyarısı” → o kullanıcının cihazına push.

## 12. Play Console: sürüm, test kanalı, kademeli yayın

1. [ ] `pubspec.yaml` → `version: x.y.z+N`: `N` (Android `versionCode`) her yüklemede artmalı; güncelleme eşikleri (4. adım) bu sayıyı kullanır.
2. [ ] Paket (Spark sürümü bayraksız, Blaze sürümü bayraklı):
   ```bash
   flutter build appbundle --release --dart-define=PB_SERVER_FUNCTIONS=true
   ```
   R8 eşleme dosyası (`mapping.txt`) AAB’nin içinde gider; Play Console → App bundle explorer → **Downloads**’ta
   “ReTrace mapping file” görünmeli. Crashlytics eşlemesini Gradle eklentisi release derlemesinde kendisi yükler.
3. [ ] Play App Signing açık; AAB `key.properties`’teki **upload** anahtarıyla imzalı.
4. [ ] App content: **Veri güvenliği** formu kamera (belge/QR tarama), biyometrik kilit, bildirimler (seyahat
   hatırlatmaları — cihazda zamanlanır, sunucuya veri gitmez), satın alımlar ve hesap silme bağlantısıyla güncel.
5. [ ] **Dahili test** kanalına yükleyin ve doğrulayın:
   - [ ] Satın alma (lisans test hesabı) → `users/{uid}.playSubscription.active == true`, `play_purchases/{hash}` oluşur.
   - [ ] İkinci cihazda aynı hesapla giriş → Pro sunucudan gelir; başka hesapla aynı Play hesabı → Pro **açılmaz**.
   - [ ] Test aboneliğini iptal et / süresinin dolmasını bekle → RTDN sonrası Pro kapanır.
   - [ ] Paylaşım sayfasında davet kodu (`PB-XXXX-XXXX`) görünür; ikinci hesap “Seyahate katıl” ile katılır.
   - [ ] Roller: sahip üyeyi izleyiciye çevirir → izleyicide salt-okunur rozeti, ekleme/silme yok; borç mahsuplaşmada
         “Ödendi” iki cihazda canlı eşitlenir, geri al çalışır; CSV raporu paylaşılır.
   - [ ] Sync v2: iki cihaz aynı seyahati çevrimdışıyken farklı alanlarda düzenler → çevrimiçi olunca iki düzenleme de korunur;
         sahip çevrimdışıyken davetle katılan üye listeden düşmez.
   - [ ] Faz 5: etkinlikte “Haritada aç”, kasada son kullanma rozeti, belge / etkinlik / bütçe %80–%100 hatırlatmaları
         (Ayarlar’daki anahtarlar ayrı ayrı kapanır).
   - [ ] Kasa PIN sıfırlama → e-postaya 6 haneli kod gelir; yanlış kod reddedilir, doğru kod yeni PIN adımını açar.
   - [ ] Test hesabını sil → Auth kullanıcısı, Firestore verileri, `users/{uid}/` Storage dosyaları, başka seyahatlerdeki
         ortak üyelik/rol kayıtları ve mahsuplaşmalar kalkar; `deleted_accounts_archive` içine anonim kayıt düşer.
   - [ ] Ücretsiz test hesabıyla 6. kasa belgesi → yükleme reddedilir/silinir, `users/{uid}.vaultUsage.count == 5`.
6. [ ] Uygulama içi güncelleme (Faz 7) — yalnızca Play’den kurulan sürümlerde çalışır:
   dahili kanalda `N` yüklüyken `N+1`’i yayımlayın → `update_recommended_build = N+1` → “Yeniden başlat” bandı;
   `update_min_build = N+1` → engelleyici “Güncelleme gerekli” ekranı. Test bitince ikisini **0**’a döndürün.
7. [ ] Üretim kanalına kademeli yayın (örn. %10 → %50 → %100); Crashlytics ve Play “Android vitals”i her adımda izleyin.

## 13. Geri alma

- Uygulama: Play Console’da kademeli yayını durdurun; bayraksız (önceki) sürüme dönün, tüm akışlar Spark yoluna döner.
- Remote Config: Console → Remote Config → **Değişiklik geçmişi** → önceki sürüme dön. Yanlış bir eşik kullanıcıları
  gereksiz yere zorunlu güncellemeye sokarsa `update_min_build = 0` yayımlayın (en geç 12 saatlik önbellek sonunda geçerli).
- Tek fonksiyon: `firebase functions:delete <ad> --region <bölge> --project packbuddy-1`.
  Bayrak açık sürümde `verifyPurchase`/`requestVaultPinResetCode` erişilemezse istemci yerel yetkiye / re-auth’a düşer;
  `deleteAccount` erişilemezse silme hata verir ve tekrar denenebilir (veri yarım silinmez).
- Kurallar: 2. adımdaki geri alma. İndeksler: eski indeksler 14. adıma kadar silinmediği için ek işlem gerekmez.

## 14. Yayın sonrası temizlik (eski sürümler bittiğinde)

1. [ ] Play Console → İstatistikler’de Faz 6 öncesi `versionCode`’ların payı ihmal edilebilir olunca
   `update_min_build`’i ilk Faz 6+ sürümünün `versionCode`’una çekin (zorunlu güncelleme).
2. [ ] Ardından eski `userId` / `updated_at` indekslerini kaldırın:
   ```bash
   firebase deploy --only firestore:indexes --force --project packbuddy-1   # dosyada olmayan indeksleri siler
   ```
3. [ ] Doğrula: Console → Firestore → Indexes’te yalnızca 3. adımdaki 9 indeks kalır.

## 15. Web admin paneli (`packbuddy-admin-panel.web.app`)

Ayrıntılar: [admin-panel/README.md](../../admin-panel/README.md).

1. [ ] Web uygulaması + Hosting sitesi: `firebase apps:create web "PackBuddy Admin"`, `firebase hosting:sites:create packbuddy-admin-panel`;
   `admin-panel/.env` (`.env.example`) doldurulur; Auth yetkili alan adlarına `packbuddy-admin-panel.web.app` eklenir.
2. [ ] Storage CORS (kasa önizlemesi): `gcloud storage buckets update gs://packbuddy-1.firebasestorage.app --cors-file=admin-panel/storage-cors.json`
3. [ ] PostHog hunisi: `firebase functions:secrets:set POSTHOG_PERSONAL_API_KEY`, `functions/.env.packbuddy-1` → `POSTHOG_PROJECT_ID=…`
4. [ ] Deploy: `firebase deploy --only firestore,functions,hosting:packbuddy-admin --project packbuddy-1`
   (denetim kaydı kuralı, `admin_stats`/`admin_jobs`, audit/feedback indeksleri, 9 admin fonksiyonu, panel).
5. [ ] Doğrula: admin claim’siz Google hesabı anında çıkarılır; admin hesabıyla Bakım → “Analitik özeti üret” çalışır,
   Genel Bakış grafikleri dolar; bir kasa belgesi destek no + gerekçe ile açılır ve Denetim’de `view_vault_document` görünür;
   Remote Config sayfasında bir değer değiştirilip fark ekranından yayınlanır.

## Bilinen sınırlar / sonraki işler

- Mobil uygulamada admin arayüzü yok; yönetim yalnızca web panelinden (`admin-panel/`) yapılır. İkinci bir admin için
  yalnızca `admin:claim -- grant` yeterlidir.
- Callable’larda App Check zorlaması kapalı. Play Integrity metrikleri temiz görününce `onCall({ enforceAppCheck: true }, …)`
  ile açılabilir (debug derlemeleri için debug token kaydı gerekir).
- Kota tetikleyicisi limit aşan nesneyi siler; `documents/{id}` meta verisindeki `storagePath` olduğu gibi kalır
  (dosya cihazda yerel olarak durur, istemci kota kontrolü zaten yüklemeyi atlar).
- App Links doğrulaması ayrı rehberde: [app-links.md](app-links.md).
