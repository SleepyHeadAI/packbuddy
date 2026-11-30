# Blaze geçişi — Faz 3 (Cloud Functions) dağıtım kontrol listesi

Proje: `packbuddy-1` · Firestore: `eur3` · Functions: `europe-west1` (kota tetikleyicileri: Storage kovasının bölgesi)

Adımları **bu sırayla** uygulayın. Her adımın sonunda “Doğrula” maddesi tamamlanmadan bir sonrakine geçmeyin.

> Uygulama, `PB_SERVER_FUNCTIONS` bayrağı olmadan derlendiği sürece hiçbir sunucu fonksiyonunu çağırmaz;
> Spark akışları (yerel satın alma yetkisi, re-auth ile PIN sıfırlama, istemci taraflı hesap silme) aynen çalışır.
> Bayrağı açık sürüm, ancak 8. adımda yayına alınır.

---

## 0. Ön koşullar

- [ ] Node.js 22+ ve `firebase-tools` ≥ 15 (`firebase --version`)
- [ ] JDK 21+ (yalnızca yerel emülatör testleri için; örn. Android Studio JBR: `C:\Program Files\Android\Android Studio\jbr`)
- [ ] Google Cloud CLI (`gcloud`) — admin claim betiği ve IAM adımları için
- [ ] Play Console’da yönetici erişimi
- [ ] Yerel doğrulama:
  ```bash
  cd functions
  npm ci
  npm run lint && npm run build
  npm test            # Auth + Firestore + Storage emülatörü, kurallar dahil
  ```

## 1. Spark’tayken: admin custom claim → sonra kurallar (kendini kilitlememek için)

Yeni `firestore.rules` / `storage.rules` admin’i **yalnızca** `admin: true` claim’i ile tanır; sabit e-posta kaldırıldı.
Claim atanmadan kurallar deploy edilirse admin paneli ve kasa destek erişimi kapanır. Bu adım Blaze gerektirmez.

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
5. [ ] Doğrula: admin paneli açılıyor, bir kullanıcının kasa belgesi görüntülenebiliyor, denetim kaydı yazılıyor;
   normal hesapla kasa yüklemesi çalışıyor (`vaultUsage` henüz yok → kota kuralı devreye girmez).

**Geri alma:** Console → Firestore/Storage → Rules → önceki sürüm “Publish”. Claim’i kaldırmak:
`npm run admin:claim -- revoke <e-posta> --project packbuddy-1` (refresh token’ları da iptal eder).

## 2. Blaze planına geçiş

- [ ] Console → Usage and billing → Modify plan → Blaze
- [ ] Bütçe uyarısı (örn. 10 USD, %50/%90/%100 e-posta)

## 3. Trigger Email eklentisi (e-posta OTP sağlayıcısı)

```bash
firebase ext:install firebase/firestore-send-email --project packbuddy-1
```
- Konum: `europe-west1` · Koleksiyon: `mail` · SMTP bağlantı URI’si (secret olarak) · Varsayılan FROM: `PackBuddy <no-reply@sleepyheadai.co>`
- [ ] Doğrula: Console’dan `mail` koleksiyonuna `{to: ["siz@..."], message: {subject: "test", text: "test"}}` ekleyin → e-posta gelir, dokümana `delivery.state: SUCCESS` yazılır.

> Not: Admin panelinin kuyruğa yazdığı uyarı e-postaları da bundan sonra gerçekten gönderilir. Kurulumdan önce
> kuyruğa yazılmış eski dokümanlar gönderilmez. Sağlayıcı değiştirmek için `functions/src/core/deps.ts` içindeki
> `EmailSender` uygulamasını değiştirmeniz yeterli.

## 4. Functions deploy — tek komut

```bash
firebase deploy --only functions --project packbuddy-1
```
- İlk deploy `VAULT_BUCKET_REGION` parametresini sorar: Console → Storage’da varsayılan kovanın konumunu girin
  (örn. `us-central1`). Değer `functions/.env.packbuddy-1` dosyasına kaydedilir; bu dosyayı commit edin.
- Gerekli API’leri (Cloud Functions, Cloud Build, Artifact Registry, Eventarc, Pub/Sub, Cloud Run) CLI etkinleştirir.
- `play-rtdn` Pub/Sub konusu bu deploy ile oluşur.
- [ ] Doğrula: `firebase functions:list --project packbuddy-1` → 11 fonksiyon:
  `verifyPurchase, playRtdn, vaultQuotaOnFinalize, vaultQuotaOnDelete, broadcastPush, userNotificationPush,
  deleteAccount, createTripInvite, joinTripByInvite, requestVaultPinResetCode, verifyVaultPinResetCode`

## 5. Google Play: anahtarsız API erişimi + RTDN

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

## 6. Firestore TTL (önerilir, maliyet/temizlik)

```bash
for c in rate_limits vault_pin_otps trip_invites; do
  gcloud firestore fields ttls update expiresAt --collection-group=$c --enable-ttl --project packbuddy-1
done
```
Yeni composite indeks gerekmez (tüm yeni sorgular otomatik tek-alan indeksleriyle çalışır).

## 7. Sunucu duman testleri (lisans test hesabıyla, eski uygulama sürümüyle)

- [ ] Admin panelinden **announcement** tipi duyuru → uygulama kapalı cihaza push gelir.
- [ ] **discount** duyurusu → yalnızca bildirim ayarlarında pazarlama iznini açmış cihaza gelir; diğerine gelmez.
- [ ] Duyuru dokümanında `push: {recipients, successCount, marketing}` özeti yazılır.
- [ ] Admin “kullanıcı uyarısı” → o kullanıcının cihazına push.

## 8. Bayrağı açık uygulama sürümü

```bash
flutter build appbundle --release --dart-define=PB_SERVER_FUNCTIONS=true
```
Önce kapalı/dahili test kanalına yükleyin ve doğrulayın:
- [ ] Satın alma (lisans test hesabı) → `users/{uid}.playSubscription.active == true`, `play_purchases/{hash}` oluşur.
- [ ] İkinci cihazda aynı hesapla giriş → Pro sunucudan gelir; başka hesapla aynı Play hesabı → Pro **açılmaz**.
- [ ] Test aboneliğini iptal et / süresinin dolmasını bekle → RTDN sonrası Pro kapanır.
- [ ] Paylaşım sayfasında davet kodu (`PB-XXXX-XXXX`) görünür; ikinci hesap “Seyahate katıl” ile katılır.
- [ ] Kasa PIN sıfırlama → e-postaya 6 haneli kod gelir; yanlış kod reddedilir, doğru kod yeni PIN adımını açar.
- [ ] Test hesabını sil → Auth kullanıcısı, Firestore verileri, `users/{uid}/` Storage dosyaları ve başka seyahatlerdeki
      ortak üyelik referansları kalkar; `deleted_accounts_archive` içine anonim kayıt düşer.
- [ ] Ücretsiz test hesabıyla 6. kasa belgesi → yükleme reddedilir/silinir, `users/{uid}.vaultUsage.count == 5`.

Sonra üretim kanalına kademeli (örn. %10 → %100) yayın.

## 9. Geri alma

- Uygulama: bayraksız (önceki) sürüme dönün; tüm akışlar Spark yoluna döner.
- Tek fonksiyon: `firebase functions:delete <ad> --region <bölge> --project packbuddy-1`.
  Bayrak açık sürümde `verifyPurchase`/`requestVaultPinResetCode` erişilemezse istemci yerel yetkiye / re-auth’a düşer;
  `deleteAccount` erişilemezse silme hata verir ve tekrar denenebilir (veri yarım silinmez).
- Kurallar: 1. adımdaki geri alma.

## Bilinen sınırlar / sonraki işler

- Uygulama içi admin menüsü hâlâ `kAdminEmail` ile gösteriliyor (yalnızca arayüz). Yetki kurallarda claim’dedir;
  ikinci bir admin için claim + istemci kontrolü birlikte güncellenmelidir.
- Callable’larda App Check zorlaması kapalı. Play Integrity metrikleri temiz görününce `onCall({ enforceAppCheck: true }, …)`
  ile açılabilir (debug derlemeleri için debug token kaydı gerekir).
- Kota tetikleyicisi limit aşan nesneyi siler; `documents/{id}` meta verisindeki `storagePath` olduğu gibi kalır
  (dosya cihazda yerel olarak durur, istemci kota kontrolü zaten yüklemeyi atlar).
- App Links doğrulaması ayrı rehberde: [app-links.md](app-links.md).
