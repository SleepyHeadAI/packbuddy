/** [subject, intro, expiry note, "not you?" note] for the app's 20 languages. */
const TEXT: Record<string, [string, string, string, string]> = {
  en: ['Your PackBuddy vault PIN reset code', 'Use this code to reset your PackBuddy vault PIN:', 'The code expires in 10 minutes and works only once.', "If you didn't request it, ignore this e-mail. Your PIN has not been changed."],
  tr: ['PackBuddy kasa PIN sıfırlama kodunuz', "PackBuddy kasa PIN'inizi sıfırlamak için bu kodu kullanın:", 'Kod 10 dakika içinde geçersiz olur ve yalnızca bir kez kullanılabilir.', "Bu isteği siz yapmadıysanız bu e-postayı yok sayın. PIN'iniz değiştirilmedi."],
  de: ['Ihr Code zum Zurücksetzen der PackBuddy-Tresor-PIN', 'Mit diesem Code setzen Sie Ihre PackBuddy-Tresor-PIN zurück:', 'Der Code läuft in 10 Minuten ab und kann nur einmal verwendet werden.', 'Wenn Sie das nicht angefordert haben, ignorieren Sie diese E-Mail. Ihre PIN wurde nicht geändert.'],
  es: ['Tu código para restablecer el PIN de la bóveda de PackBuddy', 'Usa este código para restablecer el PIN de tu bóveda de PackBuddy:', 'El código caduca en 10 minutos y solo se puede usar una vez.', 'Si no lo solicitaste, ignora este correo. Tu PIN no ha cambiado.'],
  fr: ['Votre code de réinitialisation du PIN du coffre PackBuddy', 'Utilisez ce code pour réinitialiser le PIN de votre coffre PackBuddy :', "Le code expire dans 10 minutes et ne peut être utilisé qu'une fois.", "Si vous n'êtes pas à l'origine de cette demande, ignorez cet e-mail. Votre PIN n'a pas été modifié."],
  it: ['Il tuo codice per reimpostare il PIN della cassaforte PackBuddy', 'Usa questo codice per reimpostare il PIN della tua cassaforte PackBuddy:', 'Il codice scade tra 10 minuti e può essere usato una sola volta.', "Se non l'hai richiesto, ignora questa e-mail. Il tuo PIN non è stato modificato."],
  pt: ['Seu código para redefinir o PIN do cofre do PackBuddy', 'Use este código para redefinir o PIN do seu cofre do PackBuddy:', 'O código expira em 10 minutos e só pode ser usado uma vez.', 'Se você não fez este pedido, ignore este e-mail. Seu PIN não foi alterado.'],
  nl: ['Je code om de pincode van je PackBuddy-kluis te resetten', 'Gebruik deze code om de pincode van je PackBuddy-kluis te resetten:', 'De code verloopt over 10 minuten en werkt maar één keer.', 'Heb je dit niet aangevraagd? Negeer dan deze e-mail. Je pincode is niet gewijzigd.'],
  pl: ['Twój kod do resetowania PIN-u sejfu PackBuddy', 'Użyj tego kodu, aby zresetować PIN sejfu PackBuddy:', 'Kod wygasa po 10 minutach i działa tylko raz.', 'Jeśli to nie Ty, zignoruj tę wiadomość. Twój PIN nie został zmieniony.'],
  sv: ['Din kod för att återställa PIN-koden till PackBuddy-valvet', 'Använd den här koden för att återställa PIN-koden till ditt PackBuddy-valv:', 'Koden går ut om 10 minuter och kan bara användas en gång.', 'Om du inte har begärt detta kan du ignorera mejlet. Din PIN-kod har inte ändrats.'],
  ru: ['Код для сброса PIN-кода хранилища PackBuddy', 'Используйте этот код, чтобы сбросить PIN-код хранилища PackBuddy:', 'Код действует 10 минут и может быть использован только один раз.', 'Если вы не запрашивали сброс, проигнорируйте это письмо. Ваш PIN-код не изменён.'],
  el: ['Ο κωδικός επαναφοράς του PIN της θυρίδας PackBuddy', 'Χρησιμοποιήστε αυτόν τον κωδικό για να επαναφέρετε το PIN της θυρίδας σας στο PackBuddy:', 'Ο κωδικός λήγει σε 10 λεπτά και ισχύει μόνο μία φορά.', 'Αν δεν το ζητήσατε εσείς, αγνοήστε αυτό το email. Το PIN σας δεν άλλαξε.'],
  ar: ['رمز إعادة تعيين رقم PIN لخزنة PackBuddy', 'استخدم هذا الرمز لإعادة تعيين رقم PIN لخزنتك في PackBuddy:', 'تنتهي صلاحية الرمز خلال 10 دقائق ويمكن استخدامه مرة واحدة فقط.', 'إذا لم تطلب ذلك، فتجاهل هذه الرسالة. لم يتم تغيير رقم PIN الخاص بك.'],
  hi: ['आपका PackBuddy वॉल्ट PIN रीसेट कोड', 'अपना PackBuddy वॉल्ट PIN रीसेट करने के लिए यह कोड इस्तेमाल करें:', 'यह कोड 10 मिनट में समाप्त हो जाएगा और सिर्फ़ एक बार काम करेगा।', 'अगर आपने यह अनुरोध नहीं किया है, तो इस ईमेल को अनदेखा करें। आपका PIN नहीं बदला गया है।'],
  id: ['Kode reset PIN brankas PackBuddy Anda', 'Gunakan kode ini untuk mereset PIN brankas PackBuddy Anda:', 'Kode berlaku 10 menit dan hanya dapat digunakan sekali.', 'Jika Anda tidak memintanya, abaikan email ini. PIN Anda tidak berubah.'],
  ja: ['PackBuddy 保管庫 PIN のリセットコード', 'PackBuddy の保管庫 PIN をリセットするには、次のコードを入力してください：', 'このコードの有効期限は 10 分で、1 回だけ使用できます。', '心当たりがない場合は、このメールを無視してください。PIN は変更されていません。'],
  ko: ['PackBuddy 보관함 PIN 재설정 코드', 'PackBuddy 보관함 PIN을 재설정하려면 이 코드를 입력하세요:', '이 코드는 10분 후 만료되며 한 번만 사용할 수 있습니다.', '요청하지 않았다면 이 이메일을 무시하세요. PIN은 변경되지 않았습니다.'],
  th: ['รหัสรีเซ็ต PIN ตู้นิรภัย PackBuddy ของคุณ', 'ใช้รหัสนี้เพื่อรีเซ็ต PIN ตู้นิรภัย PackBuddy ของคุณ:', 'รหัสจะหมดอายุใน 10 นาทีและใช้ได้เพียงครั้งเดียว', 'หากคุณไม่ได้ขอรหัสนี้ โปรดเพิกเฉยต่ออีเมลนี้ PIN ของคุณยังไม่ถูกเปลี่ยน'],
  vi: ['Mã đặt lại PIN kho lưu trữ PackBuddy của bạn', 'Dùng mã này để đặt lại PIN kho lưu trữ PackBuddy của bạn:', 'Mã hết hạn sau 10 phút và chỉ dùng được một lần.', 'Nếu bạn không yêu cầu, hãy bỏ qua email này. PIN của bạn chưa bị thay đổi.'],
  zh: ['您的 PackBuddy 保险库 PIN 重置验证码', '请使用此验证码重置您的 PackBuddy 保险库 PIN：', '验证码 10 分钟后失效，且只能使用一次。', '如果不是您本人操作，请忽略此邮件。您的 PIN 未被更改。'],
};

export const OTP_EMAIL_LANGUAGES = Object.keys(TEXT);

/** Localized code e-mail; unknown languages fall back to English. The code is digits only (HTML-safe). */
export function otpEmail(language: string, code: string): { subject: string; text: string; html: string } {
  const lang = language.trim().toLowerCase().split(/[-_]/)[0];
  const [subject, intro, expiry, notYou] = TEXT[lang] ?? TEXT.en;
  const dir = lang === 'ar' ? 'rtl' : 'ltr';
  return {
    subject,
    text: `${intro}\n\n${code}\n\n${expiry}\n${notYou}`,
    html: `<div dir="${dir}" style="font-family:sans-serif;font-size:15px;line-height:1.5">` +
      `<p>${intro}</p><p style="font-size:28px;font-weight:700;letter-spacing:6px">${code}</p>` +
      `<p>${expiry}</p><p style="color:#666">${notYou}</p></div>`,
  };
}
