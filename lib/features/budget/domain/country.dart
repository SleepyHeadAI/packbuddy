import 'country_names.dart';
import 'city_names.dart';

/// Domain entity representing a Country for travel destination routes
class Country {
  final String code;
  final String name;
  final String localName;
  final String flag;
  final String defaultCurrency;
  final List<String> popularDestinations;

  const Country({
    required this.code,
    required this.name,
    required this.localName,
    required this.flag,
    required this.defaultCurrency,
    this.popularDestinations = const [],
  });

  /// Returns the country name localized according to languageCode (e.g. 'en', 'tr', 'es', 'de', 'fr', etc.)
  String getLocalizedName(String languageCode) {
    final lang = languageCode.toLowerCase().split('_').first.split('-').first;
    if (lang == 'tr') return localName;
    if (lang == 'en') return name;
    final translated = CountryNames.getCountryName(code, lang);
    if (translated != null && translated.isNotEmpty) return translated;
    return name;
  }

  /// Checks whether this country matches a search string across any known language or code
  bool matchesSearch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return false;
    if (code.toLowerCase() == q ||
        name.toLowerCase() == q ||
        localName.toLowerCase() == q) {
      return true;
    }
    const supportedLanguages = [
      'en',
      'tr',
      'de',
      'fr',
      'es',
      'it',
      'ru',
      'ar',
      'el',
      'hi',
      'id',
      'ja',
      'ko',
      'nl',
      'pl',
      'pt',
      'sv',
      'th',
      'vi',
      'zh',
    ];
    for (final lang in supportedLanguages) {
      if (CountryNames.getCountryName(code, lang)?.toLowerCase() == q) {
        return true;
      }
    }
    return false;
  }

  /// Master directory of world travel destinations (UN members + observers + Kosovo & KKTC)
  static const List<Country> allCountries = [
    Country(
      code: 'TR',
      name: 'Turkey',
      localName: 'Türkiye',
      flag: '🇹🇷',
      defaultCurrency: 'TRY',
      popularDestinations: [
        'İstanbul',
        'Antalya',
        'Kapadokya',
        'İzmir',
        'Bodrum',
        'Muğla',
        'Trabzon',
      ],
    ),
    Country(
      code: 'NC',
      name: 'Northern Cyprus',
      localName: 'Kuzey Kıbrıs Türk Cumhuriyeti',
      flag: '🇹🇷',
      defaultCurrency: 'TRY',
      popularDestinations: [
        'Lefkoşa',
        'Girne',
        'Gazimağusa',
        'İskele',
        'Güzelyurt',
      ],
    ),
    Country(
      code: 'XK',
      name: 'Kosovo',
      localName: 'Kosova',
      flag: '🇽🇰',
      defaultCurrency: 'EUR',
      popularDestinations: ['Priştine', 'Prizren', 'İpek', 'Yakova'],
    ),
    Country(
      code: 'DE',
      name: 'Germany',
      localName: 'Almanya',
      flag: '🇩🇪',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Berlin',
        'Münih',
        'Frankfurt',
        'Hamburg',
        'Köln',
        'Stuttgart',
      ],
    ),
    Country(
      code: 'US',
      name: 'United States',
      localName: 'Amerika Birleşik Devletleri',
      flag: '🇺🇸',
      defaultCurrency: 'USD',
      popularDestinations: [
        'New York',
        'Los Angeles',
        'Miami',
        'San Francisco',
        'Las Vegas',
        'Chicago',
      ],
    ),
    Country(
      code: 'AD',
      name: 'Andorra',
      localName: 'Andorra',
      flag: '🇦🇩',
      defaultCurrency: 'EUR',
      popularDestinations: ['Andorra la Vella', 'Escaldes-Engordany', 'Encamp'],
    ),
    Country(
      code: 'AO',
      name: 'Angola',
      localName: 'Angola',
      flag: '🇦🇴',
      defaultCurrency: 'USD',
      popularDestinations: ['Luanda', 'Benguela', 'Lubango'],
    ),
    Country(
      code: 'AG',
      name: 'Antigua and Barbuda',
      localName: 'Antigua ve Barbuda',
      flag: '🇦🇬',
      defaultCurrency: 'USD',
      popularDestinations: ["St. John's", 'All Saints', 'Liberta'],
    ),
    Country(
      code: 'AR',
      name: 'Argentina',
      localName: 'Arjantin',
      flag: '🇦🇷',
      defaultCurrency: 'ARS',
      popularDestinations: ['Buenos Aires', 'Bariloche', 'Mendoza', 'Iguazu'],
    ),
    Country(
      code: 'AL',
      name: 'Albania',
      localName: 'Arnavutluk',
      flag: '🇦🇱',
      defaultCurrency: 'EUR',
      popularDestinations: ['Tiran', 'Saranda', 'Dıraç', 'Avlonya', 'İşkodra'],
    ),
    Country(
      code: 'AU',
      name: 'Australia',
      localName: 'Avustralya',
      flag: '🇦🇺',
      defaultCurrency: 'AUD',
      popularDestinations: [
        'Sidney',
        'Melbourne',
        'Brisbane',
        'Gold Coast',
        'Perth',
      ],
    ),
    Country(
      code: 'AT',
      name: 'Austria',
      localName: 'Avusturya',
      flag: '🇦🇹',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Viyana',
        'Salzburg',
        'Innsbruck',
        'Hallstatt',
        'Graz',
      ],
    ),
    Country(
      code: 'AZ',
      name: 'Azerbaijan',
      localName: 'Azerbaycan',
      flag: '🇦🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Bakü', 'Şeki', 'Kuba', 'Gence', 'Şuşa'],
    ),
    Country(
      code: 'BS',
      name: 'Bahamas',
      localName: 'Bahamalar',
      flag: '🇧🇸',
      defaultCurrency: 'USD',
      popularDestinations: ['Nassau', 'Freeport', 'Exuma'],
    ),
    Country(
      code: 'BH',
      name: 'Bahrain',
      localName: 'Bahreyn',
      flag: '🇧🇭',
      defaultCurrency: 'BHD',
      popularDestinations: ['Manama', 'Muharrak', 'Riffa'],
    ),
    Country(
      code: 'BD',
      name: 'Bangladesh',
      localName: 'Bangladeş',
      flag: '🇧🇩',
      defaultCurrency: 'USD',
      popularDestinations: ['Dakka', 'Chittagong', "Cox's Bazar"],
    ),
    Country(
      code: 'BB',
      name: 'Barbados',
      localName: 'Barbados',
      flag: '🇧🇧',
      defaultCurrency: 'USD',
      popularDestinations: ['Bridgetown', 'Oistins', 'Holetown'],
    ),
    Country(
      code: 'BY',
      name: 'Belarus',
      localName: 'Belarus',
      flag: '🇧🇾',
      defaultCurrency: 'USD',
      popularDestinations: ['Minsk', 'Brest', 'Grodno'],
    ),
    Country(
      code: 'BE',
      name: 'Belgium',
      localName: 'Belçika',
      flag: '🇧🇪',
      defaultCurrency: 'EUR',
      popularDestinations: ['Brüksel', 'Brugge', 'Gent', 'Antwerp', 'Leuven'],
    ),
    Country(
      code: 'BZ',
      name: 'Belize',
      localName: 'Belize',
      flag: '🇧🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Belize City', 'San Pedro', 'Caye Caulker'],
    ),
    Country(
      code: 'BJ',
      name: 'Benin',
      localName: 'Benin',
      flag: '🇧🇯',
      defaultCurrency: 'USD',
      popularDestinations: ['Cotonou', 'Porto-Novo', 'Ouidah'],
    ),
    Country(
      code: 'AE',
      name: 'United Arab Emirates',
      localName: 'Birleşik Arap Emirlikleri',
      flag: '🇦🇪',
      defaultCurrency: 'AED',
      popularDestinations: [
        'Dubai',
        'Abu Dabi',
        'Şarika',
        'Acman',
        'Ras Al Khaimah',
      ],
    ),
    Country(
      code: 'GB',
      name: 'United Kingdom',
      localName: 'Birleşik Krallık',
      flag: '🇬🇧',
      defaultCurrency: 'GBP',
      popularDestinations: [
        'Londra',
        'Edinburgh',
        'Manchester',
        'Oxford',
        'Liverpool',
        'Cambridge',
      ],
    ),
    Country(
      code: 'BO',
      name: 'Bolivia',
      localName: 'Bolivya',
      flag: '🇧🇴',
      defaultCurrency: 'USD',
      popularDestinations: ['La Paz', 'Uyuni', 'Sucre', 'Santa Cruz'],
    ),
    Country(
      code: 'BA',
      name: 'Bosnia and Herzegovina',
      localName: 'Bosna-Hersek',
      flag: '🇧🇦',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Saraybosna',
        'Mostar',
        'Travnik',
        'Banja Luka',
        'Blagaj',
      ],
    ),
    Country(
      code: 'BW',
      name: 'Botswana',
      localName: 'Botsvana',
      flag: '🇧🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Gaborone', 'Maun', 'Chobe'],
    ),
    Country(
      code: 'BR',
      name: 'Brazil',
      localName: 'Brezilya',
      flag: '🇧🇷',
      defaultCurrency: 'BRL',
      popularDestinations: [
        'Rio de Janeiro',
        'Sao Paulo',
        'Salvador',
        'Brasilia',
        'Fortaleza',
      ],
    ),
    Country(
      code: 'BN',
      name: 'Brunei',
      localName: 'Brunei',
      flag: '🇧🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Bandar Seri Begawan', 'Kuala Belait', 'Tutong'],
    ),
    Country(
      code: 'BG',
      name: 'Bulgaria',
      localName: 'Bulgaristan',
      flag: '🇧🇬',
      defaultCurrency: 'BGN',
      popularDestinations: ['Sofya', 'Plovdiv', 'Varna', 'Burgas', 'Bansko'],
    ),
    Country(
      code: 'BF',
      name: 'Burkina Faso',
      localName: 'Burkina Faso',
      flag: '🇧🇫',
      defaultCurrency: 'USD',
      popularDestinations: ['Ouagadougou', 'Bobo-Dioulasso', 'Koudougou'],
    ),
    Country(
      code: 'BI',
      name: 'Burundi',
      localName: 'Burundi',
      flag: '🇧🇮',
      defaultCurrency: 'USD',
      popularDestinations: ['Bujumbura', 'Gitega', 'Ngozi'],
    ),
    Country(
      code: 'BT',
      name: 'Bhutan',
      localName: 'Butan',
      flag: '🇧🇹',
      defaultCurrency: 'USD',
      popularDestinations: ['Thimphu', 'Paro', 'Punakha'],
    ),
    Country(
      code: 'CV',
      name: 'Cape Verde',
      localName: 'Yeşil Burun Adaları (Cabo Verde)',
      flag: '🇨🇻',
      defaultCurrency: 'EUR',
      popularDestinations: ['Praia', 'Santa Maria', 'Mindelo'],
    ),
    Country(
      code: 'DZ',
      name: 'Algeria',
      localName: 'Cezayir',
      flag: '🇩🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Cezayir', 'Oran', 'Konstantin', 'Annaba'],
    ),
    Country(
      code: 'DJ',
      name: 'Djibouti',
      localName: 'Cibuti',
      flag: '🇩🇯',
      defaultCurrency: 'USD',
      popularDestinations: ['Cibuti', 'Ali Sabieh', 'Tadjoura'],
    ),
    Country(
      code: 'TD',
      name: 'Chad',
      localName: 'Çad',
      flag: '🇹🇩',
      defaultCurrency: 'USD',
      popularDestinations: ["N'Djamena", 'Moundou', 'Sarh'],
    ),
    Country(
      code: 'CZ',
      name: 'Czech Republic',
      localName: 'Çek Cumhuriyeti',
      flag: '🇨🇿',
      defaultCurrency: 'CZK',
      popularDestinations: [
        'Prag',
        'Brno',
        'Cesky Krumlov',
        'Karlovy Vary',
        'Pilsen',
      ],
    ),
    Country(
      code: 'CN',
      name: 'China',
      localName: 'Çin',
      flag: '🇨🇳',
      defaultCurrency: 'CNY',
      popularDestinations: [
        'Pekin',
        'Şanghay',
        'Guangzhou',
        'Shenzhen',
        'Xi’an',
        'Chengdu',
      ],
    ),
    Country(
      code: 'DK',
      name: 'Denmark',
      localName: 'Danimarka',
      flag: '🇩🇰',
      defaultCurrency: 'DKK',
      popularDestinations: ['Kopenhag', 'Aarhus', 'Odense', 'Aalborg'],
    ),
    Country(
      code: 'CD',
      name: 'Democratic Republic of the Congo',
      localName: 'Demokratik Kongo Cumhuriyeti',
      flag: '🇨🇩',
      defaultCurrency: 'USD',
      popularDestinations: ['Kinşasa', 'Lubumbashi', 'Goma'],
    ),
    Country(
      code: 'TL',
      name: 'East Timor',
      localName: 'Doğu Timor',
      flag: '🇹🇱',
      defaultCurrency: 'USD',
      popularDestinations: ['Dili', 'Baucau', 'Maliana'],
    ),
    Country(
      code: 'DO',
      name: 'Dominican Republic',
      localName: 'Dominik Cumhuriyeti',
      flag: '🇩🇴',
      defaultCurrency: 'USD',
      popularDestinations: ['Punta Cana', 'Santo Domingo', 'Puerto Plata'],
    ),
    Country(
      code: 'DM',
      name: 'Dominica',
      localName: 'Dominika',
      flag: '🇩🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Roseau', 'Portsmouth', 'Marigot'],
    ),
    Country(
      code: 'EC',
      name: 'Ecuador',
      localName: 'Ekvador',
      flag: '🇪🇨',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Quito',
        'Galapagos Adaları',
        'Guayaquil',
        'Cuenca',
      ],
    ),
    Country(
      code: 'GQ',
      name: 'Equatorial Guinea',
      localName: 'Ekvator Ginesi',
      flag: '🇬🇶',
      defaultCurrency: 'USD',
      popularDestinations: ['Malabo', 'Bata', 'Oyala'],
    ),
    Country(
      code: 'SV',
      name: 'El Salvador',
      localName: 'El Salvador',
      flag: '🇸🇻',
      defaultCurrency: 'USD',
      popularDestinations: ['San Salvador', 'Santa Ana', 'El Tunco'],
    ),
    Country(
      code: 'ID',
      name: 'Indonesia',
      localName: 'Endonezya',
      flag: '🇮🇩',
      defaultCurrency: 'IDR',
      popularDestinations: [
        'Bali',
        'Cakarta',
        'Yogyakarta',
        'Lombok',
        'Komodo Adası',
      ],
    ),
    Country(
      code: 'ER',
      name: 'Eritrea',
      localName: 'Eritre',
      flag: '🇪🇷',
      defaultCurrency: 'USD',
      popularDestinations: ['Asmara', 'Massawa', 'Keren'],
    ),
    Country(
      code: 'AM',
      name: 'Armenia',
      localName: 'Ermenistan',
      flag: '🇦🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Erivan', 'Gümrü', 'Dilijan', 'Sevan'],
    ),
    Country(
      code: 'EE',
      name: 'Estonia',
      localName: 'Estonya',
      flag: '🇪🇪',
      defaultCurrency: 'EUR',
      popularDestinations: ['Tallinn', 'Tartu', 'Pärnu', 'Narva'],
    ),
    Country(
      code: 'SZ',
      name: 'Eswatini',
      localName: 'Esvatini',
      flag: '🇸🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Mbabane', 'Manzini', 'Lobamba'],
    ),
    Country(
      code: 'ET',
      name: 'Ethiopia',
      localName: 'Etiyopya',
      flag: '🇪🇹',
      defaultCurrency: 'USD',
      popularDestinations: ['Addis Ababa', 'Lalibela', 'Gondar', 'Axum'],
    ),
    Country(
      code: 'MA',
      name: 'Morocco',
      localName: 'Fas',
      flag: '🇲🇦',
      defaultCurrency: 'MAD',
      popularDestinations: [
        'Marakeş',
        'Kazablanka',
        'Fes',
        'Şafşavan (Chefchaouen)',
        'Rabat',
        'Tanca',
      ],
    ),
    Country(
      code: 'FJ',
      name: 'Fiji',
      localName: 'Fiji',
      flag: '🇫🇯',
      defaultCurrency: 'USD',
      popularDestinations: ['Suva', 'Nadi', 'Mamanuca Adaları'],
    ),
    Country(
      code: 'CI',
      name: 'Ivory Coast',
      localName: 'Fildişi Sahili',
      flag: '🇨🇮',
      defaultCurrency: 'USD',
      popularDestinations: ['Abidjan', 'Yamoussoukro', 'San Pedro'],
    ),
    Country(
      code: 'PH',
      name: 'Philippines',
      localName: 'Filipinler',
      flag: '🇵🇭',
      defaultCurrency: 'PHP',
      popularDestinations: [
        'Manila',
        'Boracay',
        'Cebu',
        'Palawan (El Nido)',
        'Siargao',
      ],
    ),
    Country(
      code: 'PS',
      name: 'Palestine',
      localName: 'Filistin',
      flag: '🇵🇸',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Kudüs',
        'Ramallah',
        'Beytüllahim',
        'El Halil',
        'Nablus',
        'Gazze',
      ],
    ),
    Country(
      code: 'FI',
      name: 'Finland',
      localName: 'Finlandiya',
      flag: '🇫🇮',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Helsinki',
        'Rovaniemi (Lapland)',
        'Tampere',
        'Turku',
      ],
    ),
    Country(
      code: 'FR',
      name: 'France',
      localName: 'Fransa',
      flag: '🇫🇷',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Paris',
        'Nice',
        'Lyon',
        'Marsilya',
        'Bordeaux',
        'Strazburg',
        'Cannes',
      ],
    ),
    Country(
      code: 'GA',
      name: 'Gabon',
      localName: 'Gabon',
      flag: '🇬🇦',
      defaultCurrency: 'USD',
      popularDestinations: ['Libreville', 'Port-Gentil', 'Franceville'],
    ),
    Country(
      code: 'GM',
      name: 'Gambia',
      localName: 'Gambiya',
      flag: '🇬🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Banjul', 'Serekunda', 'Bakau'],
    ),
    Country(
      code: 'GH',
      name: 'Ghana',
      localName: 'Gana',
      flag: '🇬🇭',
      defaultCurrency: 'USD',
      popularDestinations: ['Accra', 'Kumasi', 'Cape Coast'],
    ),
    Country(
      code: 'GN',
      name: 'Guinea',
      localName: 'Gine',
      flag: '🇬🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Conakry', 'Kindia', 'Labé'],
    ),
    Country(
      code: 'GW',
      name: 'Guinea-Bissau',
      localName: 'Gine-Bissau',
      flag: '🇬🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Bissau', 'Bafatá', 'Bolama'],
    ),
    Country(
      code: 'GD',
      name: 'Grenada',
      localName: 'Grenada',
      flag: '🇬🇩',
      defaultCurrency: 'USD',
      popularDestinations: ["St. George's", 'Gouyave', 'Grenville'],
    ),
    Country(
      code: 'GT',
      name: 'Guatemala',
      localName: 'Guatemala',
      flag: '🇬🇹',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Antigua',
        'Guatemala City',
        'Atitlan Gölü',
        'Tikal',
      ],
    ),
    Country(
      code: 'GY',
      name: 'Guyana',
      localName: 'Guyana',
      flag: '🇬🇾',
      defaultCurrency: 'USD',
      popularDestinations: ['Georgetown', 'Linden', 'New Amsterdam'],
    ),
    Country(
      code: 'ZA',
      name: 'South Africa',
      localName: 'Güney Afrika',
      flag: '🇿🇦',
      defaultCurrency: 'ZAR',
      popularDestinations: [
        'Cape Town',
        'Johannesburg',
        'Durban',
        'Kruger Ulusal Parkı',
      ],
    ),
    Country(
      code: 'KR',
      name: 'South Korea',
      localName: 'Güney Kore',
      flag: '🇰🇷',
      defaultCurrency: 'KRW',
      popularDestinations: [
        'Seul',
        'Busan',
        'Jeju Adası',
        'Incheon',
        'Gyeongju',
      ],
    ),
    Country(
      code: 'SS',
      name: 'South Sudan',
      localName: 'Güney Sudan',
      flag: '🇸🇸',
      defaultCurrency: 'USD',
      popularDestinations: ['Juba', 'Malakal', 'Wau'],
    ),
    Country(
      code: 'GE',
      name: 'Georgia',
      localName: 'Gürcistan',
      flag: '🇬🇪',
      defaultCurrency: 'GEL',
      popularDestinations: [
        'Tiflis',
        'Batum',
        'Kazbegi',
        'Sighnaghi',
        'Kutaisi',
      ],
    ),
    Country(
      code: 'HT',
      name: 'Haiti',
      localName: 'Haiti',
      flag: '🇭🇹',
      defaultCurrency: 'USD',
      popularDestinations: ['Port-au-Prince', 'Cap-Haïtien', 'Jacmel'],
    ),
    Country(
      code: 'HR',
      name: 'Croatia',
      localName: 'Hırvatistan',
      flag: '🇭🇷',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Dubrovnik',
        'Split',
        'Zagreb',
        'Zadar',
        'Plitvice Gölleri',
        'Hvar',
      ],
    ),
    Country(
      code: 'IN',
      name: 'India',
      localName: 'Hindistan',
      flag: '🇮🇳',
      defaultCurrency: 'INR',
      popularDestinations: [
        'Yeni Delhi',
        'Mumbai',
        'Jaipur',
        'Agra (Tac Mahal)',
        'Goa',
        'Varanasi',
      ],
    ),
    Country(
      code: 'NL',
      name: 'Netherlands',
      localName: 'Hollanda',
      flag: '🇳🇱',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Amsterdam',
        'Rotterdam',
        'Lahey',
        'Utrecht',
        'Eindhoven',
      ],
    ),
    Country(
      code: 'HN',
      name: 'Honduras',
      localName: 'Honduras',
      flag: '🇭🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Tegucigalpa', 'Roatan', 'San Pedro Sula', 'Copan'],
    ),
    Country(
      code: 'IQ',
      name: 'Iraq',
      localName: 'Irak',
      flag: '🇮🇶',
      defaultCurrency: 'USD',
      popularDestinations: ['Bağdat', 'Erbil', 'Basra', 'Necef', 'Süleymaniye'],
    ),
    Country(
      code: 'IR',
      name: 'Iran',
      localName: 'İran',
      flag: '🇮🇷',
      defaultCurrency: 'USD',
      popularDestinations: ['Tahran', 'İsfahan', 'Şiraz', 'Yezd', 'Tebriz'],
    ),
    Country(
      code: 'IE',
      name: 'Ireland',
      localName: 'İrlanda',
      flag: '🇮🇪',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Dublin',
        'Galway',
        'Cork',
        'Killarney',
        'Limerick',
      ],
    ),
    Country(
      code: 'ES',
      name: 'Spain',
      localName: 'İspanya',
      flag: '🇪🇸',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Barselona',
        'Madrid',
        'Sevilla',
        'Valensiya',
        'İbiza',
        'Granada',
        'Mallorca',
      ],
    ),
    Country(
      code: 'IL',
      name: 'Israel',
      localName: 'İsrail',
      flag: '🇮🇱',
      defaultCurrency: 'ILS',
      popularDestinations: ['Tel Aviv', 'Kudüs', 'Hayfa', 'Eilat'],
    ),
    Country(
      code: 'SE',
      name: 'Sweden',
      localName: 'İsveç',
      flag: '🇸🇪',
      defaultCurrency: 'SEK',
      popularDestinations: [
        'Stockholm',
        'Göteborg',
        'Malmö',
        'Uppsala',
        'Kiruna',
      ],
    ),
    Country(
      code: 'CH',
      name: 'Switzerland',
      localName: 'İsviçre',
      flag: '🇨🇭',
      defaultCurrency: 'CHF',
      popularDestinations: [
        'Zürih',
        'Cenevre',
        'Luzern',
        'Interlaken',
        'Zermatt',
        'Basel',
      ],
    ),
    Country(
      code: 'IT',
      name: 'Italy',
      localName: 'İtalya',
      flag: '🇮🇹',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Roma',
        'Venedik',
        'Floransa',
        'Milano',
        'Amalfi',
        'Napoli',
        'Bologna',
      ],
    ),
    Country(
      code: 'IS',
      name: 'Iceland',
      localName: 'İzlanda',
      flag: '🇮🇸',
      defaultCurrency: 'ISK',
      popularDestinations: [
        'Reykjavik',
        'Vik',
        'Akureyri',
        'Mavi Lagün (Blue Lagoon)',
      ],
    ),
    Country(
      code: 'JM',
      name: 'Jamaica',
      localName: 'Jamaika',
      flag: '🇯🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Kingston', 'Montego Bay', 'Negril', 'Ocho Rios'],
    ),
    Country(
      code: 'JP',
      name: 'Japan',
      localName: 'Japonya',
      flag: '🇯🇵',
      defaultCurrency: 'JPY',
      popularDestinations: [
        'Tokyo',
        'Kyoto',
        'Osaka',
        'Hiroşima',
        'Sapporo',
        'Fukuoka',
        'Nara',
      ],
    ),
    Country(
      code: 'KH',
      name: 'Cambodia',
      localName: 'Kamboçya',
      flag: '🇰🇭',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Siem Reap (Angkor Wat)',
        'Phnom Penh',
        'Sihanoukville',
      ],
    ),
    Country(
      code: 'CM',
      name: 'Cameroon',
      localName: 'Kamerun',
      flag: '🇨🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Yaoundé', 'Douala', 'Kribi'],
    ),
    Country(
      code: 'CA',
      name: 'Canada',
      localName: 'Kanada',
      flag: '🇨🇦',
      defaultCurrency: 'CAD',
      popularDestinations: [
        'Toronto',
        'Vancouver',
        'Montreal',
        'Banff',
        'Calgary',
        'Quebec City',
      ],
    ),
    Country(
      code: 'ME',
      name: 'Montenegro',
      localName: 'Karadağ',
      flag: '🇲🇪',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Kotor',
        'Budva',
        'Podgorica',
        'Tivat',
        'Herceg Novi',
      ],
    ),
    Country(
      code: 'QA',
      name: 'Qatar',
      localName: 'Katar',
      flag: '🇶🇦',
      defaultCurrency: 'QAR',
      popularDestinations: ['Doha', 'Al Wakrah', 'Al Khor', 'Lusail'],
    ),
    Country(
      code: 'KZ',
      name: 'Kazakhstan',
      localName: 'Kazakistan',
      flag: '🇰🇿',
      defaultCurrency: 'KZT',
      popularDestinations: ['Almatı', 'Astana', 'Çimkent', 'Aktau'],
    ),
    Country(
      code: 'KE',
      name: 'Kenya',
      localName: 'Kenya',
      flag: '🇰🇪',
      defaultCurrency: 'USD',
      popularDestinations: ['Nairobi', 'Mombasa', 'Masai Mara', 'Diani Beach'],
    ),
    Country(
      code: 'CY',
      name: 'Cyprus',
      localName: 'Kıbrıs Rum Yönetimi',
      flag: '🇨🇾',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Lefkoşa',
        'Limasol',
        'Larnaka',
        'Baf',
        'Ayia Napa',
      ],
    ),
    Country(
      code: 'KG',
      name: 'Kyrgyzstan',
      localName: 'Kırgızistan',
      flag: '🇰🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Bişkek', 'Oş', 'Isık Göl (Issyk-Kul)', 'Karakol'],
    ),
    Country(
      code: 'KI',
      name: 'Kiribati',
      localName: 'Kiribati',
      flag: '🇰🇮',
      defaultCurrency: 'AUD',
      popularDestinations: ['Tarawa', 'Kiritimati', 'Tabiteuea'],
    ),
    Country(
      code: 'CO',
      name: 'Colombia',
      localName: 'Kolombiya',
      flag: '🇨🇴',
      defaultCurrency: 'COP',
      popularDestinations: [
        'Bogota',
        'Medellin',
        'Cartagena',
        'Cali',
        'Santa Marta',
      ],
    ),
    Country(
      code: 'KM',
      name: 'Comoros',
      localName: 'Komorlar',
      flag: '🇰🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Moroni', 'Mutsamudu', 'Fomboni'],
    ),
    Country(
      code: 'CG',
      name: 'Republic of the Congo',
      localName: 'Kongo Cumhuriyeti',
      flag: '🇨🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Brazzaville', 'Pointe-Noire', 'Dolisie'],
    ),
    Country(
      code: 'CR',
      name: 'Costa Rica',
      localName: 'Kosta Rika',
      flag: '🇨🇷',
      defaultCurrency: 'USD',
      popularDestinations: [
        'San Jose',
        'Manuel Antonio',
        'Arenal',
        'Monteverde',
      ],
    ),
    Country(
      code: 'KW',
      name: 'Kuwait',
      localName: 'Kuveyt',
      flag: '🇰🇼',
      defaultCurrency: 'KWD',
      popularDestinations: ['Kuveyt Şehri', 'Salmiya', 'Hawalli'],
    ),
    Country(
      code: 'MK',
      name: 'North Macedonia',
      localName: 'Kuzey Makedonya',
      flag: '🇲🇰',
      defaultCurrency: 'EUR',
      popularDestinations: ['Üsküp', 'Ohrid', 'Manastır (Bitola)', 'Tetova'],
    ),
    Country(
      code: 'CU',
      name: 'Cuba',
      localName: 'Küba',
      flag: '🇨🇺',
      defaultCurrency: 'USD',
      popularDestinations: ['Havana', 'Varadero', 'Trinidad', 'Vinales'],
    ),
    Country(
      code: 'LA',
      name: 'Laos',
      localName: 'Laos',
      flag: '🇱🇦',
      defaultCurrency: 'USD',
      popularDestinations: ['Vientiane', 'Luang Prabang', 'Vang Vieng'],
    ),
    Country(
      code: 'LS',
      name: 'Lesotho',
      localName: 'Lesoto',
      flag: '🇱🇸',
      defaultCurrency: 'USD',
      popularDestinations: ['Maseru', 'Semonkong', 'Leribe'],
    ),
    Country(
      code: 'LV',
      name: 'Latvia',
      localName: 'Letonya',
      flag: '🇱🇻',
      defaultCurrency: 'EUR',
      popularDestinations: ['Riga', 'Jurmala', 'Sigulda', 'Liepaja'],
    ),
    Country(
      code: 'LR',
      name: 'Liberia',
      localName: 'Liberya',
      flag: '🇱🇷',
      defaultCurrency: 'USD',
      popularDestinations: ['Monrovia', 'Gbarnga', 'Buchanan'],
    ),
    Country(
      code: 'LY',
      name: 'Libya',
      localName: 'Libya',
      flag: '🇱🇾',
      defaultCurrency: 'USD',
      popularDestinations: ['Trablus', 'Bingazi', 'Misrata'],
    ),
    Country(
      code: 'LI',
      name: 'Liechtenstein',
      localName: 'Lihtenştayn',
      flag: '🇱🇮',
      defaultCurrency: 'CHF',
      popularDestinations: ['Vaduz', 'Schaan', 'Balzers', 'Malbun'],
    ),
    Country(
      code: 'LT',
      name: 'Lithuania',
      localName: 'Litvanya',
      flag: '🇱🇹',
      defaultCurrency: 'EUR',
      popularDestinations: ['Vilnius', 'Kaunas', 'Klaipeda', 'Trakai'],
    ),
    Country(
      code: 'LB',
      name: 'Lebanon',
      localName: 'Lübnan',
      flag: '🇱🇧',
      defaultCurrency: 'USD',
      popularDestinations: ['Beyrut', 'Byblos', 'Trablusşam', 'Baalbek'],
    ),
    Country(
      code: 'LU',
      name: 'Luxembourg',
      localName: 'Lüksemburg',
      flag: '🇱🇺',
      defaultCurrency: 'EUR',
      popularDestinations: ['Lüksemburg Şehri', 'Esch-sur-Alzette', 'Vianden'],
    ),
    Country(
      code: 'HU',
      name: 'Hungary',
      localName: 'Macaristan',
      flag: '🇭🇺',
      defaultCurrency: 'HUF',
      popularDestinations: [
        'Budapeşte',
        'Debrecen',
        'Szeged',
        'Balaton Gölü',
        'Eger',
      ],
    ),
    Country(
      code: 'MG',
      name: 'Madagascar',
      localName: 'Madagaskar',
      flag: '🇲🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Antananarivo', 'Nosy Be', 'Morondava'],
    ),
    Country(
      code: 'MW',
      name: 'Malawi',
      localName: 'Malavi',
      flag: '🇲🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Lilongwe', 'Blantyre', 'Malavi Gölü'],
    ),
    Country(
      code: 'MV',
      name: 'Maldives',
      localName: 'Maldivler',
      flag: '🇲🇻',
      defaultCurrency: 'USD',
      popularDestinations: ['Male', 'Maafushi', 'Ari Atoll', 'Baa Atoll'],
    ),
    Country(
      code: 'MY',
      name: 'Malaysia',
      localName: 'Malezya',
      flag: '🇲🇾',
      defaultCurrency: 'MYR',
      popularDestinations: [
        'Kuala Lumpur',
        'Penang',
        'Langkawi',
        'Malakka',
        'Kota Kinabalu',
      ],
    ),
    Country(
      code: 'ML',
      name: 'Mali',
      localName: 'Mali',
      flag: '🇲🇱',
      defaultCurrency: 'USD',
      popularDestinations: ['Bamako', 'Timbuktu', 'Djenné'],
    ),
    Country(
      code: 'MT',
      name: 'Malta',
      localName: 'Malta',
      flag: '🇲🇹',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Valletta',
        'Sliema',
        'Mdina',
        'Gozo',
        'St. Julian’s',
      ],
    ),
    Country(
      code: 'MH',
      name: 'Marshall Islands',
      localName: 'Marshall Adaları',
      flag: '🇲🇭',
      defaultCurrency: 'USD',
      popularDestinations: ['Majuro', 'Kwajalein', 'Ebeye'],
    ),
    Country(
      code: 'MU',
      name: 'Mauritius',
      localName: 'Mauritius',
      flag: '🇲🇺',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Port Louis',
        'Grand Baie',
        'Flic-en-Flac',
        'Le Morne',
      ],
    ),
    Country(
      code: 'MX',
      name: 'Mexico',
      localName: 'Meksika',
      flag: '🇲🇽',
      defaultCurrency: 'MXN',
      popularDestinations: [
        'Cancun',
        'Mexico City',
        'Playa del Carmen',
        'Oaxaca',
        'Tulum',
        'Guadalajara',
      ],
    ),
    Country(
      code: 'EG',
      name: 'Egypt',
      localName: 'Mısır',
      flag: '🇪🇬',
      defaultCurrency: 'EGP',
      popularDestinations: [
        'Kahire',
        'Şarm El-Şeyh',
        'Hurgada',
        'Luksor',
        'Gize',
        'İskenderiye',
      ],
    ),
    Country(
      code: 'FM',
      name: 'Micronesia',
      localName: 'Mikronezya',
      flag: '🇫🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Palikir', 'Chuuk', 'Yap'],
    ),
    Country(
      code: 'MN',
      name: 'Mongolia',
      localName: 'Moğolistan',
      flag: '🇲🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Ulanbatur', 'Gobi Çölü', 'Terelj'],
    ),
    Country(
      code: 'MD',
      name: 'Moldova',
      localName: 'Moldova',
      flag: '🇲🇩',
      defaultCurrency: 'EUR',
      popularDestinations: ['Kişinev', 'Tiraspol', 'Orhei'],
    ),
    Country(
      code: 'MC',
      name: 'Monaco',
      localName: 'Monako',
      flag: '🇲🇨',
      defaultCurrency: 'EUR',
      popularDestinations: ['Monte Carlo', 'Monaco-Ville', 'La Condamine'],
    ),
    Country(
      code: 'MR',
      name: 'Mauritania',
      localName: 'Moritanya',
      flag: '🇲🇷',
      defaultCurrency: 'USD',
      popularDestinations: ['Nuakşot', 'Nuadibu', 'Chinguetti'],
    ),
    Country(
      code: 'MZ',
      name: 'Mozambique',
      localName: 'Mozambik',
      flag: '🇲🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Maputo', 'Vilankulo', 'Bazaruto'],
    ),
    Country(
      code: 'MM',
      name: 'Myanmar',
      localName: 'Myanmar',
      flag: '🇲🇲',
      defaultCurrency: 'USD',
      popularDestinations: ['Yangon', 'Bagan', 'Mandalay', 'Inle Gölü'],
    ),
    Country(
      code: 'NA',
      name: 'Namibia',
      localName: 'Namibya',
      flag: '🇳🇦',
      defaultCurrency: 'USD',
      popularDestinations: ['Windhoek', 'Sossusvlei', 'Swakopmund', 'Etosha'],
    ),
    Country(
      code: 'NR',
      name: 'Nauru',
      localName: 'Nauru',
      flag: '🇳🇷',
      defaultCurrency: 'AUD',
      popularDestinations: ['Yaren', 'Boe', 'Denigomodu'],
    ),
    Country(
      code: 'NP',
      name: 'Nepal',
      localName: 'Nepal',
      flag: '🇳🇵',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Katmandu',
        'Pokhara',
        'Everest Ana Kampı',
        'Chitwan',
      ],
    ),
    Country(
      code: 'NE',
      name: 'Niger',
      localName: 'Nijer',
      flag: '🇳🇪',
      defaultCurrency: 'USD',
      popularDestinations: ['Niamey', 'Zinder', 'Agadez'],
    ),
    Country(
      code: 'NG',
      name: 'Nigeria',
      localName: 'Nijerya',
      flag: '🇳🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Lagos', 'Abuja', 'Kano', 'Ibadan'],
    ),
    Country(
      code: 'NI',
      name: 'Nicaragua',
      localName: 'Nikaragua',
      flag: '🇳🇮',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Managua',
        'Granada',
        'San Juan del Sur',
        'Ometepe',
      ],
    ),
    Country(
      code: 'NO',
      name: 'Norway',
      localName: 'Norveç',
      flag: '🇳🇴',
      defaultCurrency: 'NOK',
      popularDestinations: [
        'Oslo',
        'Bergen',
        'Tromsø',
        'Lofoten',
        'Stavanger',
        'Geiranger',
      ],
    ),
    Country(
      code: 'CF',
      name: 'Central African Republic',
      localName: 'Orta Afrika Cumhuriyeti',
      flag: '🇨🇫',
      defaultCurrency: 'USD',
      popularDestinations: ['Bangui', 'Bimbo', 'Berbérati'],
    ),
    Country(
      code: 'UZ',
      name: 'Uzbekistan',
      localName: 'Özbekistan',
      flag: '🇺🇿',
      defaultCurrency: 'USD',
      popularDestinations: ['Semerkant', 'Buhara', 'Taşkent', 'Hive'],
    ),
    Country(
      code: 'PK',
      name: 'Pakistan',
      localName: 'Pakistan',
      flag: '🇵🇰',
      defaultCurrency: 'PKR',
      popularDestinations: ['İslamabad', 'Lahor', 'Karaçi', 'Hunza Vadisi'],
    ),
    Country(
      code: 'PW',
      name: 'Palau',
      localName: 'Palau',
      flag: '🇵🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Ngerulmud', 'Koror', 'Peleliu'],
    ),
    Country(
      code: 'PA',
      name: 'Panama',
      localName: 'Panama',
      flag: '🇵🇦',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Panama City',
        'Bocas del Toro',
        'Boquete',
        'San Blas',
      ],
    ),
    Country(
      code: 'PG',
      name: 'Papua New Guinea',
      localName: 'Papua Yeni Gine',
      flag: '🇵🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Port Moresby', 'Lae', 'Mount Hagen'],
    ),
    Country(
      code: 'PY',
      name: 'Paraguay',
      localName: 'Paraguay',
      flag: '🇵🇾',
      defaultCurrency: 'USD',
      popularDestinations: ['Asuncion', 'Ciudad del Este', 'Encarnacion'],
    ),
    Country(
      code: 'PE',
      name: 'Peru',
      localName: 'Peru',
      flag: '🇵🇪',
      defaultCurrency: 'PEN',
      popularDestinations: [
        'Cusco',
        'Machu Picchu',
        'Lima',
        'Arequipa',
        'Titicaca Gölü',
      ],
    ),
    Country(
      code: 'PL',
      name: 'Poland',
      localName: 'Polonya',
      flag: '🇵🇱',
      defaultCurrency: 'PLN',
      popularDestinations: [
        'Krakow',
        'Varşova',
        'Wroclaw',
        'Gdansk',
        'Zakopane',
      ],
    ),
    Country(
      code: 'PT',
      name: 'Portugal',
      localName: 'Portekiz',
      flag: '🇵🇹',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Lizbon',
        'Porto',
        'Algarve',
        'Sintra',
        'Madeira',
        'Azor Adaları',
      ],
    ),
    Country(
      code: 'RO',
      name: 'Romania',
      localName: 'Romanya',
      flag: '🇷🇴',
      defaultCurrency: 'RON',
      popularDestinations: [
        'Bükreş',
        'Braşov',
        'Sibiu',
        'Köstence',
        'Cluj-Napoca',
      ],
    ),
    Country(
      code: 'RW',
      name: 'Rwanda',
      localName: 'Ruanda',
      flag: '🇷🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Kigali', 'Volcanoes Ulusal Parkı', 'Kivu Gölü'],
    ),
    Country(
      code: 'RU',
      name: 'Russia',
      localName: 'Rusya',
      flag: '🇷🇺',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Moskova',
        'St. Petersburg',
        'Kazan',
        'Soçi',
        'Baykal Gölü',
      ],
    ),
    Country(
      code: 'KN',
      name: 'Saint Kitts and Nevis',
      localName: 'Saint Kitts ve Nevis',
      flag: '🇰🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Basseterre', 'Charlestown', 'Sandy Point'],
    ),
    Country(
      code: 'LC',
      name: 'Saint Lucia',
      localName: 'Saint Lucia',
      flag: '🇱🇨',
      defaultCurrency: 'USD',
      popularDestinations: ['Castries', 'Soufriere', 'Gros Islet'],
    ),
    Country(
      code: 'VC',
      name: 'Saint Vincent and the Grenadines',
      localName: 'Saint Vincent ve Grenadinler',
      flag: '🇻🇨',
      defaultCurrency: 'USD',
      popularDestinations: ['Kingstown', 'Bequia', 'Mustique'],
    ),
    Country(
      code: 'WS',
      name: 'Samoa',
      localName: 'Samoa',
      flag: '🇼🇸',
      defaultCurrency: 'USD',
      popularDestinations: ['Apia', 'Salelologa', 'Mulifanua'],
    ),
    Country(
      code: 'SM',
      name: 'San Marino',
      localName: 'San Marino',
      flag: '🇸🇲',
      defaultCurrency: 'EUR',
      popularDestinations: ['San Marino Şehri', 'Borgo Maggiore', 'Serravalle'],
    ),
    Country(
      code: 'ST',
      name: 'Sao Tome and Principe',
      localName: 'Sao Tome ve Principe',
      flag: '🇸🇹',
      defaultCurrency: 'USD',
      popularDestinations: ['São Tomé', 'Santo António', 'Neves'],
    ),
    Country(
      code: 'SN',
      name: 'Senegal',
      localName: 'Senegal',
      flag: '🇸🇳',
      defaultCurrency: 'USD',
      popularDestinations: ['Dakar', 'Saint-Louis', 'Saly'],
    ),
    Country(
      code: 'SC',
      name: 'Seychelles',
      localName: 'Seyşeller',
      flag: '🇸🇨',
      defaultCurrency: 'USD',
      popularDestinations: ['Mahe', 'Praslin', 'La Digue', 'Victoria'],
    ),
    Country(
      code: 'RS',
      name: 'Serbia',
      localName: 'Sırbistan',
      flag: '🇷🇸',
      defaultCurrency: 'RSD',
      popularDestinations: [
        'Belgrad',
        'Novi Sad',
        'Niş',
        'Subotica',
        'Zlatibor',
      ],
    ),
    Country(
      code: 'SL',
      name: 'Sierra Leone',
      localName: 'Sierra Leone',
      flag: '🇸🇱',
      defaultCurrency: 'USD',
      popularDestinations: ['Freetown', 'Bo', 'Kenema'],
    ),
    Country(
      code: 'SG',
      name: 'Singapore',
      localName: 'Singapur',
      flag: '🇸🇬',
      defaultCurrency: 'SGD',
      popularDestinations: ['Marina Bay', 'Sentosa', 'Orchard Road', 'Changi'],
    ),
    Country(
      code: 'SK',
      name: 'Slovakia',
      localName: 'Slovakya',
      flag: '🇸🇰',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Bratislava',
        'Košice',
        'Yüksek Tatralar',
        'Poprad',
      ],
    ),
    Country(
      code: 'SI',
      name: 'Slovenia',
      localName: 'Slovenya',
      flag: '🇸🇮',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Ljubljana',
        'Bled Gölü',
        'Piran',
        'Bohinj',
        'Maribor',
      ],
    ),
    Country(
      code: 'SB',
      name: 'Solomon Islands',
      localName: 'Solomon Adaları',
      flag: '🇸🇧',
      defaultCurrency: 'USD',
      popularDestinations: ['Honiara', 'Gizo', 'Auki'],
    ),
    Country(
      code: 'SO',
      name: 'Somalia',
      localName: 'Somali',
      flag: '🇸🇴',
      defaultCurrency: 'USD',
      popularDestinations: ['Mogadişu', 'Hargeisa', 'Kismayo'],
    ),
    Country(
      code: 'LK',
      name: 'Sri Lanka',
      localName: 'Sri Lanka',
      flag: '🇱🇰',
      defaultCurrency: 'USD',
      popularDestinations: ['Kolombo', 'Kandy', 'Ella', 'Galle', 'Sigiriya'],
    ),
    Country(
      code: 'SD',
      name: 'Sudan',
      localName: 'Sudan',
      flag: '🇸🇩',
      defaultCurrency: 'USD',
      popularDestinations: ['Hartum', 'Port Sudan', 'Kassala'],
    ),
    Country(
      code: 'SR',
      name: 'Suriname',
      localName: 'Surinam',
      flag: '🇸🇷',
      defaultCurrency: 'USD',
      popularDestinations: ['Paramaribo', 'Lelydorp', 'Nieuw Nickerie'],
    ),
    Country(
      code: 'SY',
      name: 'Syria',
      localName: 'Suriye',
      flag: '🇸🇾',
      defaultCurrency: 'USD',
      popularDestinations: ['Şam', 'Halep', 'Lazkiye', 'Humus'],
    ),
    Country(
      code: 'SA',
      name: 'Saudi Arabia',
      localName: 'Suudi Arabistan',
      flag: '🇸🇦',
      defaultCurrency: 'SAR',
      popularDestinations: ['Riyad', 'Cidde', 'Mekke', 'Medine', 'Al Ula'],
    ),
    Country(
      code: 'CL',
      name: 'Chile',
      localName: 'Şili',
      flag: '🇨🇱',
      defaultCurrency: 'CLP',
      popularDestinations: [
        'Santiago',
        'Valparaiso',
        'Atacama Çölü',
        'Torres del Paine',
      ],
    ),
    Country(
      code: 'TJ',
      name: 'Tajikistan',
      localName: 'Tacikistan',
      flag: '🇹🇯',
      defaultCurrency: 'USD',
      popularDestinations: ['Duşanbe', 'Hucand', 'Pamir Dağları'],
    ),
    Country(
      code: 'TZ',
      name: 'Tanzania',
      localName: 'Tanzanya',
      flag: '🇹🇿',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Zanzibar',
        'Serengeti',
        'Kilimanjaro',
        'Darüsselam',
      ],
    ),
    Country(
      code: 'TH',
      name: 'Thailand',
      localName: 'Tayland',
      flag: '🇹🇭',
      defaultCurrency: 'THB',
      popularDestinations: [
        'Bangkok',
        'Phuket',
        'Chiang Mai',
        'Koh Samui',
        'Pattaya',
        'Krabi',
      ],
    ),
    Country(
      code: 'TG',
      name: 'Togo',
      localName: 'Togo',
      flag: '🇹🇬',
      defaultCurrency: 'USD',
      popularDestinations: ['Lomé', 'Sokodé', 'Kara'],
    ),
    Country(
      code: 'TO',
      name: 'Tonga',
      localName: 'Tonga',
      flag: '🇹🇴',
      defaultCurrency: 'USD',
      popularDestinations: ["Nuku'alofa", 'Neiafu', 'Pangai'],
    ),
    Country(
      code: 'TT',
      name: 'Trinidad and Tobago',
      localName: 'Trinidad ve Tobago',
      flag: '🇹🇹',
      defaultCurrency: 'USD',
      popularDestinations: ['Port of Spain', 'San Fernando', 'Scarborough'],
    ),
    Country(
      code: 'TN',
      name: 'Tunisia',
      localName: 'Tunus',
      flag: '🇹🇳',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Tunus',
        'Sousse',
        'Hammamet',
        'Cerbe Adası',
        'Sidi Bou Said',
      ],
    ),
    Country(
      code: 'TV',
      name: 'Tuvalu',
      localName: 'Tuvalu',
      flag: '🇹🇻',
      defaultCurrency: 'AUD',
      popularDestinations: ['Funafuti', 'Nanumea', 'Nui'],
    ),
    Country(
      code: 'TM',
      name: 'Turkmenistan',
      localName: 'Türkmenistan',
      flag: '🇹🇲',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Aşkabat',
        'Türkmenbaşı',
        'Merv',
        'Cehennem Kapısı (Darvaza)',
      ],
    ),
    Country(
      code: 'UG',
      name: 'Uganda',
      localName: 'Uganda',
      flag: '🇺🇬',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Kampala',
        'Entebbe',
        'Bwindi Goril Parkı',
        'Jinja',
      ],
    ),
    Country(
      code: 'UA',
      name: 'Ukraine',
      localName: 'Ukrayna',
      flag: '🇺🇦',
      defaultCurrency: 'EUR',
      popularDestinations: ['Kiev', 'Lviv', 'Odessa', 'Harkov'],
    ),
    Country(
      code: 'OM',
      name: 'Oman',
      localName: 'Umman',
      flag: '🇴🇲',
      defaultCurrency: 'OMR',
      popularDestinations: ['Maskat', 'Salalah', 'Nizwa', 'Wahiba Sands'],
    ),
    Country(
      code: 'UY',
      name: 'Uruguay',
      localName: 'Uruguay',
      flag: '🇺🇾',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Montevideo',
        'Punta del Este',
        'Colonia del Sacramento',
      ],
    ),
    Country(
      code: 'JO',
      name: 'Jordan',
      localName: 'Ürdün',
      flag: '🇯🇴',
      defaultCurrency: 'JOD',
      popularDestinations: ['Petra', 'Amman', 'Wadi Rum', 'Akabe', 'Ölü Deniz'],
    ),
    Country(
      code: 'VU',
      name: 'Vanuatu',
      localName: 'Vanuatu',
      flag: '🇻🇺',
      defaultCurrency: 'USD',
      popularDestinations: ['Port Vila', 'Luganville', 'Tanna'],
    ),
    Country(
      code: 'VA',
      name: 'Vatican City',
      localName: 'Vatikan',
      flag: '🇻🇦',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Aziz Petrus Bazilikası',
        'Vatikan Müzeleri',
        'Sistine Şapeli',
      ],
    ),
    Country(
      code: 'VE',
      name: 'Venezuela',
      localName: 'Venezuela',
      flag: '🇻🇪',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Karakas',
        'Angel Şelalesi',
        'Los Roques',
        'Merida',
      ],
    ),
    Country(
      code: 'VN',
      name: 'Vietnam',
      localName: 'Vietnam',
      flag: '🇻🇳',
      defaultCurrency: 'VND',
      popularDestinations: [
        'Hanoi',
        'Ho Chi Minh',
        'Da Nang',
        'Ha Long Bay',
        'Hoi An',
        'Nha Trang',
      ],
    ),
    Country(
      code: 'YE',
      name: 'Yemen',
      localName: 'Yemen',
      flag: '🇾🇪',
      defaultCurrency: 'USD',
      popularDestinations: ['Sana', 'Aden', 'Sokotra Adası'],
    ),
    Country(
      code: 'NZ',
      name: 'New Zealand',
      localName: 'Yeni Zelanda',
      flag: '🇳🇿',
      defaultCurrency: 'NZD',
      popularDestinations: [
        'Auckland',
        'Queenstown',
        'Wellington',
        'Christchurch',
        'Rotorua',
      ],
    ),
    Country(
      code: 'GR',
      name: 'Greece',
      localName: 'Yunanistan',
      flag: '🇬🇷',
      defaultCurrency: 'EUR',
      popularDestinations: [
        'Atina',
        'Santorini',
        'Mikonos',
        'Girit',
        'Selanik',
        'Rodos',
        'Korfu',
      ],
    ),
    Country(
      code: 'ZM',
      name: 'Zambia',
      localName: 'Zambiya',
      flag: '🇿🇲',
      defaultCurrency: 'USD',
      popularDestinations: [
        'Lusaka',
        'Victoria Şelaleleri (Livingstone)',
        'South Luangwa',
      ],
    ),
    Country(
      code: 'ZW',
      name: 'Zimbabwe',
      localName: 'Zimbabve',
      flag: '🇿🇼',
      defaultCurrency: 'USD',
      popularDestinations: ['Harare', 'Victoria Şelaleleri', 'Bulawayo'],
    ),
    Country(
      code: 'HK',
      name: 'Hong Kong',
      localName: 'Hong Kong',
      flag: '🇭🇰',
      defaultCurrency: 'HKD',
      popularDestinations: [
        'Victoria Harbour',
        'Tsim Sha Tsui',
        'Central',
        'Lantau Island',
      ],
    ),
    Country(
      code: 'TW',
      name: 'Taiwan',
      localName: 'Tayvan',
      flag: '🇹🇼',
      defaultCurrency: 'TWD',
      popularDestinations: [
        'Taipei',
        'Kaohsiung',
        'Taichung',
        'Jiufen',
        'Tainan',
      ],
    ),
  ];

  static Country? findByCode(String? code) {
    if (code == null) return null;
    try {
      return allCountries.firstWhere(
        (c) => c.code.toUpperCase() == code.toUpperCase(),
      );
    } catch (_) {
      return null;
    }
  }

  static Country? fromCode(String? code) => findByCode(code);

  /// Finds a Country by its emoji flag (e.g. '🇹🇷' -> Turkey, '🇩🇪' -> Germany)
  static Country? findByFlag(String? flag) {
    if (flag == null || flag.trim().isEmpty) return null;
    final clean = flag.trim();
    for (final c in allCountries) {
      if (c.flag == clean) return c;
    }
    return null;
  }

  /// Resolves the Country object corresponding to a given itinerary stop string.
  /// Handles emoji flags, localized country names across all 20 languages,
  /// city names, country codes, and multi-segment strings (e.g. "🇹🇷 Türkiye", "Berlin, Almanya").
  static Country? resolveFromStop(String stop, {String? languageCode}) {
    final trimmed = stop.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('📍')) {
      final withoutPin = trimmed.replaceFirst('📍', '').trim();
      if (withoutPin.isEmpty) return null;
      // Only resolve if custom location explicitly includes a comma-separated country name
      if (withoutPin.contains(',')) {
        final countryPart = withoutPin.split(',').last.trim();
        for (final c in allCountries) {
          if (c.matchesSearch(countryPart)) return c;
        }
      }
      return null;
    }

    // 1. Check for leading flag emoji (Unicode Regional Indicator symbols)
    final runes = trimmed.runes.toList();
    if (runes.length >= 2 &&
        runes[0] >= 0x1F1E6 &&
        runes[0] <= 0x1F1FF &&
        runes[1] >= 0x1F1E6 &&
        runes[1] <= 0x1F1FF) {
      final flagEmoji = String.fromCharCodes([runes[0], runes[1]]);
      final matched = findByFlag(flagEmoji);
      if (matched != null) return matched;
    }

    // 2. Remove any leading emoji/icons to isolate the text
    String textOnly = trimmed;
    if (runes.length >= 2 &&
        runes[0] >= 0x1F1E6 &&
        runes[0] <= 0x1F1FF &&
        runes[1] >= 0x1F1E6 &&
        runes[1] <= 0x1F1FF) {
      textOnly = String.fromCharCodes(runes.sublist(2)).trim();
    } else if (runes.isNotEmpty &&
        (runes[0] == 0x2708 ||
            runes[0] == 0x1F30D ||
            runes[0] == 0x1F30E ||
            runes[0] == 0x1F30F)) {
      textOnly = String.fromCharCodes(runes.sublist(1)).trim();
    }

    if (textOnly.isEmpty) return null;

    // 3. Check exact country or city using findLocationExact
    final exact = findLocationExact(
      textOnly,
      languageCode: languageCode ?? 'en',
    );
    if (exact != null) return exact.country;

    // 4. If text contains a comma (e.g. "Berlin, Germany" or "Berlin, Almanya")
    if (textOnly.contains(',')) {
      final parts = textOnly.split(',');
      final cityPart = parts[0].trim();
      final countryPart = parts.sublist(1).join(',').trim();

      // Check country part first
      final countryExact = findLocationExact(
        countryPart,
        languageCode: languageCode ?? 'en',
      );
      if (countryExact != null) return countryExact.country;

      for (final c in allCountries) {
        if (c.matchesSearch(countryPart)) return c;
      }

      // Check city part
      final cityObj = CityNames.findCityExact(cityPart);
      if (cityObj != null) {
        final c = findByCode(cityObj.countryCode);
        if (c != null) return c;
      }
    }

    // 5. Check matchesSearch across all countries and languages
    for (final c in allCountries) {
      if (c.matchesSearch(textOnly)) return c;
    }

    // 6. Check city search
    final cityObj = CityNames.findCityExact(textOnly);
    if (cityObj != null) {
      return findByCode(cityObj.countryCode);
    }

    // 7. Check popular destinations (exact match only, preventing false positives on custom phrases)
    final lower = textOnly.toLowerCase();
    for (final c in allCountries) {
      if (c.popularDestinations.any((p) => p.toLowerCase() == lower)) {
        return c;
      }
    }

    return null;
  }

  /// Searches for real countries and cities matching the query with prefix-first priority.
  static List<LocationSearchResult> searchLocations(
    String query, {
    String languageCode = 'en',
    int limit = 8,
  }) {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];

    final prefixCountries = <LocationSearchResult>[];
    final containsCountries = <LocationSearchResult>[];
    final prefixCities = <LocationSearchResult>[];
    final containsCities = <LocationSearchResult>[];
    final seenCityKeys = <String>{};

    // 1. Search in the 220+ multilingual global cities first
    final cityMatches = CityNames.searchCities(q, limit: limit * 2);
    for (final city in cityMatches) {
      final c = Country.findByCode(city.countryCode);
      final locCity = city.getLocalizedName(languageCode);
      final locCountry =
          c?.getLocalizedName(languageCode) ??
          CountryNames.getCountryName(city.countryCode, languageCode) ??
          city.countryCode;
      final flag = c?.flag ?? '✈️';
      final cityKey = '${city.countryCode}_${locCity.toLowerCase()}';
      if (seenCityKeys.contains(cityKey)) continue;
      seenCityKeys.add(cityKey);

      final isPrefix =
          locCity.toLowerCase().startsWith(q) ||
          city.id.toLowerCase().startsWith(q) ||
          city.allSearchTerms.any((t) => t.startsWith(q));

      final result = LocationSearchResult(
        title: locCity,
        subtitle: '$locCountry (${city.countryCode})',
        formattedStop: '$flag $locCity, $locCountry',
        country:
            c ??
            Country(
              code: city.countryCode,
              name: locCountry,
              localName: locCountry,
              flag: flag,
              defaultCurrency: 'USD',
            ),
        isCity: true,
        cityName: locCity,
      );

      if (isPrefix) {
        prefixCities.add(result);
      } else {
        containsCities.add(result);
      }
    }

    // 2. Search in countries and legacy destinations
    for (final c in allCountries) {
      final locName = c.getLocalizedName(languageCode);
      final locLower = locName.toLowerCase();
      final engLower = c.name.toLowerCase();
      final trLower = c.localName.toLowerCase();
      final codeLower = c.code.toLowerCase();

      final isCountryPrefix =
          locLower.startsWith(q) ||
          engLower.startsWith(q) ||
          trLower.startsWith(q) ||
          codeLower == q;
      final isCountryContains =
          !isCountryPrefix &&
          (locLower.contains(q) || engLower.contains(q) || trLower.contains(q));

      if (isCountryPrefix) {
        prefixCountries.add(
          LocationSearchResult(
            title: locName,
            subtitle: '${c.code} • ${c.defaultCurrency}',
            formattedStop: '${c.flag} $locName',
            country: c,
            isCity: false,
          ),
        );
      } else if (isCountryContains) {
        containsCountries.add(
          LocationSearchResult(
            title: locName,
            subtitle: '${c.code} • ${c.defaultCurrency}',
            formattedStop: '${c.flag} $locName',
            country: c,
            isCity: false,
          ),
        );
      }

      // Check legacy popular destinations if not already found in CityNames
      for (final rawCity in c.popularDestinations) {
        final resolvedCity = CityNames.findCityExact(rawCity);
        final city = resolvedCity != null
            ? resolvedCity.getLocalizedName(languageCode)
            : rawCity;
        final cityKey = '${c.code}_${city.toLowerCase()}';
        if (seenCityKeys.contains(cityKey)) continue;

        final cityLower = city.toLowerCase();
        final rawLower = rawCity.toLowerCase();
        final isCityPrefix = cityLower.startsWith(q) || rawLower.startsWith(q);
        final isCityContains =
            !isCityPrefix && (cityLower.contains(q) || rawLower.contains(q));

        if (isCityPrefix || isCityContains) {
          seenCityKeys.add(cityKey);
          final res = LocationSearchResult(
            title: city,
            subtitle: '$locName (${c.code})',
            formattedStop: '${c.flag} $city, $locName',
            country: c,
            isCity: true,
            cityName: city,
          );
          if (isCityPrefix) {
            prefixCities.add(res);
          } else {
            containsCities.add(res);
          }
        }
      }
    }

    // Prefix matches come first, followed by contains matches
    return [
      ...prefixCities,
      ...prefixCountries,
      ...containsCities,
      ...containsCountries,
    ].take(limit).toList();
  }

  /// Exact match lookup for a location string (returns formatted country or city if found)
  static LocationSearchResult? findLocationExact(
    String input, {
    String languageCode = 'en',
  }) {
    final q = input.trim().toLowerCase();
    if (q.isEmpty) return null;

    // 1. Exact match on country name, localName, or code
    for (final c in allCountries) {
      final locName = c.getLocalizedName(languageCode);
      if (locName.toLowerCase() == q ||
          c.name.toLowerCase() == q ||
          c.localName.toLowerCase() == q ||
          c.code.toLowerCase() == q ||
          c.matchesSearch(q)) {
        return LocationSearchResult(
          title: locName,
          subtitle: '${c.code} • ${c.defaultCurrency}',
          formattedStop: '${c.flag} $locName',
          country: c,
          isCity: false,
        );
      }
    }

    // 2. Exact match on 220+ multilingual cities
    final resolvedCity = CityNames.findCityExact(q);
    if (resolvedCity != null) {
      final c = Country.findByCode(resolvedCity.countryCode);
      final locCity = resolvedCity.getLocalizedName(languageCode);
      final locCountry =
          c?.getLocalizedName(languageCode) ??
          CountryNames.getCountryName(resolvedCity.countryCode, languageCode) ??
          resolvedCity.countryCode;
      final flag = c?.flag ?? '✈️';
      return LocationSearchResult(
        title: locCity,
        subtitle: '$locCountry (${resolvedCity.countryCode})',
        formattedStop: '$flag $locCity, $locCountry',
        country:
            c ??
            Country(
              code: resolvedCity.countryCode,
              name: locCountry,
              localName: locCountry,
              flag: flag,
              defaultCurrency: 'USD',
            ),
        isCity: true,
        cityName: locCity,
      );
    }

    // 3. Fallback: match on legacy popular destination strings
    for (final c in allCountries) {
      final locName = c.getLocalizedName(languageCode);
      for (final city in c.popularDestinations) {
        if (city.toLowerCase() == q) {
          final resolved = CityNames.findCityExact(city);
          final locCity = resolved != null
              ? resolved.getLocalizedName(languageCode)
              : city;
          return LocationSearchResult(
            title: locCity,
            subtitle: '$locName (${c.code})',
            formattedStop: '${c.flag} $locCity, $locName',
            country: c,
            isCity: true,
            cityName: locCity,
          );
        }
      }
    }

    return null;
  }
}

/// Search result representing either a real Country or a City within a Country
class LocationSearchResult {
  final String title;
  final String subtitle;
  final String formattedStop;
  final Country country;
  final bool isCity;
  final String? cityName;

  const LocationSearchResult({
    required this.title,
    required this.subtitle,
    required this.formattedStop,
    required this.country,
    required this.isCity,
    this.cityName,
  });
}
