/**
 * Localized admin e-mails (administrator notice, 5th-month inactivity warning, 6th-month purge
 * notice) for the app's 20 languages. Moved from the mobile admin (ARB `email*` keys) when the
 * admin tools left the app; EN/TR are the original app texts. Unknown languages fall back to English.
 *
 * Order: greeting{name}, defaultName, contactFooter, signoff, teamSignature,
 * noticeSubject{title}, noticeHeading, noticeFooter,
 * inactivitySubject{days,count}, inactivityHeading, inactivityIntro, inactivityPolicy,
 * inactivityRemaining{days}, inactivityAction, inactivityNoticeCount{count}, inactivityCta,
 * inactivityFooter, purgedSubject, purgedBody
 */
type Strings = readonly [
  string, string, string, string, string,
  string, string, string,
  string, string, string, string, string, string, string, string, string,
  string, string,
];

const TEXT: Record<string, Strings> = {
  en: [
    "Hello {name},", "Traveler", "If you have any questions or feedback, please contact us through the PackBuddy app.", "Safe travels,", "The PackBuddy Team",
    "⚠️ PackBuddy Notice: {title}", "PackBuddy Administrator Notice", "This notice was sent by the PackBuddy administration team.",
    "⚠️ Your PackBuddy account will be deleted in {days} days (Notice #{count})", "PackBuddy Account Inactivity Notice",
    "We noticed that you haven't signed in to your PackBuddy account for about 5 months.",
    "Under our data retention and privacy policy, accounts with no sign-in for 6 months (180 days) are permanently deleted, together with their trips, expenses, packing lists and vault documents.",
    "About {days} days remain before your account and all your data are permanently deleted.",
    "To keep your account and all your travel data, simply sign in to the PackBuddy mobile app. Your account stays active the moment you sign in.",
    "(Automatic weekly reminder sent during the 5th month: #{count})", "All you need to do to keep your account: sign in to the app!",
    "This email was sent by the PackBuddy automatic account protection service.",
    "Your PackBuddy account was deleted after 6 months of inactivity",
    "Because your PackBuddy account was not signed in to for 6 months (180 days), your account and all its data have been permanently deleted in line with our security and data protection policy.",
  ],
  tr: [
    "Merhaba {name},", "Gezgin", "Sorularınız veya geri bildiriminiz için lütfen PackBuddy uygulaması üzerinden bizimle iletişime geçiniz.", "İyi yolculuklar,", "PackBuddy Ekibi",
    "⚠️ PackBuddy Bildirimi: {title}", "PackBuddy Yönetici Uyarısı", "Bu bildirim PackBuddy yönetim paneli tarafından iletilmiştir.",
    "⚠️ PackBuddy Hesabınız {days} Gün İçinde Silinecek (Uyarı #{count})", "PackBuddy Hesap İnaktiflik Uyarısı",
    "PackBuddy hesabınıza yaklaşık 5 aydır giriş yapmadığınızı fark ettik.",
    "Veri saklama ve gizlilik politikamız gereğince 6 ay (180 gün) boyunca giriş yapılmayan hesaplar ve bu hesaplara ait seyahatler, harcamalar, bavul kontrol listeleri ve kasa belgeleri kalıcı olarak silinmektedir.",
    "Hesabınızın ve tüm verilerinizin kalıcı olarak silinmesine yaklaşık {days} gün kaldı.",
    "Hesabınızı ve tüm seyahat verilerinizi korumak için lütfen PackBuddy mobil uygulamasına giriş yapınız. Giriş yaptığınız anda hesabınız otomatik olarak aktif kalmaya devam edecektir.",
    "(5. ay boyunca her hafta gönderilen otomatik uyarı e-postası: #{count})", "Hesabınızı korumak için tek yapmanız gereken: Uygulamaya giriş yapmak!",
    "Bu e-posta PackBuddy otomatik hesap koruma servisi tarafından gönderilmiştir.",
    "PackBuddy Hesabınız 6 Aylık İnaktiflik Nedeniyle Silindi",
    "PackBuddy hesabınıza 6 ay (180 gün) boyunca giriş yapılmadığı için güvenlik ve veri koruma ilkelerimiz uyarınca hesabınız ve tüm verileriniz kalıcı olarak silinmiştir.",
  ],
  de: [
    "Hallo {name},", "Reisende/r", "Bei Fragen oder Feedback kontaktieren Sie uns bitte über die PackBuddy-App.", "Gute Reise,", "Ihr PackBuddy-Team",
    "⚠️ PackBuddy-Hinweis: {title}", "Hinweis der PackBuddy-Administration", "Dieser Hinweis wurde vom PackBuddy-Administrationsteam gesendet.",
    "⚠️ Ihr PackBuddy-Konto wird in {days} Tagen gelöscht (Hinweis Nr. {count})", "PackBuddy-Hinweis zur Kontoinaktivität",
    "Uns ist aufgefallen, dass Sie sich seit etwa 5 Monaten nicht bei Ihrem PackBuddy-Konto angemeldet haben.",
    "Gemäß unserer Richtlinie zur Datenaufbewahrung und zum Datenschutz werden Konten ohne Anmeldung seit 6 Monaten (180 Tagen) samt Reisen, Ausgaben, Packlisten und Tresordokumenten endgültig gelöscht.",
    "Noch etwa {days} Tage, bis Ihr Konto und alle Ihre Daten endgültig gelöscht werden.",
    "Um Ihr Konto und alle Reisedaten zu behalten, melden Sie sich einfach in der PackBuddy-App an. Ihr Konto bleibt ab der Anmeldung aktiv.",
    "(Automatische wöchentliche Erinnerung im 5. Monat: Nr. {count})", "Um Ihr Konto zu behalten, müssen Sie sich nur in der App anmelden!",
    "Diese E-Mail wurde vom automatischen Kontoschutzdienst von PackBuddy gesendet.",
    "Ihr PackBuddy-Konto wurde nach 6 Monaten Inaktivität gelöscht",
    "Da sich 6 Monate (180 Tage) niemand bei Ihrem PackBuddy-Konto angemeldet hat, wurden Ihr Konto und alle zugehörigen Daten gemäß unserer Sicherheits- und Datenschutzrichtlinie endgültig gelöscht.",
  ],
  es: [
    "Hola, {name}:", "Viajero", "Si tienes preguntas o comentarios, contáctanos a través de la app PackBuddy.", "¡Buen viaje!", "El equipo de PackBuddy",
    "⚠️ Aviso de PackBuddy: {title}", "Aviso de la administración de PackBuddy", "Este aviso lo ha enviado el equipo de administración de PackBuddy.",
    "⚠️ Tu cuenta de PackBuddy se eliminará en {days} días (Aviso n.º {count})", "Aviso de inactividad de la cuenta de PackBuddy",
    "Hemos notado que no inicias sesión en tu cuenta de PackBuddy desde hace unos 5 meses.",
    "Según nuestra política de conservación de datos y privacidad, las cuentas sin inicio de sesión durante 6 meses (180 días) se eliminan de forma permanente, junto con sus viajes, gastos, listas de equipaje y documentos de la bóveda.",
    "Quedan unos {days} días para que tu cuenta y todos tus datos se eliminen de forma permanente.",
    "Para conservar tu cuenta y todos tus datos de viaje, solo tienes que iniciar sesión en la app PackBuddy. Tu cuenta seguirá activa en cuanto inicies sesión.",
    "(Recordatorio semanal automático enviado durante el 5.º mes: n.º {count})", "Para conservar tu cuenta solo tienes que iniciar sesión en la app.",
    "Este correo lo ha enviado el servicio automático de protección de cuentas de PackBuddy.",
    "Tu cuenta de PackBuddy se eliminó tras 6 meses de inactividad",
    "Como no se inició sesión en tu cuenta de PackBuddy durante 6 meses (180 días), tu cuenta y todos sus datos se han eliminado de forma permanente según nuestra política de seguridad y protección de datos.",
  ],
  fr: [
    "Bonjour {name},", "Voyageur", "Pour toute question ou suggestion, contactez-nous depuis l'application PackBuddy.", "Bon voyage,", "L'équipe PackBuddy",
    "⚠️ Avis PackBuddy : {title}", "Avis de l'administration PackBuddy", "Cet avis a été envoyé par l'équipe d'administration de PackBuddy.",
    "⚠️ Votre compte PackBuddy sera supprimé dans {days} jours (avis n° {count})", "Avis d'inactivité du compte PackBuddy",
    "Nous avons remarqué que vous ne vous êtes pas connecté à votre compte PackBuddy depuis environ 5 mois.",
    "Conformément à notre politique de conservation des données et de confidentialité, les comptes sans connexion depuis 6 mois (180 jours) sont définitivement supprimés, avec leurs voyages, dépenses, listes de bagages et documents du coffre.",
    "Il reste environ {days} jours avant la suppression définitive de votre compte et de toutes vos données.",
    "Pour conserver votre compte et toutes vos données de voyage, connectez-vous simplement à l'application PackBuddy. Votre compte reste actif dès votre connexion.",
    "(Rappel hebdomadaire automatique envoyé pendant le 5e mois : n° {count})", "Pour conserver votre compte, il suffit de vous connecter à l'application !",
    "Cet e-mail a été envoyé par le service automatique de protection des comptes PackBuddy.",
    "Votre compte PackBuddy a été supprimé après 6 mois d'inactivité",
    "Faute de connexion à votre compte PackBuddy pendant 6 mois (180 jours), votre compte et toutes ses données ont été définitivement supprimés conformément à notre politique de sécurité et de protection des données.",
  ],
  it: [
    "Ciao {name},", "Viaggiatore", "Per domande o suggerimenti, contattaci tramite l'app PackBuddy.", "Buon viaggio,", "Il team di PackBuddy",
    "⚠️ Avviso PackBuddy: {title}", "Avviso dell'amministrazione PackBuddy", "Questo avviso è stato inviato dal team di amministrazione di PackBuddy.",
    "⚠️ Il tuo account PackBuddy sarà eliminato tra {days} giorni (avviso n. {count})", "Avviso di inattività dell'account PackBuddy",
    "Abbiamo notato che non accedi al tuo account PackBuddy da circa 5 mesi.",
    "In base alla nostra politica di conservazione dei dati e privacy, gli account senza accessi da 6 mesi (180 giorni) vengono eliminati definitivamente insieme a viaggi, spese, liste bagaglio e documenti della cassaforte.",
    "Mancano circa {days} giorni all'eliminazione definitiva del tuo account e di tutti i tuoi dati.",
    "Per mantenere il tuo account e tutti i dati di viaggio, accedi semplicemente all'app PackBuddy. L'account resta attivo dal momento dell'accesso.",
    "(Promemoria settimanale automatico inviato durante il 5° mese: n. {count})", "Per mantenere il tuo account basta accedere all'app!",
    "Questa e-mail è stata inviata dal servizio automatico di protezione degli account PackBuddy.",
    "Il tuo account PackBuddy è stato eliminato dopo 6 mesi di inattività",
    "Poiché non è stato effettuato alcun accesso al tuo account PackBuddy per 6 mesi (180 giorni), l'account e tutti i suoi dati sono stati eliminati definitivamente secondo la nostra politica di sicurezza e protezione dei dati.",
  ],
  pt: [
    "Olá, {name},", "Viajante", "Se tiver dúvidas ou sugestões, fale conosco pelo app PackBuddy.", "Boa viagem,", "Equipe PackBuddy",
    "⚠️ Aviso do PackBuddy: {title}", "Aviso da administração do PackBuddy", "Este aviso foi enviado pela equipe de administração do PackBuddy.",
    "⚠️ Sua conta PackBuddy será excluída em {days} dias (Aviso nº {count})", "Aviso de inatividade da conta PackBuddy",
    "Percebemos que você não entra na sua conta PackBuddy há cerca de 5 meses.",
    "De acordo com nossa política de retenção de dados e privacidade, contas sem acesso por 6 meses (180 dias) são excluídas permanentemente, junto com viagens, despesas, listas de bagagem e documentos do cofre.",
    "Faltam cerca de {days} dias para que sua conta e todos os seus dados sejam excluídos permanentemente.",
    "Para manter sua conta e todos os seus dados de viagem, basta entrar no app PackBuddy. Sua conta continua ativa assim que você entrar.",
    "(Lembrete semanal automático enviado durante o 5º mês: nº {count})", "Para manter sua conta, basta entrar no app!",
    "Este e-mail foi enviado pelo serviço automático de proteção de contas do PackBuddy.",
    "Sua conta PackBuddy foi excluída após 6 meses de inatividade",
    "Como não houve acesso à sua conta PackBuddy por 6 meses (180 dias), sua conta e todos os seus dados foram excluídos permanentemente conforme nossa política de segurança e proteção de dados.",
  ],
  nl: [
    "Hallo {name},", "Reiziger", "Heb je vragen of feedback? Neem contact met ons op via de PackBuddy-app.", "Goede reis,", "Het PackBuddy-team",
    "⚠️ PackBuddy-melding: {title}", "Melding van de PackBuddy-beheerder", "Deze melding is verstuurd door het beheerteam van PackBuddy.",
    "⚠️ Je PackBuddy-account wordt over {days} dagen verwijderd (melding #{count})", "Melding over inactiviteit van je PackBuddy-account",
    "We zagen dat je al ongeveer 5 maanden niet bent ingelogd op je PackBuddy-account.",
    "Volgens ons beleid voor gegevensbewaring en privacy worden accounts zonder login gedurende 6 maanden (180 dagen) definitief verwijderd, samen met reizen, uitgaven, paklijsten en kluisdocumenten.",
    "Nog ongeveer {days} dagen voordat je account en al je gegevens definitief worden verwijderd.",
    "Log gewoon in op de PackBuddy-app om je account en al je reisgegevens te behouden. Je account blijft actief zodra je inlogt.",
    "(Automatische wekelijkse herinnering in de 5e maand: #{count})", "Om je account te behouden hoef je alleen in te loggen in de app!",
    "Deze e-mail is verstuurd door de automatische accountbeveiliging van PackBuddy.",
    "Je PackBuddy-account is verwijderd na 6 maanden inactiviteit",
    "Omdat er 6 maanden (180 dagen) niet is ingelogd op je PackBuddy-account, zijn je account en alle gegevens definitief verwijderd volgens ons beveiligings- en gegevensbeschermingsbeleid.",
  ],
  pl: [
    "Cześć {name},", "Podróżnik", "W razie pytań lub uwag skontaktuj się z nami przez aplikację PackBuddy.", "Udanych podróży,", "Zespół PackBuddy",
    "⚠️ Powiadomienie PackBuddy: {title}", "Powiadomienie administratora PackBuddy", "To powiadomienie zostało wysłane przez zespół administracyjny PackBuddy.",
    "⚠️ Twoje konto PackBuddy zostanie usunięte za {days} dni (powiadomienie nr {count})", "Powiadomienie o nieaktywności konta PackBuddy",
    "Zauważyliśmy, że od około 5 miesięcy nie logujesz się na konto PackBuddy.",
    "Zgodnie z naszą polityką przechowywania danych i prywatności konta bez logowania przez 6 miesięcy (180 dni) są trwale usuwane wraz z podróżami, wydatkami, listami pakowania i dokumentami w sejfie.",
    "Pozostało około {days} dni do trwałego usunięcia konta i wszystkich Twoich danych.",
    "Aby zachować konto i wszystkie dane podróży, po prostu zaloguj się w aplikacji PackBuddy. Konto pozostaje aktywne od chwili zalogowania.",
    "(Automatyczne cotygodniowe przypomnienie w 5. miesiącu: nr {count})", "Aby zachować konto, wystarczy zalogować się w aplikacji!",
    "Ta wiadomość została wysłana przez automatyczną usługę ochrony kont PackBuddy.",
    "Twoje konto PackBuddy zostało usunięte po 6 miesiącach nieaktywności",
    "Ponieważ przez 6 miesięcy (180 dni) nikt nie zalogował się na Twoje konto PackBuddy, konto i wszystkie jego dane zostały trwale usunięte zgodnie z naszą polityką bezpieczeństwa i ochrony danych.",
  ],
  sv: [
    "Hej {name},", "Resenär", "Har du frågor eller synpunkter? Kontakta oss via PackBuddy-appen.", "Trevlig resa,", "PackBuddy-teamet",
    "⚠️ Meddelande från PackBuddy: {title}", "Meddelande från PackBuddys administration", "Det här meddelandet skickades av PackBuddys administrationsteam.",
    "⚠️ Ditt PackBuddy-konto raderas om {days} dagar (meddelande nr {count})", "Meddelande om inaktivitet för ditt PackBuddy-konto",
    "Vi har märkt att du inte har loggat in på ditt PackBuddy-konto på ungefär 5 månader.",
    "Enligt vår policy för datalagring och integritet raderas konton utan inloggning på 6 månader (180 dagar) permanent, tillsammans med resor, utgifter, packlistor och valvdokument.",
    "Ungefär {days} dagar återstår innan ditt konto och alla dina data raderas permanent.",
    "Logga bara in i PackBuddy-appen för att behålla ditt konto och alla resedata. Kontot förblir aktivt så fort du loggar in.",
    "(Automatisk veckopåminnelse under den 5:e månaden: nr {count})", "Allt du behöver göra för att behålla kontot är att logga in i appen!",
    "Det här mejlet skickades av PackBuddys automatiska kontoskyddstjänst.",
    "Ditt PackBuddy-konto raderades efter 6 månaders inaktivitet",
    "Eftersom ingen har loggat in på ditt PackBuddy-konto på 6 månader (180 dagar) har kontot och alla dess data raderats permanent enligt vår säkerhets- och dataskyddspolicy.",
  ],
  ru: [
    "Здравствуйте, {name}!", "Путешественник", "Если у вас есть вопросы или отзывы, свяжитесь с нами через приложение PackBuddy.", "Счастливого пути!", "Команда PackBuddy",
    "⚠️ Уведомление PackBuddy: {title}", "Уведомление администрации PackBuddy", "Это уведомление отправлено командой администрации PackBuddy.",
    "⚠️ Ваш аккаунт PackBuddy будет удалён через {days} дн. (уведомление №{count})", "Уведомление о неактивности аккаунта PackBuddy",
    "Мы заметили, что вы не входили в свой аккаунт PackBuddy около 5 месяцев.",
    "Согласно нашей политике хранения данных и конфиденциальности, аккаунты без входа в течение 6 месяцев (180 дней) удаляются безвозвратно вместе с поездками, расходами, списками вещей и документами хранилища.",
    "До безвозвратного удаления вашего аккаунта и всех данных осталось около {days} дн.",
    "Чтобы сохранить аккаунт и все данные о поездках, просто войдите в приложение PackBuddy. Аккаунт останется активным с момента входа.",
    "(Автоматическое еженедельное напоминание в течение 5-го месяца: №{count})", "Чтобы сохранить аккаунт, достаточно войти в приложение!",
    "Это письмо отправлено автоматической службой защиты аккаунтов PackBuddy.",
    "Ваш аккаунт PackBuddy удалён после 6 месяцев неактивности",
    "Поскольку в ваш аккаунт PackBuddy не входили 6 месяцев (180 дней), аккаунт и все его данные были безвозвратно удалены в соответствии с нашей политикой безопасности и защиты данных.",
  ],
  el: [
    "Γεια σας {name},", "Ταξιδιώτη", "Για ερωτήσεις ή σχόλια, επικοινωνήστε μαζί μας από την εφαρμογή PackBuddy.", "Καλό ταξίδι,", "Η ομάδα του PackBuddy",
    "⚠️ Ειδοποίηση PackBuddy: {title}", "Ειδοποίηση διαχείρισης PackBuddy", "Αυτή η ειδοποίηση στάλθηκε από την ομάδα διαχείρισης του PackBuddy.",
    "⚠️ Ο λογαριασμός σας στο PackBuddy θα διαγραφεί σε {days} ημέρες (Ειδοποίηση #{count})", "Ειδοποίηση αδράνειας λογαριασμού PackBuddy",
    "Παρατηρήσαμε ότι δεν έχετε συνδεθεί στον λογαριασμό σας στο PackBuddy εδώ και περίπου 5 μήνες.",
    "Σύμφωνα με την πολιτική διατήρησης δεδομένων και απορρήτου, οι λογαριασμοί χωρίς σύνδεση για 6 μήνες (180 ημέρες) διαγράφονται οριστικά μαζί με ταξίδια, έξοδα, λίστες αποσκευών και έγγραφα της θυρίδας.",
    "Απομένουν περίπου {days} ημέρες πριν από την οριστική διαγραφή του λογαριασμού και όλων των δεδομένων σας.",
    "Για να διατηρήσετε τον λογαριασμό και όλα τα ταξιδιωτικά σας δεδομένα, απλώς συνδεθείτε στην εφαρμογή PackBuddy. Ο λογαριασμός παραμένει ενεργός μόλις συνδεθείτε.",
    "(Αυτόματη εβδομαδιαία υπενθύμιση κατά τον 5ο μήνα: #{count})", "Για να κρατήσετε τον λογαριασμό σας, αρκεί να συνδεθείτε στην εφαρμογή!",
    "Αυτό το email στάλθηκε από την αυτόματη υπηρεσία προστασίας λογαριασμών του PackBuddy.",
    "Ο λογαριασμός σας στο PackBuddy διαγράφηκε μετά από 6 μήνες αδράνειας",
    "Επειδή δεν υπήρξε σύνδεση στον λογαριασμό σας στο PackBuddy για 6 μήνες (180 ημέρες), ο λογαριασμός και όλα τα δεδομένα του διαγράφηκαν οριστικά σύμφωνα με την πολιτική ασφάλειας και προστασίας δεδομένων μας.",
  ],
  ar: [
    "مرحبًا {name}،", "مسافر", "إذا كانت لديك أسئلة أو ملاحظات، تواصل معنا من خلال تطبيق PackBuddy.", "رحلات آمنة،", "فريق PackBuddy",
    "⚠️ إشعار PackBuddy: {title}", "إشعار من إدارة PackBuddy", "أُرسل هذا الإشعار من فريق إدارة PackBuddy.",
    "⚠️ سيُحذف حسابك في PackBuddy خلال {days} يومًا (الإشعار رقم {count})", "إشعار عدم نشاط حساب PackBuddy",
    "لاحظنا أنك لم تسجّل الدخول إلى حسابك في PackBuddy منذ نحو 5 أشهر.",
    "وفقًا لسياسة الاحتفاظ بالبيانات والخصوصية لدينا، تُحذف الحسابات التي لم يُسجَّل الدخول إليها لمدة 6 أشهر (180 يومًا) نهائيًا مع رحلاتها ونفقاتها وقوائم الأمتعة ومستندات الخزنة.",
    "يتبقى نحو {days} يومًا قبل حذف حسابك وجميع بياناتك نهائيًا.",
    "للاحتفاظ بحسابك وجميع بيانات سفرك، سجّل الدخول إلى تطبيق PackBuddy فقط. يظل حسابك نشطًا بمجرد تسجيل الدخول.",
    "(تذكير أسبوعي تلقائي يُرسل خلال الشهر الخامس: رقم {count})", "كل ما عليك فعله للاحتفاظ بحسابك: تسجيل الدخول إلى التطبيق!",
    "أُرسلت هذه الرسالة من خدمة حماية الحسابات التلقائية في PackBuddy.",
    "حُذف حسابك في PackBuddy بعد 6 أشهر من عدم النشاط",
    "نظرًا لعدم تسجيل الدخول إلى حسابك في PackBuddy لمدة 6 أشهر (180 يومًا)، حُذف حسابك وجميع بياناته نهائيًا وفقًا لسياسة الأمان وحماية البيانات لدينا.",
  ],
  hi: [
    "नमस्ते {name},", "यात्री", "कोई सवाल या सुझाव हो, तो PackBuddy ऐप के ज़रिए हमसे संपर्क करें।", "शुभ यात्रा,", "PackBuddy टीम",
    "⚠️ PackBuddy सूचना: {title}", "PackBuddy व्यवस्थापक सूचना", "यह सूचना PackBuddy व्यवस्थापन टीम ने भेजी है।",
    "⚠️ आपका PackBuddy खाता {days} दिनों में हटा दिया जाएगा (सूचना #{count})", "PackBuddy खाता निष्क्रियता सूचना",
    "हमने देखा कि आपने लगभग 5 महीनों से अपने PackBuddy खाते में साइन इन नहीं किया है।",
    "हमारी डेटा प्रतिधारण और गोपनीयता नीति के अनुसार, 6 महीने (180 दिन) तक साइन इन न किए गए खाते उनकी यात्राओं, खर्चों, पैकिंग सूचियों और वॉल्ट दस्तावेज़ों सहित स्थायी रूप से हटा दिए जाते हैं।",
    "आपके खाते और पूरे डेटा के स्थायी रूप से हटने में लगभग {days} दिन बचे हैं।",
    "अपना खाता और सारा यात्रा डेटा बनाए रखने के लिए बस PackBuddy ऐप में साइन इन करें। साइन इन करते ही आपका खाता सक्रिय रहेगा।",
    "(5वें महीने के दौरान भेजा गया स्वचालित साप्ताहिक रिमाइंडर: #{count})", "अपना खाता बनाए रखने के लिए बस ऐप में साइन इन करें!",
    "यह ईमेल PackBuddy की स्वचालित खाता सुरक्षा सेवा ने भेजा है।",
    "6 महीने की निष्क्रियता के बाद आपका PackBuddy खाता हटा दिया गया",
    "आपके PackBuddy खाते में 6 महीने (180 दिन) तक साइन इन नहीं हुआ, इसलिए हमारी सुरक्षा और डेटा संरक्षण नीति के अनुसार आपका खाता और उसका सारा डेटा स्थायी रूप से हटा दिया गया है।",
  ],
  id: [
    "Halo {name},", "Pelancong", "Jika ada pertanyaan atau masukan, hubungi kami melalui aplikasi PackBuddy.", "Selamat bepergian,", "Tim PackBuddy",
    "⚠️ Pemberitahuan PackBuddy: {title}", "Pemberitahuan Administrator PackBuddy", "Pemberitahuan ini dikirim oleh tim administrasi PackBuddy.",
    "⚠️ Akun PackBuddy Anda akan dihapus dalam {days} hari (Pemberitahuan #{count})", "Pemberitahuan Ketidakaktifan Akun PackBuddy",
    "Kami melihat Anda belum masuk ke akun PackBuddy selama sekitar 5 bulan.",
    "Sesuai kebijakan penyimpanan data dan privasi kami, akun yang tidak masuk selama 6 bulan (180 hari) dihapus permanen beserta perjalanan, pengeluaran, daftar barang bawaan, dan dokumen brankasnya.",
    "Tersisa sekitar {days} hari sebelum akun dan semua data Anda dihapus permanen.",
    "Untuk mempertahankan akun dan semua data perjalanan, cukup masuk ke aplikasi PackBuddy. Akun Anda tetap aktif begitu Anda masuk.",
    "(Pengingat mingguan otomatis selama bulan ke-5: #{count})", "Yang perlu Anda lakukan untuk mempertahankan akun: masuk ke aplikasi!",
    "Email ini dikirim oleh layanan perlindungan akun otomatis PackBuddy.",
    "Akun PackBuddy Anda dihapus setelah 6 bulan tidak aktif",
    "Karena akun PackBuddy Anda tidak dimasuki selama 6 bulan (180 hari), akun dan seluruh datanya telah dihapus permanen sesuai kebijakan keamanan dan perlindungan data kami.",
  ],
  ja: [
    "{name} 様", "旅行者", "ご質問やご意見は PackBuddy アプリからお問い合わせください。", "よい旅を。", "PackBuddy チーム",
    "⚠️ PackBuddy からのお知らせ: {title}", "PackBuddy 管理者からのお知らせ", "このお知らせは PackBuddy 管理チームから送信されました。",
    "⚠️ PackBuddy アカウントは {days} 日後に削除されます（通知 #{count}）", "PackBuddy アカウントの非アクティブ通知",
    "PackBuddy アカウントへのサインインが約 5 か月ないことを確認しました。",
    "データ保持およびプライバシーポリシーに基づき、6 か月（180 日）サインインのないアカウントは、旅行、支出、持ち物リスト、保管庫の書類とともに完全に削除されます。",
    "アカウントとすべてのデータが完全に削除されるまで、あと約 {days} 日です。",
    "アカウントと旅行データを維持するには、PackBuddy アプリにサインインするだけです。サインインした時点でアカウントは有効のままになります。",
    "（5 か月目に毎週自動送信されるリマインダー: #{count}）", "アカウントを維持するには、アプリにサインインするだけです！",
    "このメールは PackBuddy の自動アカウント保護サービスから送信されました。",
    "6 か月間の非アクティブにより PackBuddy アカウントが削除されました",
    "PackBuddy アカウントに 6 か月（180 日）サインインがなかったため、セキュリティおよびデータ保護ポリシーに従い、アカウントとそのすべてのデータを完全に削除しました。",
  ],
  ko: [
    "{name}님, 안녕하세요.", "여행자", "질문이나 의견이 있으면 PackBuddy 앱을 통해 문의해 주세요.", "즐거운 여행 되세요.", "PackBuddy 팀",
    "⚠️ PackBuddy 알림: {title}", "PackBuddy 관리자 알림", "이 알림은 PackBuddy 관리팀이 보냈습니다.",
    "⚠️ PackBuddy 계정이 {days}일 후 삭제됩니다 (알림 #{count})", "PackBuddy 계정 비활성 알림",
    "약 5개월 동안 PackBuddy 계정에 로그인하지 않으신 것을 확인했습니다.",
    "데이터 보존 및 개인정보 보호 정책에 따라 6개월(180일) 동안 로그인하지 않은 계정은 여행, 지출, 짐 목록, 보관함 문서와 함께 영구 삭제됩니다.",
    "계정과 모든 데이터가 영구 삭제되기까지 약 {days}일 남았습니다.",
    "계정과 모든 여행 데이터를 유지하려면 PackBuddy 앱에 로그인하기만 하면 됩니다. 로그인하는 즉시 계정이 활성 상태로 유지됩니다.",
    "(5개월째 매주 자동 발송되는 알림: #{count})", "계정을 유지하려면 앱에 로그인하기만 하면 됩니다!",
    "이 이메일은 PackBuddy 자동 계정 보호 서비스에서 발송되었습니다.",
    "6개월간 활동이 없어 PackBuddy 계정이 삭제되었습니다",
    "PackBuddy 계정에 6개월(180일) 동안 로그인하지 않아 보안 및 데이터 보호 정책에 따라 계정과 모든 데이터가 영구 삭제되었습니다.",
  ],
  th: [
    "สวัสดี {name}", "นักเดินทาง", "หากมีคำถามหรือข้อเสนอแนะ โปรดติดต่อเราผ่านแอป PackBuddy", "ขอให้เดินทางปลอดภัย", "ทีมงาน PackBuddy",
    "⚠️ ประกาศจาก PackBuddy: {title}", "ประกาศจากผู้ดูแลระบบ PackBuddy", "ประกาศนี้ส่งโดยทีมผู้ดูแลระบบ PackBuddy",
    "⚠️ บัญชี PackBuddy ของคุณจะถูกลบใน {days} วัน (ประกาศครั้งที่ {count})", "ประกาศบัญชี PackBuddy ไม่มีการใช้งาน",
    "เราพบว่าคุณไม่ได้ลงชื่อเข้าใช้บัญชี PackBuddy มาประมาณ 5 เดือน",
    "ตามนโยบายการเก็บรักษาข้อมูลและความเป็นส่วนตัว บัญชีที่ไม่มีการลงชื่อเข้าใช้นาน 6 เดือน (180 วัน) จะถูกลบถาวร พร้อมทริป ค่าใช้จ่าย รายการจัดกระเป๋า และเอกสารในตู้นิรภัย",
    "เหลือเวลาประมาณ {days} วันก่อนที่บัญชีและข้อมูลทั้งหมดของคุณจะถูกลบถาวร",
    "หากต้องการเก็บบัญชีและข้อมูลการเดินทางทั้งหมด เพียงลงชื่อเข้าใช้แอป PackBuddy บัญชีจะยังคงใช้งานได้ทันทีที่คุณลงชื่อเข้าใช้",
    "(การแจ้งเตือนรายสัปดาห์อัตโนมัติในเดือนที่ 5: ครั้งที่ {count})", "สิ่งเดียวที่ต้องทำเพื่อเก็บบัญชีไว้: ลงชื่อเข้าใช้แอป!",
    "อีเมลนี้ส่งโดยบริการปกป้องบัญชีอัตโนมัติของ PackBuddy",
    "บัญชี PackBuddy ของคุณถูกลบหลังไม่มีการใช้งาน 6 เดือน",
    "เนื่องจากไม่มีการลงชื่อเข้าใช้บัญชี PackBuddy ของคุณเป็นเวลา 6 เดือน (180 วัน) บัญชีและข้อมูลทั้งหมดจึงถูกลบถาวรตามนโยบายความปลอดภัยและการคุ้มครองข้อมูลของเรา",
  ],
  vi: [
    "Xin chào {name},", "Người du lịch", "Nếu có câu hỏi hoặc góp ý, hãy liên hệ với chúng tôi qua ứng dụng PackBuddy.", "Chúc bạn thượng lộ bình an,", "Đội ngũ PackBuddy",
    "⚠️ Thông báo PackBuddy: {title}", "Thông báo từ quản trị viên PackBuddy", "Thông báo này được gửi bởi đội ngũ quản trị PackBuddy.",
    "⚠️ Tài khoản PackBuddy của bạn sẽ bị xóa sau {days} ngày (Thông báo #{count})", "Thông báo tài khoản PackBuddy không hoạt động",
    "Chúng tôi nhận thấy bạn chưa đăng nhập tài khoản PackBuddy khoảng 5 tháng.",
    "Theo chính sách lưu giữ dữ liệu và quyền riêng tư, tài khoản không đăng nhập trong 6 tháng (180 ngày) sẽ bị xóa vĩnh viễn cùng các chuyến đi, chi tiêu, danh sách hành lý và tài liệu trong kho lưu trữ.",
    "Còn khoảng {days} ngày trước khi tài khoản và toàn bộ dữ liệu của bạn bị xóa vĩnh viễn.",
    "Để giữ tài khoản và mọi dữ liệu chuyến đi, bạn chỉ cần đăng nhập ứng dụng PackBuddy. Tài khoản vẫn hoạt động ngay khi bạn đăng nhập.",
    "(Lời nhắc tự động hằng tuần trong tháng thứ 5: #{count})", "Để giữ tài khoản, bạn chỉ cần đăng nhập ứng dụng!",
    "Email này được gửi bởi dịch vụ bảo vệ tài khoản tự động của PackBuddy.",
    "Tài khoản PackBuddy của bạn đã bị xóa sau 6 tháng không hoạt động",
    "Vì tài khoản PackBuddy của bạn không được đăng nhập trong 6 tháng (180 ngày), tài khoản và toàn bộ dữ liệu đã bị xóa vĩnh viễn theo chính sách bảo mật và bảo vệ dữ liệu của chúng tôi.",
  ],
  zh: [
    "{name}，您好：", "旅行者", "如有任何问题或建议，请通过 PackBuddy 应用联系我们。", "旅途平安，", "PackBuddy 团队",
    "⚠️ PackBuddy 通知：{title}", "PackBuddy 管理员通知", "此通知由 PackBuddy 管理团队发送。",
    "⚠️ 您的 PackBuddy 账户将在 {days} 天后被删除（第 {count} 次通知）", "PackBuddy 账户不活跃通知",
    "我们注意到您已约 5 个月未登录 PackBuddy 账户。",
    "根据我们的数据保留和隐私政策，6 个月（180 天）未登录的账户将连同其行程、支出、行李清单和保险库文件一并永久删除。",
    "距离您的账户和所有数据被永久删除还有约 {days} 天。",
    "如需保留账户和所有旅行数据，只需登录 PackBuddy 应用。登录后账户将立即保持有效。",
    "（第 5 个月每周自动发送的提醒：第 {count} 次）", "保留账户只需一步：登录应用！",
    "此邮件由 PackBuddy 自动账户保护服务发送。",
    "您的 PackBuddy 账户因 6 个月未活跃已被删除",
    "由于您的 PackBuddy 账户已 6 个月（180 天）未登录，根据我们的安全和数据保护政策，您的账户及其所有数据已被永久删除。",
  ],
};

export const ADMIN_EMAIL_LANGUAGES = Object.keys(TEXT);

export interface Email {
  subject: string;
  text: string;
  html: string;
}

function strings(language: unknown): { s: Strings; dir: string } {
  const lang = typeof language === 'string' ? language.trim().toLowerCase().split(/[-_]/)[0] : '';
  return { s: TEXT[lang] ?? TEXT.en, dir: lang === 'ar' ? 'rtl' : 'ltr' };
}

const fill = (template: string, values: Record<string, string | number>) =>
  template.replace(/\{(\w+)\}/g, (m, k: string) => (k in values ? String(values[k]) : m));

export const escapeHtml = (input: string) => input
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');

const card = (dir: string, inner: string) =>
  `<div dir="${dir}" style="font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;` +
  `max-width:600px;margin:0 auto;padding:24px;border:1px solid #e2e8f0;border-radius:16px;background-color:#ffffff;">${inner}</div>`;

const callout = (title: string, body: string) =>
  `<div style="background-color:#fff7ed;border-left:4px solid #ea580c;padding:14px;margin:18px 0;border-radius:8px;">` +
  `<p style="margin:0;color:#9a3412;font-weight:bold;font-size:15px;">${title}</p>${body}</div>`;

/** Administrator notice / warning to one user (title and message are admin-typed: escaped). */
export function adminNoticeEmail(language: unknown, p: { name: string; title: string; message: string }): Email {
  const { s, dir } = strings(language);
  const name = p.name.trim() || s[1];
  return {
    subject: fill(s[5], { title: p.title.trim() || s[6] }),
    text: `${fill(s[0], { name })}\n\n${p.title}\n\n${p.message}\n\n${s[2]}\n\n${s[3]}\n${s[4]}`,
    html: card(dir,
      `<h2 style="color:#ea580c;margin-top:0;">${s[6]}</h2>` +
      `<p>${fill(s[0], { name: `<strong>${escapeHtml(name)}</strong>` })}</p>` +
      callout(escapeHtml(p.title),
        `<p style="margin:8px 0 0 0;color:#334155;font-size:14px;line-height:1.5;white-space:pre-line;">${escapeHtml(p.message)}</p>`) +
      `<p style="color:#64748b;font-size:13px;">${s[2]}</p><hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0;" />` +
      `<p style="font-size:12px;color:#94a3b8;margin-bottom:0;">${s[7]}</p>`),
  };
}

/** Weekly 5th-month warning: [days] left until the 180-day purge, [count] = n-th warning. */
export function inactivityWarningEmail(language: unknown, p: { name: string; days: number; count: number }): Email {
  const { s, dir } = strings(language);
  const name = p.name.trim() || s[1];
  const remaining = fill(s[12], { days: p.days });
  return {
    subject: fill(s[8], { days: p.days, count: p.count }),
    text: `${fill(s[0], { name })}\n\n${s[10]}\n\n${s[11]}\n\n${remaining}\n\n${s[13]}\n\n${s[3]}\n${s[4]}`,
    html: card(dir,
      `<h2 style="color:#ea580c;margin-top:0;">${s[9]}</h2>` +
      `<p>${fill(s[0], { name: `<strong>${escapeHtml(name)}</strong>` })}</p><p>${s[10]}</p>` +
      callout(`⏳ ${remaining}`, `<p style="margin:6px 0 0 0;color:#c2410c;font-size:13px;">${fill(s[14], { count: p.count })}</p>`) +
      `<p style="color:#334155;line-height:1.5;">${s[11]}</p><p style="color:#0f172a;font-weight:600;">${s[15]}</p>` +
      `<p style="color:#64748b;font-size:13px;">${s[13]}</p><hr style="border:none;border-top:1px solid #e2e8f0;margin:24px 0;" />` +
      `<p style="font-size:12px;color:#94a3b8;margin-bottom:0;">${s[16]}</p>`),
  };
}

/** Sent after the 180-day inactivity purge. */
export function purgedEmail(language: unknown, p: { name: string }): Email {
  const { s, dir } = strings(language);
  const name = p.name.trim() || s[1];
  return {
    subject: s[17],
    text: `${fill(s[0], { name })}\n\n${s[18]}\n\n${s[4]}`,
    html: card(dir, `<p>${fill(s[0], { name: `<strong>${escapeHtml(name)}</strong>` })}</p><p>${s[18]}</p><p>${s[4]}</p>`),
  };
}
