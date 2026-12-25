import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simple language management for the Hipro app.
/// Supports English and Hindi. Stores preference in SharedPreferences.
class AppTranslations {
  static const String _key = 'app_language';
  
  /// Current locale - defaults to English
  static Locale _locale = const Locale('en');

  /// Notifies the app whenever the selected language changes.
  static final ValueNotifier<Locale> localeNotifier =
      ValueNotifier<Locale>(const Locale('en'));
  
  static Locale get locale => _locale;
  
  /// Supported locales
  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('hi'),
  ];

  /// Initialize language from SharedPreferences
  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final langCode = prefs.getString(_key) ?? 'en';
    _locale = Locale(langCode);
    localeNotifier.value = _locale;
  }

  /// Change language and persist
  static Future<void> setLocale(Locale locale) async {
    _locale = locale;
    localeNotifier.value = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, locale.languageCode);
  }

  /// Get translated string for a key
  static String translate(String key) {
    if (_locale.languageCode == 'hi') {
      return _hi[key] ?? key;
    }
    return key;
  }

  /// Short alias for [translate].
  static String tr(String key) => translate(key);

  /// Returns Hindi title for a service/sub-service when Hindi is active.
  static String serviceTitle(String name, [String? titleHi]) {
    if (isHindi) {
      if (titleHi != null && titleHi.trim().isNotEmpty) {
        return titleHi.trim();
      }
      final trimmed = name.trim();
      return _hi[trimmed] ?? _hi[name] ?? name;
    }
    return name;
  }

  /// Returns Hindi description for a service when Hindi is active.
  static String serviceDescription(String desc, [String? descHi]) {
    if (isHindi) {
      if (descHi != null && descHi.trim().isNotEmpty) {
        return descHi.trim();
      }
      final trimmed = desc.trim();
      return _hi[trimmed] ?? _hi[desc] ?? desc;
    }
    return desc;
  }

  static String searchHint(String itemName) {
    return isHindi ? '"$itemName" खोजें...' : 'Search "$itemName"...';
  }

  static String servicesCountLabel(int count) {
    return isHindi ? '$count सेवाएं' : '$count Services';
  }

  static String viewAllServicesCount(int count) {
    return isHindi ? 'सभी देखें ($count सेवाएं)' : 'View All ($count Services)';
  }

  static String trustBanner(String city) {
    final cleanCity = city.trim().isEmpty
        ? (isHindi ? 'आपके शहर' : 'your city')
        : city.trim();
    return isHindi
        ? '$cleanCity में सैकड़ों संतुष्ट ग्राहकों का भरोसा • गुणवत्तापूर्ण काम • पारदर्शी प्रक्रिया'
        : 'Trusted by Hundreds of Happy Customers in $cleanCity • Quality Work • Transparent Process';
  }

  static String includesLabel(String subs) {
    return isHindi ? 'शामिल: $subs' : 'Includes: $subs';
  }

  static String fromPrice(String amount) {
    return isHindi ? '₹$amount से' : 'From ₹$amount';
  }

  static String inCartCount(int count) {
    return isHindi ? 'कार्ट में ($count)' : 'In Cart ($count)';
  }

  static String bookPrice(int amount) {
    return isHindi ? 'बुक करें (₹$amount)' : 'Book (₹$amount)';
  }

  static String requestQuoteFee(int amount) {
    return isHindi
        ? 'कोट अनुरोध करें (₹$amount विज़िट शुल्क)'
        : 'Request a Quote (₹$amount visit fee)';
  }

  static String addedToCart(String name) {
    return isHindi
        ? '$name कार्ट में जोड़ा गया!'
        : 'Added $name to Cart!';
  }

  static String qsCount(int count) {
    return isHindi ? '$count प्रश्न' : '$count Qs';
  }

  static String resultsFoundFor(String query) {
    return isHindi
        ? '"$query" के लिए कोई परिणाम नहीं मिला'
        : 'No results found for "$query"';
  }

  static String noServicesMatching(String query) {
    return isHindi
        ? '"$query" से मेल खाने वाली कोई सेवा नहीं मिली। दूसरे शब्दों से खोजें।'
        : 'No services matching "$_searchSafe(query)". Try searching with different keywords.';
  }

  static String _searchSafe(String q) => q;

  static String noServicesUnderCategory(String cat) {
    final catDisplay = serviceTitle(cat);
    return isHindi
        ? '"$catDisplay" श्रेणी में कोई सेवा नहीं मिली।'
        : 'No services found under the "$catDisplay" category.';
  }

  /// Check if current language is Hindi
  static bool get isHindi => _locale.languageCode == 'hi';

  /// Hindi translations map
  static const Map<String, String> _hi = {
    // Service card & modes
    'Book Now': 'अभी बुक करें',
    'Get a Quote': 'कोट लें',
    'Get Quote': 'कोट लें',
    'Quote Booking': 'कोट बुकिंग',
    'Instant Booking': 'तुरंत बुकिंग',
    'Direct Booking': 'सीधी बुकिंग',
    'Book instantly at fixed price': 'निश्चित कीमत पर तुरंत बुक करें',
    'Get Inspection': 'निरीक्षण करवाएं',
    'Expert visits & sends quote': 'विशेषज्ञ आकर कोटेशन भेजते हैं',
    'Book Directly': 'सीधे बुक करें',
    'Inspection Required': 'निरीक्षण आवश्यक',
    'Fixed': 'निश्चित',
    'Visit': 'विज़िट',
    'Visiting': 'विज़िट',
    'Book': 'बुक करें',
    'Book Visit': 'विज़िट बुक करें',
    'Quote': 'कोट',
    'Request Quote': 'कोट अनुरोध करें',
    'View Details': 'विवरण देखें',
    'Services': 'सेवाएं',
    'All Services': 'सभी सेवाएं',
    'All services': 'सभी सेवाएं',
    'All': 'सभी',
    'Popular Services': 'लोकप्रिय सेवाएं',
    'Popular Home Services': 'लोकप्रिय होम सेवाएं',
    'Explore Services': 'सेवाएं देखें',
    'View All': 'सभी देखें',
    'View All Services': 'सभी सेवाएं देखें',
    'Show Less': 'कम दिखाएं',
    'Home': 'होम',
    'My Bookings': 'मेरी बुकिंग',
    'Bookings': 'बुकिंग',
    'Requests': 'अनुरोध',
    'Quotations': 'कोटेशन',
    'Offers': 'ऑफ़र',
    'Favorites': 'पसंदीदा',
    'Notifications': 'सूचनाएं',
    'Search services...': 'सेवाएं खोजें...',
    'Search services, repairs, waterproofing...':
        'सेवाएं, मरम्मत, वाटरप्रूफिंग खोजें...',
    'Search repairs, waterproofing & services...':
        'मरम्मत, वाटरप्रूफिंग और सेवाएं खोजें...',
    'Search fresh vegetables, fruits & dairy...':
        'ताज़ी सब्ज़ियां, फल और डेयरी खोजें...',
    'Search safaris, camping & local adventures...':
        'सफारी, कैंपिंग और एडवेंचर खोजें...',
    'Select Location': 'स्थान चुनें',
    'Chat with Expert': 'विशेषज्ञ से चैट करें',
    'Refresh Services': 'सेवाएं रिफ्रेश करें',
    'Book a Service Now': 'अभी सेवा बुक करें',
    'Pick a service and book a visit': 'सेवा चुनें और विज़िट बुक करें',
    'No services available right now.': 'अभी कोई सेवा उपलब्ध नहीं है।',
    'Need Urgent Help?': 'तुरंत मदद चाहिए?',
    'Book an emergency instant service visit now':
        'अभी आपातकालीन तुरंत सेवा विज़िट बुक करें',
    'Home Services\nYour Way': 'होम सेवाएं\nआपकी सुविधा से',
    'Book directly or get an on-site inspection & quote.':
        'सीधे बुक करें या साइट निरीक्षण और कोटेशन लें।',
    'Failed to load services': 'सेवाएं लोड नहीं हो सकीं',
    'Try Again': 'पुनः प्रयास करें',
    'Retry': 'पुनः प्रयास करें',
    'No Services Found': 'कोई सेवा नहीं मिली',
    'Could not load services from backend':
        'सर्वर से सेवाएं लोड नहीं हो सकीं',
    'Select a service below to Book Now or Get a Quote':
        'अभी बुक करने या कोट लेने के लिए नीचे से सेवा चुनें',
    'Loading sub-services...': 'उप-सेवाएं लोड हो रही हैं...',

    // Home screen & hero
    'Hi,': 'नमस्ते,',
    'User': 'उपयोगकर्ता',
    'Hi, Welcome to Hipro': 'नमस्ते, Hipro में आपका स्वागत है',
    'Your trusted home service partner': 'आपका विश्वसनीय होम सर्विस पार्टनर',
    'Your Home,\n': 'आपका घर,\n',
    'Our Expertise': 'हमारी विशेषज्ञता',
    'Professional construction &\nmaintenance services':
        'प्रोफेशनल निर्माण और\nरखरखाव सेवाएं',
    'Book a Service →': 'सेवा बुक करें →',
    'Know what you need?\nBook directly.':
        'पता है क्या चाहिए?\nसीधे बुक करें।',
    'Inspection & Quote →': 'निरीक्षण और कोट →',
    'Not sure? Let our expert inspect and guide you.':
        'तय नहीं है? हमारे विशेषज्ञ से निरीक्षण और सलाह लें।',
    'Home repairs, waterproofing & construction':
        'घर की मरम्मत, वाटरप्रूफिंग और निर्माण',
    'Farm-fresh fruits, veggies & groceries':
        'खेत से ताज़े फल, सब्ज़ियां और किराना',
    'Curated safaris, camping & local trips':
        'चुनिंदा सफारी, कैंपिंग और लोकल ट्रिप्स',
    'Hipro': 'Hipro',
    'FreshBasket': 'फ्रेशबास्केट',
    'Groceries': 'किराना',
    'Adventure': 'एडवेंचर',
    'Trips & Fun': 'ट्रिप्स और मस्ती',
    'Store': 'स्टोर',
    'Orders': 'ऑर्डर',
    'Explore': 'एक्सप्लोर',
    'Passes': 'पास',
    'Hipro Services': 'Hipro सेवाएं',
    'Repairs, maintenance & construction — all in one place':
        'मरम्मत, रखरखाव और निर्माण — सब एक ही जगह',
    'How Hipro Works': 'Hipro कैसे काम करता है',
    'Three simple steps — no technical know-how needed.':
        'तीन आसान कदम — किसी तकनीकी जानकारी की ज़रूरत नहीं।',
    'Pick a service': 'सेवा चुनें',
    'Browse the list above': 'ऊपर दी सूची देखें',
    'Book a visit': 'विज़िट बुक करें',
    'Expert inspects & quotes': 'विशेषज्ञ जांच कर कोट देते हैं',
    'Approve & relax': 'मंज़ूरी दें और निश्चिंत रहें',
    'Work starts after your OK': 'आपकी सहमति के बाद काम शुरू',
    'NEW QUOTATION': 'नया कोटेशन',
    'You have received a quotation': 'आपको एक कोटेशन प्राप्त हुआ है',
    'Search Results': 'खोज परिणाम',
    'Clear Search': 'खोज साफ़ करें',
    'Try searching for home services, fresh fruits, or adventures':
        'होम सेवाएं, ताज़े फल या एडवेंचर खोजने का प्रयास करें',
    'Popular categories you can try:': 'लोकप्रिय श्रेणियां जिन्हें आप आज़मा सकते हैं:',
    'View All Categories': 'सभी श्रेणियां देखें',
    'Verified Hipro engineering service': 'सत्यापित Hipro इंजीनियरिंग सेवा',
    'FreshInBasket': 'FreshInBasket',
    'Fresh fruits, vegetables & daily essentials':
        'ताज़े फल, सब्ज़ियां और रोज़मर्रा की ज़रूरतें',
    'Shop All': 'सभी खरीदें',
    'Shop': 'खरीदें',
    'View': 'देखें',
    'Item': 'आइटम',
    'Items': 'आइटम',
    'Vegetables': 'सब्ज़ियां',
    'Fruits': 'फल',
    'Adventures & Outings': 'एडवेंचर और आउटिंग',
    'Curated outdoor activities & travel passes':
        'चुनिंदा आउटडोर गतिविधियां और ट्रैवल पास',
    'Explore All': 'सभी देखें',
    'Trending Adventures': 'ट्रेंडिंग एडवेंचर',

    // Seeded & common service categories
    'Civil Construction': 'सिविल निर्माण',
    'RCC Slab, Beam Casting, Column Jacketing, Foundation & Masonry.':
        'आरसीसी स्लैब, बीम कास्टिंग, कॉलम जैकेटिंग, नींव और चिनाई कार्य।',
    'Water Leakage Solutions': 'पानी रिसाव समाधान',
    'Stop Roof, Bathroom, Basement & Wall Seepage with nano-seal chemical barriers.':
        'नैनो-सील केमिकल बैरियर से छत, बाथरूम, बेसमेंट और दीवारों की सीलन रोकें।',
    'Waterproofing': 'वाटरप्रूफिंग',
    'Structure Repair': 'संरचना मरम्मत',
    'Repair Sagging Slabs, Corrosion, Foundation Cracks with carbon-fiber and polymer mortar.':
        'कार्बन-फाइबर और पॉलिमर मोर्टार से झुके स्लैब, जंग और नींव की दरारों की मरम्मत।',
    'Crack Stitching': 'दरार स्टिचिंग',
    'Epoxy injection, helical rebar stitching, and fiber mesh for active and dead cracks.':
        'दीवारों और छतों की दरारों के लिए इपॉक्सी इंजेक्शन, हेलिकल रिबार स्टिचिंग और फाइबर मेश।',
    'Damp Wall Treatment': 'सीलन दीवार उपचार',
    'Efflorescence (Shora) removal, chemical DPC barrier, and anti-mold sanitization.':
        'शोरा हटाना, केमिकल डीपीसी बैरियर और फफूंदी-रोधी उपचार।',
    'Plumbing & Drains': 'प्लंबिंग और ड्रेनेज',
    'Thermal leak detection, pipe replacement without breaking, and high-pressure jetting.':
        'थर्मल लीक जांच, बिना तोड़-फोड़ पाइप बदलाव और हाई-प्रेशर जेटिंग।',
    'Electrical & Wiring': 'इलेक्ट्रिकल और वायरिंग',
    'Short circuits, DB reorganizing, concealed wire renewal, earthing and MCB trips.':
        'शॉर्ट सर्किट, डीबी सुधार, कंसील्ड वायरिंग, अर्थिंग और एमसीबी ट्रिप समाधान।',
    'Painting & Wall Finish': 'पेंटिंग और वॉल फिनिश',
    'Interior luxury emulsions, exterior weather-coat, damp-proof putty, and designer walls.':
        'इंटीरियर इमल्शन, एक्सटीरियर वेदर-कोट, डैम्प-प्रूफ पुट्टी और डिज़ाइनर पेंटिंग।',
    'Tile & Flooring': 'टाइल और फ्लोरिंग',
    'Laser-aligned floor & wall vitrified tiles, marble diamond polish, and epoxy grouting.':
        'लेज़र-अलाइंड फर्श व दीवार टाइल्स, मार्बल डायमंड पॉलिश और इपॉक्सी ग्राउटिंग।',
    'POP Ceiling & Plaster': 'पीओपी सीलिंग और प्लास्टर',
    'Gypsum false ceiling, LED cove lighting channels, soundproof drywalls, and POP cornices.':
        'जिप्सम फॉल्स सीलिंग, एलईडी कोव लाइटिंग, साउंडप्रूफ ड्राईवॉल और पीओपी कॉर्निस।',
    'Architectural & 3D Plan': 'आर्किटेक्चर और 3D प्लान',
    '2D Vastu Floor Plans, 3D Elevation, Structural Drawings and Complete Virtual Walkthroughs.':
        '2D वास्तु फ्लोर प्लान, 3D एलिवेशन, स्ट्रक्चरल ड्राइंग और वर्चुअल वॉकथ्रू।',
    'Termite & Pest Control': 'दीमक और कीट नियंत्रण',
    'Pre & post construction anti-termite soil barrier, wood borer defense, and odorless gel.':
        'निर्माण पूर्व व बाद दीमक रोधी उपचार, वुड बोरर सुरक्षा और गंधरहित जेल।',
    'Water Tank Cleaning': 'पानी की टंकी की सफ़ाई',
    'Underground sump & overhead Sintex tank deep de-sludging, UV sterilization and pressure cleaning.':
        'भूमिगत और छत की टंकियों की डीप सफाई, यूवी कीटाणुनाशन और प्रेशर वॉशिंग।',
    'Glass & Windows': 'कांच और खिड़कियां',
    'Soundproof UPVC sliding windows, toughened glass shower cubicles, and balcony railings.':
        'साउंडप्रूफ यूपीवीसी स्लाइडिंग खिड़कियां, टफन्ड ग्लास शॉवर और बालकनी रेलिंग।',
    'Solar & Inverter Setup': 'सोलर और इन्वर्टर सेटअप',
    'Rooftop on-grid solar power systems, solar water heaters, net metering and battery backup.':
        'रूफटॉप ऑन-ग्रिड सोलर सिस्टम, सोलर वॉटर हीटर, नेट मीटरिंग और बैटरी बैकअप।',
    'Carpentry & Doors': 'बढ़ईगीरी और दरवाजे',
    'Flush doors, digital locks, modular kitchen maintenance, wardrobes, and wood polishing.':
        'फ्लश डोर, डिजिटल लॉक, मॉड्यूलर किचन रखरखाव, अलमारी और लकड़ी पॉलिशिंग।',
    'CCTV & Home Security': 'सीसीटीवी और होम सिक्योरिटी',
    'HD CCTV cameras, smartphone live stream, video door phone, and smart motion alarms.':
        'एचडी सीसीटीवी कैमरे, फोन लाइव व्यू, वीडियो डोर फोन और स्मार्ट मोशन अलार्म।',
    'Home Quality Inspection': 'होम क्वालिटी जांच',
    'Pre-possession technical inspection, concrete strength test, electrical & plumbing snag audit.':
        'कब्जे से पहले तकनीकी जांच, कंक्रीट मजबूती परीक्षण, इलेक्ट्रिकल व प्लंबिंग ऑडिट।',
    'Home Maintenance': 'होम रखरखाव',
    'Electrical': 'इलेक्ट्रिकल',
    'Plumbing': 'प्लंबिंग',
    'Painting': 'पेंटिंग',
    'Carpentry': 'कारपेंटरी',
    'Marble & Sandstone Care': 'मार्बल और सैंडस्टोन देखभाल',
    'Desert Cooling & Water Care': 'कूलिंग और पानी की देखभाल',
    'Renovation': 'नवीनीकरण',
    'Interior Design': 'इंटीरियर डिज़ाइन',
    'Tiles & Flooring': 'टाइल्स और फ्लोरिंग',
    'AC & Appliance Repair': 'एसी और उपकरण मरम्मत',
    'Cleaning': 'सफ़ाई सेवा',
    'Pest Control': 'पेस्ट कंट्रोल',

    // SubServiceDetailScreen UI & Labels
    'Service Price': 'सेवा मूल्य',
    'Visiting charge is non-refundable once confirmed.':
        'पुष्टि होने के बाद विज़िट शुल्क वापस नहीं होगा।',
    'Additional Charges': 'अतिरिक्त शुल्क',
    'FREE': 'मुफ़्त',
    "What's Included": 'इसमें क्या शामिल है',
    'Required Booking Details': 'आवश्यक बुकिंग विवरण',
    'Important Notes': 'महत्वपूर्ण नोट्स',
    'Select Service Type': 'सेवा प्रकार चुनें',
    'Choose one or more services • Pay the full price upfront':
        'एक या अधिक सेवाएं चुनें • पूरा शुल्क अभी दें',
    'In Cart': 'कार्ट में है',
    'Removed from Cart.': 'कार्ट से हटाया गया।',
    '1 engineer visit • Checks the site and measures the work • Pay the work price after the quote':
        '1 इंजीनियर विज़िट • साइट की जांच और काम की माप • कोट मिलने के बाद काम की राशि दें',
    'Price': 'कीमत',
    'Book Service': 'सेवा बुक करें',
    'Unavailable': 'उपलब्ध नहीं',
    'Required Detail': 'आवश्यक विवरण',
    'Text Input': 'टेक्स्ट इनपुट',
    'Numeric Value': 'संख्यात्मक मान',
    'Dropdown Choice': 'ड्रॉपडाउन विकल्प',
    'Required': 'अनिवार्य',
    'Optional': 'वैकल्पिक',

    // Subservice descriptions
    'Heavy duty shuttering, steel reinforcement binding and machine vibrator concrete casting.':
        'मज़बूत शटरिंग, स्टील सरिया बंधाई और मशीन वाइब्रेटर से कंक्रीट ढलाई।',
    'Micro-concrete pouring with polymer bonding to restore corroded load-bearing columns.':
        'जंग लगे लोड-बेयरिंग खंभों को मज़बूत करने के लिए पॉलिमर बॉन्डिंग और माइक्रो-कंक्रीट ढलाई।',
    'Strong brickwork with DPC damp barrier and reinforced concrete tie beams.':
        'डीपीसी नमी अवरोधक और प्रबलित कंक्रीट टाई बीम के साथ मज़बूत ईंट चिनाई।',
    'Vibration-free diamond core drilling for plumbing shafts, HVAC and renovations.':
        'प्लंबिंग शाफ्ट, एचवीएसी और नवीनीकरण के लिए बिना कंपन डायमंड कोर ड्रिलिंग।',
    'Multi-layer elastomeric polymer waterproofing and joint sealing with ponding test.':
        'पॉन्डिंग टेस्ट के साथ मल्टी-लेयर इलास्टोमेरिक पॉलिमर वाटरप्रूफिंग और जॉइंट सीलिंग।',
    'Concealed pipe inspection, non-invasive tile grouting, and chemical waterproofing.':
        'छिपे पाइप की जांच, बिना तोड़-फोड़ टाइल ग्राउटिंग और केमिकल वाटरप्रूफिंग।',
    'High-pressure polyurethane injection into concrete voids to permanently stop running leaks.':
        'चलते रिसाव को स्थायी रूप से रोकने के लिए कंक्रीट में हाई-प्रेशर पीयू रेज़िन इंजेक्शन।',
    'Negative side crystalline waterproofing barrier withstands high hydrostatic water pressure.':
        'उच्च पानी के दबाव को सहने वाला क्रिस्टलाइन वाटरप्रूफिंग बैरियर।',
    'Steel channel propping and carbon-fiber laminate strengthening for overloaded slabs.':
        'ज़्यादा भार वाले स्लैब के लिए स्टील चैनल सपोर्ट और कार्बन-फाइबर लैमिनेट सुदृढ़ीकरण।',
    'Full spalled concrete chipping, rust chemical passivation, and zinc-rich coating.':
        'खराब कंक्रीट हटाकर जंग-रोधी केमिकल उपचार और जिंक-रिच कोटिंग।',
    'Comprehensive civil engineering structural audit and soil settlement analysis.':
        'संपूर्ण सिविल इंजीनियरिंग संरचनात्मक ऑडिट और मिट्टी धंसने की जांच।',
    'Stainless steel helical ties grouted across fractures to mechanically lock separated masonry.':
        'दरारों के आर-पार स्टेनलेस स्टील हेलिकल टाई लगाकर चिनाई को मज़बूती से जोड़ना।',
    'Low-viscosity high-strength epoxy resin pumped under controlled pressure into micro-cracks.':
        'नियंत्रित दबाव में महीन दरारों में उच्च-शक्ति इपॉक्सी रेज़िन इंजेक्शन।',
    'Flexible elastomeric sealant reinforced with alkali-resistant fiberglass mesh tape.':
        'अल्कली-रोधी फाइबरग्लास मेश टेप के साथ लचीला इलास्टोमेरिक सीलेंट।',
    'Chemical neutralization of alkaline salts flaking off brickwork with deep penetrating barrier.':
        'ईंटों से निकलने वाले क्षारीय नमक (शोरा) का रासायनिक उपचार और सुरक्षा बैरियर।',
    'Silicone micro-emulsion cream injected into drill holes at skirting level to block capillary rise.':
        'ज़मीन से ऊपर चढ़ने वाली नमी रोकने के लिए स्कर्टिंग स्तर पर सिलिकॉन डीपीसी इंजेक्शन।',
    'Hospital-grade biocide treatment kills spores inside wet walls and prevents recurring growth.':
        'गीली दीवारों में फफूंदी और काले धब्बों को जड़ से खत्म करने वाला सुरक्षित बायोसाइड उपचार।',
    'Pinpoint hidden leaks behind tiles and under marble floors with zero guesswork damage.':
        'बिना तोड़-फोड़ टाइल और मार्बल के नीचे छिपे रिसाव का सटीक पता लगाना।',
    'Precision wall opening, solvent weld replacement, and 10-bar hydraulic pressure test.':
        'सटीक दीवार कटिंग, सॉल्वेंट वेल्ड पाइप बदलाव और 10-बार हाइड्रोलिक प्रेशर टेस्ट।',
    '200-bar rotary water jets clear grease, roots, and cement debris from choked underground lines.':
        '200-बार रोटरी वॉटर जेट से बंद भूमिगत लाइनों की ग्रीस और मलबे से सफ़ाई।',
    'Smart automatic pump controller and variable speed booster installation for constant pressure.':
        'समान पानी दबाव के लिए स्मार्ट ऑटोमैटिक पंप कंट्रोलर और बूस्टर इंस्टॉलेशन।',
    'Megger insulation resistance testing to find hidden insulation burns and current leaks.':
        'छिपे वायरिंग दोष और करंट लीकेज खोजने के लिए मेगर इंसुलेशन रेज़िस्टेंस जांच।',
    'FR-LSH copper wires pulled through existing conduits with balanced circuit allocation.':
        'मौजूदा कंड्यूट से आग-रोधी FR-LSH कॉपर वायरिंग और संतुलित सर्किट वितरण।',
    'Copper bonded rod with bentonite chemical compound ensures under 2-ohm ground safety.':
        '2-ओम से कम सुरक्षित ग्राउंडिंग के लिए कॉपर बॉन्डेड रॉड और बेंटोनाइट केमिकल अर्थिंग।',
    'Elastomeric exterior silicon paint repels heavy monsoon rains and UV solar degradation.':
        'तेज़ बारिश और धूप से बचाने वाला इलास्टोमेरिक एक्सटीरियर सिलिकॉन पेंट।',
    'Ultra-smooth velvet finish with scrub-resistant stain-clean technology and low VOC odorless paint.':
        'गंधरहित लो-वीओसी वॉशेबल पेंट के साथ अल्ट्रा-स्मूथ वेलवेट फिनिश।',
    'High polymer white cement putty leveled with halogen light inspection for flawless smooth walls.':
        'हैलोजन लाइट जांच के साथ स्मूथ दीवारों के लिए हाई-पॉलिमर व्हाइट सीमेंट पुट्टी।',
    'Rustic metallic finishes, spatula patterns, and Italian stucco textures for living and bedrooms.':
        'लिविंग रूम व बेडरूम के लिए रस्टिक मैटेलिक, स्पैचुला और इटैलियन स्टको टेक्सचर डिज़ाइन।',
    'Laser leveled installation using polymer modified tile adhesive with zero hollow sounds.':
        'पॉलिमर एडहेसिव और लेज़र लेवलिंग से बिना खोखली आवाज़ के परफेक्ट टाइल फिटिंग।',
    'Resin epoxy grout that never stains, chips, or absorbs dirty water in bathrooms and kitchens.':
        'बाथरूम और किचन के लिए दाग-रोधी व वाटरप्रूफ इपॉक्सी ग्राउटिंग।',
    '7-step planetary machine grinding with diamond pads delivers a flawless mirror-like glass shine.':
        'डायमंड पैड से 7-चरणीय मशीन ग्राइंडिंग द्वारा मार्बल पर शीशे जैसी चमक।',
    'Careful perimeter slicing to remove cracked or popping tiles without breaking surrounding floor.':
        'आस-पास की टाइल तोड़े बिना केवल क्षतिग्रस्त टाइल को सुरक्षित रूप से बदलना।',
    'GI metal framing with heavy gauge perimeter channels and moisture-resistant gypsum boards.':
        'मज़बूत जीआई मेटल फ्रेमिंग और नमी-रोधी जिप्सम बोर्ड से फॉल्स सीलिंग।',
    'Real gypsum plaster coat over raw masonry to deliver razor-straight 90-degree plumb corners.':
        'सीधे कोनों और समतल सतह के लिए ईंट चिनाई पर शुद्ध जिप्सम प्लास्टर कोट।',
    'Acoustic rockwool insulated stud partitions for home offices, bedrooms, and commercial suites.':
        'होम ऑफिस और कमरों के लिए ध्वनि-रोधी रॉकवूल इंसुलेटेड ड्राईवॉल पार्टीशन।',
    'Optimized space planning with dimensional room layouts, ventilation shafts and Vastu compliance.':
        'वास्तु अनुसार कमरों के माप, वेंटिलेशन और जगह के सर्वोत्तम उपयोग वाला 2D नक्शा।',
    'Photorealistic daytime and night lighting 3D renders with modern louvers, stone cladding and glass.':
        'दिन और रात की लाइटिंग के साथ आधुनिक 3D फ्रंट एलिवेशन रेंडर।',
    'Earthquake-resistant RCC structural detailing approved by licensed civil & structural engineers.':
        'लाइसेंस प्राप्त सिविल व स्ट्रक्चरल इंजीनियर द्वारा अनुमोदित भूकंप-रोधी RCC ड्राइंग।',
    'Precision skirting holes drilled at 1-foot intervals and pressurized termiticide injected to create chemical barrier.':
        'दीमक से बचाव के लिए 1 फीट की दूरी पर ड्रिल करके प्रेशर से केमिकल इंजेक्शन।',
    'Treating foundation trenches, backfilled earth, and plinth area with heavy duty anti-termite chemicals.':
        'निर्माण से पहले नींव, मिट्टी और प्लिंथ क्षेत्र का दीमक-रोधी केमिकल उपचार।',
    'Targeted syringe injection into wood borer flight holes with petroleum-based penetrating insecticide.':
        'लकड़ी के छेदों में सिरिंज इंजेक्शन द्वारा वुड बोरर कीड़ों का प्रभावी उपचार।',
    'Submersible de-watering, rotary wall scrubbing and anti-bacterial potassium sludge flush.':
        'मोटर से पानी निकासी, रोटरी स्क्रबिंग और जीवाणुरोधी सफ़ाई।',
    'Submersible de-watering, rotary rotary wall scrubbing and anti-bacterial potassium sludge flush.':
        'मोटर से पानी निकासी, रोटरी स्क्रबिंग और जीवाणुरोधी सफ़ाई।',
    'UV radiator lamp sterilization kills algae, bacteria and viruses with safe non-toxic sanitizing.':
        'सुरक्षित यूवी रेडिएशन द्वारा टंकी की काई, बैक्टीरिया और वायरस का सफ़ाया।',
    'Food-grade non-toxic epoxy mortar lining seals pinhole leaks and expansion joints inside tanks.':
        'टंकी के अंदर छोटे छेद और जोड़ों को सील करने के लिए फूड-ग्रेड इपॉक्सी लाइनिंग।',
    'Multi-chambered German UPVC profiles with double glazed acoustic glass cutting street noise by 80%.':
        'बाहरी शोर को 80% तक कम करने वाली डबल-ग्लेज्ड साउंडप्रूफ UPVC स्लाइडिंग खिड़कियां।',
    '10mm frameless architectural toughened safety glass with SS 304 anti-rust hardware hinges.':
        'SS 304 जंग-रोधी फिटिंग के साथ 10mm फ्रेमलेस टफन्ड ग्लास शावर केबिन।',
    'Heavy duty aluminum base channel or stainless steel spigots for panoramic unhindered views.':
        'खूबसूरत खुले नज़ारे के लिए मज़बूत एल्युमिनियम चैनल और टफन्ड ग्लास बालकनी रेलिंग।',
    'High efficiency mono-crystalline PERC panels, solar inverter, structure anchoring and net metering.':
        'नेट मीटरिंग और मज़बूत स्ट्रक्चर के साथ हाई-एफिशिएंसी मोनो-PERC सोलर सिस्टम।',
    'Evacuated tube collector (ETC) system installation with pressurized plumbing loop.':
        'प्रेशराइज्ड प्लंबिंग लूप के साथ इवैकुएटेड ट्यूब (ETC) सोलर वॉटर हीटर इंस्टॉलेशन।',
    'Pure sine wave solar PCU with fast charging and seamless emergency load transfer.':
        'तेज़ चार्जिंग और निर्बाध बैकअप के लिए प्योर साइन वेव हाइब्रिड सोलर इन्वर्टर।',
    'Heavy teak/flush door alignment with biometric fingerprint, keypad and RFID mortise lock installation.':
        'बायोमेट्रिक फिंगरप्रिंट, कीपैड और RFID स्मार्ट लॉक के साथ मज़बूत दरवाजा फिटिंग।',
    'Tandem box realigning, soft-close hydraulic hinge replacement, and waterproof base sheet lining.':
        'टैंडम बॉक्स सुधार, सॉफ्ट-क्लोज़ हाइड्रोलिक हिंज बदलाव और वाटरप्रूफ बेस लाइनिंग।',
    'Melamine or polyurethane spray coat revitalizes dull wooden surfaces to an immaculate high-gloss finish.':
        'मेलामाइन व पीयू स्प्रे कोट से लकड़ी की सतहों को चमकदार नई जैसी फिनिश।',
    'Night vision infrared and color at night IP dome/bullet cameras connected to central NVR with mobile app.':
        'मोबाइल ऐप और NVR कनेक्टिविटी के साथ नाइट विज़न HD IP CCTV कैमरे।',
    '7-inch color touch screen indoor monitor with wide angle outdoor camera and two-way talk.':
        'वाइड-एंगल आउटडोर कैमरा और टू-वे टॉक के साथ 7-इंच कलर वीडियो डोर फोन।',
    'Wireless magnetic door/window contacts and PIR sensors with instant mobile push alerts.':
        'तुरंत मोबाइल अलर्ट के साथ वायरलेस डोर/विंडो सेंसर और PIR मोशन अलार्म।',
    'Comprehensive 150+ point audit of wall plaster, tile hollow sounds, plumbing slopes and electric circuits.':
        'दीवार प्लास्टर, टाइल खोखलापन, प्लंबिंग ढलान और बिजली सर्किट का 150+ पॉइंट ऑडिट।',
    'Non-destructive Schmidt rebound hammer test measures compressive strength of slabs and columns.':
        'बिना तोड़-फोड़ स्लैब और कॉलम की कंक्रीट मज़बूती मापने वाला रिबाउंड हैमर टेस्ट।',
    'FLIR thermal camera reveals hidden damp pockets behind fresh paint and thermal air leaks.':
        'FLIR थर्मल कैमरे से पेंट के पीछे छिपी नमी और एयर लीकेज की सटीक पहचान।',

    // Subservice checklist bullets
    'Deflection measurement': 'झुकाव (डिफ्लेक्शन) की माप',
    'Epoxy carbon laminate bonding': 'इपॉक्सी कार्बन लैमिनेट बॉन्डिंग',
    'Load testing certification': 'लोड टेस्टिंग प्रमाणपत्र',
    'Rebar gauge verification': 'सरिया गेज की जांच',
    'Cover block spacing': 'कवर ब्लॉक स्पेसिंग जांच',
    'Compressive cube test': 'कंक्रीट कंप्रेसिव क्यूब टेस्ट',
    'Rust converter application': 'जंग रोधी कन्वर्टर कोटिंग',
    'Shear key anchoring': 'शियर की एंकरिंग',
    'High-early strength mortar': 'उच्च शक्ति मोर्टार भराई',
    'Soil compaction': 'मिट्टी की मजबूती (कॉम्पैक्शन)',
    'Mortar ratio 1:4 audit': '1:4 मोर्टार अनुपात जांच',
    'Plinth water curing': 'प्लिंथ तराई (क्योरिंग)',
    'Non-destructive detection': 'बिना तोड़-फोड़ स्कैनिंग',
    'Precision diamond bit': 'सटीक डायमंड बिट ड्रिलिंग',
    'Structural integrity signoff': 'संरचनात्मक सुरक्षा सत्यापन',
    'Thermal imaging leak detection': 'थर्मल इमेजिंग से रिसाव जांच',
    'Primer + 3 waterproof coats': 'प्राइमर + 3 वाटरप्रूफ कोट',
    'Detailed work completion report': 'विस्तृत कार्य पूर्णता रिपोर्ट',
    'Tile grout replacement': 'टाइल ग्राउट बदलाव',
    'Trap seal inspection': 'ट्रैप सील निरीक्षण',
    'Concealed leak scan': 'छिपे रिसाव की जांच',
    'PU resin injection': 'पीयू रेज़िन इंजेक्शन',
    'Hydrophobic barrier creation': 'नमी-रोधी बैरियर निर्माण',
    'Zero-breakage repair': 'बिना तोड़-फोड़ मरम्मत',
    'Hydrostatic pressure audit': 'जल दबाव (हाइड्रोस्टैटिक) जांच',
    'Deep crystalline slurry coat': 'गहरी क्रिस्टलाइन स्लरी कोट',
    'Expansion joint elastomeric seal': 'एक्सपेंशन जॉइंट इलास्टोमेरिक सील',
    'Complete rebar exposure': 'सरिए को पूरी तरह खोलकर सफ़ाई',
    'Zinc primer application': 'जिंक प्राइमर कोटिंग',
    'Polymer mortar troweling': 'पॉलिमर मोर्टार प्लास्टर',
    'Settlement level audit': 'नींव स्तर की जांच',
    'Plinth beam deflection scan': 'प्लिंथ बीम झुकाव स्कैन',
    'Safety certification report': 'सुरक्षा प्रमाणपत्र रिपोर्ट',
    'Crack route channeling': 'दरार के रास्ते की कटिंग',
    'Helical bar anchoring': 'हेलिकल बार एंकरिंग',
    'Non-shrink grout fill': 'नॉन-श्रिंक ग्राउट भराई',
    'Port installation': 'इंजेक्शन पोर्ट लगाना',
    'Surface seal containment': 'सतह सीलिंग',
    'Core sample integrity check': 'मज़बूती नमूना जांच',
    'V-groove chase': 'वी-ग्रूव कटिंग',
    'Glass fiber mesh embedding': 'ग्लास फाइबर मेश लगाना',
    'Smooth sanding finish': 'स्मूथ सैंडिंग फिनिश',
    'Acid wash salt stripping': 'एसिड वॉश से नमक हटाना',
    'Shora neutralizer application': 'शोरा न्यूट्रलाइज़र कोट',
    'Breathable barrier prime': 'ब्रीदेबल सुरक्षा प्राइमर',
    'Drill hole spacing 120mm': '120mm दूरी पर ड्रिल छेद',
    'Deep cream saturation': 'गहरा सिलिकॉन इंजेक्शन',
    'Waterproof mortar capping': 'वाटरप्रूफ मोर्टार सीलिंग',
    'Spore eradication spray': 'फफूंदी नाशक स्प्रे',
    'Moisture dry-out cycle': 'नमी सुखाने की प्रक्रिया',
    'Anti-microbial sealant': 'एंटी-माइक्रोबियल सीलेंट',
    'Acoustic ground sensor scan': 'अकॉस्टिक ग्राउंड सेंसर स्कैन',
    'Thermal infrared heat imaging': 'थर्मल इन्फ्रारेड इमेजिंग',
    'Pinpoint location report': 'सटीक स्थान रिपोर्ट',
    'Hydraulic pump pressure test': 'हाइड्रोलिक पंप प्रेशर टेस्ट',
    'Brass fitting reinforcement': 'ब्रास फिटिंग मज़बूती',
    'Tile restoration match': 'मैचिंग टाइल बहाली',
    'Endoscope camera inspection': 'एंडोस्कोप कैमरा जांच',
    'High pressure flushing': 'हाई-प्रेशर फ्लशिंग',
    'Full gravity flow verified': 'पूर्ण जल प्रवाह जांच',
    'Non-return valve fitting': 'नॉन-रिटर्न वॉल्व फिटिंग',
    'Dry run protection test': 'ड्राई-रन सुरक्षा परीक्षण',
    'Optimal bar pressure calibration': 'सही पानी दबाव सेटिंग',
    'Phase balance test': 'फेज़ बैलेंस जांच',
    'RCCB leakage sensitivity check': 'RCCB लीकेज संवेदनशीलता जांच',
    'Spark-free modular busbar': 'स्पार्क-फ्री मॉड्यूलर बसबार',
    'FR-LSH certified wire pull': 'FR-LSH प्रमाणित वायरिंग',
    'Neutral integrity verification': 'न्यूट्रल लाइन जांच',
    'Load distribution blueprint': 'लोड वितरण योजना',
    'Earth pit resistance test': 'अर्थ पिट रेज़िस्टेंस टेस्ट',
    'Bentonite backfill compaction': 'बेंटोनाइट भराव कॉम्पैक्शन',
    'Lightning surge arrestor link': 'आकाशीय बिजली अरेस्टर लिंक',
    'High-pressure wall jet wash': 'हाई-प्रेशर वॉल वॉश',
    'Anti-algae primer application': 'काई-रोधी प्राइमर कोट',
    '2-coat weathercoat coverage': '2-कोट वेदरकोट पेंट',
    'Moisture meter reading under 10%': '10% से कम नमी जांच',
    '2-pass mechanized sanding': 'मशीन द्वारा डबल सैंडिंग',
    'Double topcoat brush & roller': 'डबल टॉपकोट फिनिश',
    'Base crack mesh filling': 'दरारों में मेश भराई',
    'Dual layer acrylic coat': 'डबल ऐक्रेलिक पुट्टी कोट',
    'Halogen shadow level inspection': 'हैलोजन लाइट सतह जांच',
    'Pattern sample mockup signoff': 'डिज़ाइन सैंपल स्वीकृति',
    'Base tinted primer': 'बेस टिंटेड प्राइमर',
    'Top glaze protective coat': 'सुरक्षात्मक टॉप ग्लेज़ कोट',
    'Subfloor levelling compound': 'फर्श लेवलिंग कंपाउंड',
    'Notched trowel polymer adhesive': 'नॉच्ड ट्रॉवेल पॉलिमर एडहेसिव',
    'Laser horizontal alignment': 'लेज़र समतल संरेखण',
    'Old grout channel extraction': 'पुराना ग्राउट निकालना',
    'Chemical joint drying': 'रासायनिक जॉइंट सुखाना',
    'Dual-component epoxy fill': 'टू-कंपोनेंट इपॉक्सी भराई',
    'Lippage joint leveling': 'जोड़ों की सतह बराबर करना',
    '7-stage resin diamond buffing': '7-चरणीय डायमंड बफिंग',
    'Nano crystallization sealer': 'नैनो क्रिस्टलाइज़ेशन सीलर',
    'Joint perimeter diamond scoring': 'किनारों की सटीक डायमंड कटिंग',
    'Careful tile lifting': 'टाइल को सुरक्षित निकालना',
    'Exact tone grout color match': 'सही रंग का ग्राउट मिलान',
    'Galvanized frame level check': 'गैल्वनाइज्ड फ्रेम लेवल जांच',
    '12.5mm gypsum board fastening': '12.5mm जिप्सम बोर्ड फिटिंग',
    'Joint tape seamless finish': 'जॉइंट टेप स्मूथ फिनिश',
    'Right angle plumb verification': '90-डिग्री समकोण जांच',
    'Straight-edge ruler leveling': 'स्ट्रेट-एज लेवलिंग',
    'Crack resistance mesh': 'दरार-रोधी फाइबर मेश',
    'Steel stud spacing 400mm': '400mm स्टील स्टड स्पेसिंग',
    'Acoustic mineral wool infill': 'साउंडप्रूफ मिनरल वूल भराई',
    'Dual board sound dampening': 'डबल बोर्ड ध्वनि अवरोधन',
    'Plot boundary survey': 'प्लॉट सीमा सर्वेक्षण',
    'Vastu cardinal compass alignment': 'वास्तु दिशा संरेखण',
    'Detailed CAD drawing delivery': 'विस्तृत CAD ड्राइंग डिलीवरी',
    'Multiple color palette concepts': 'मल्टीपल कलर पैलेट विकल्प',
    'Material specifications list': 'सामग्री विनिर्देश सूची',
    '4K high-res render renders': '4K हाई-रेज़ोल्यूशन 3D रेंडर',
    'Soil bearing capacity analysis': 'मिट्टी भार क्षमता विश्लेषण',
    'Rebar bar-bending schedule': 'सरिया बेंडिंग शेड्यूल (BBS)',
    'Licensed engineer stamp': 'लाइसेंस प्राप्त इंजीनियर मुहर',
    'Non-repellent chemical injection': 'नॉन-रिपेलेंट केमिकल इंजेक्शन',
    'Wall skirting hole sealing': 'दीवार के छेदों की सीलिंग',
    'Certified chemical treatment certificate': 'प्रमाणित केमिकल उपचार प्रमाणपत्र',
    'Trench bottom soil spraying': 'नींव खाई मिट्टी स्प्रे',
    'Backfill earth chemical emulsion': 'भराव मिट्टी केमिकल उपचार',
    'Plinth floor continuous barrier': 'प्लिंथ स्तर पर निरंतर सुरक्षा परत',
    'Pinhole syringe penetration': 'छेदों में सिरिंज इंजेक्शन',
    'Deep wood fiber soaking': 'लकड़ी के रेशों में गहरी सोख',
    'Surface protective oil coating': 'सतह पर सुरक्षात्मक ऑयल कोटिंग',
    'Sediment pump drainage': 'तलछट व पानी निकासी',
    'High pressure rotary jetting': 'हाई-प्रेशर रोटरी जेटिंग',
    'Bio-safe disinfection': 'बायो-सेफ कीटाणुनाशन',
    'Vacuum sludge extraction': 'वैक्यूम से गाद निकालना',
    'UV chamber radiation sweep': 'यूवी रेडिएशन कीटाणुशोधन',
    'TDS water test post-clean': 'सफ़ाई के बाद पानी TDS जांच',
    'Pinhole leak detection': 'पिनहोल लीकेज जांच',
    'Food-grade epoxy paste': 'फूड-ग्रेड इपॉक्सी पेस्ट',
    '24-Hour water cure test': '24-घंटे वाटर टेस्ट',
    'Acoustic double glazing': 'साउंडप्रूफ डबल ग्लेज़िंग',
    'Multi-point security lock': 'मल्टी-पॉइंट सिक्योरिटी लॉक',
    'Silicon perimeter seal': 'सिलिकॉन पेरीमीटर सीलिंग',
    '10mm safety glass certification': '10mm सेफ्टी ग्लास प्रमाणपत्र',
    'SS 304 hinge leveling': 'SS 304 हिंज लेवलिंग',
    'Anti-water leakage sweep': 'वाटर लीकेज रोकथाम स्ट्रिप',
    'Base channel anchoring': 'बेस चैनल एंकरिंग',
    'Wind load impact test': 'हवा भार सुरक्षा जांच',
    'Smooth chamfered edges': 'चिकने चैम्फर्ड किनारे',
    'Solar shadow analysis': 'धूप व छाया विश्लेषण',
    'Galvanized roof structure anchor': 'गैल्वनाइज्ड रूफ स्ट्रक्चर एंकर',
    'Government subsidy filing': 'सरकारी सब्सिडी आवेदन सहायता',
    'Vacuum tube inspection': 'वैक्यूम ट्यूब जांच',
    'Sacrificial anode rod check': 'एनोड रॉड जांच',
    'Thermostatic backup link': 'थर्मोस्टैटिक बैकअप कनेक्शन',
    'Battery state-of-charge test': 'बैटरी चार्जिंग स्थिति जांच',
    'DC surge protection SPD': 'DC सर्ज प्रोटेक्शन SPD',
    'Phase balance wiring': 'फेज़ बैलेंस वायरिंग',
    'Laser frame alignment': 'लेज़र फ्रेम संरेखण',
    'Mortise lock mortising': 'मॉर्टिज़ लॉक कटिंग व फिटिंग',
    'Weatherproof rubber beading': 'वेदरप्रूफ रबर बीडिंग',
    'Hydraulic pump tension set': 'हाइड्रोलिक पंप टेंशन सेटिंग',
    'Tandem runner lubrication': 'टैंडम चैनल लुब्रिकेशन',
    'Corrosion-proof screws': 'जंग-रोधी स्क्रू फिटिंग',
    'Grit 320 surface leveling': '320 ग्रिट सतह स्मूथिंग',
    'Wood filler color matching': 'वुड फिलर रंग मिलान',
    'Spray booth polyurethane seal': 'स्प्रे पॉलीयुरेथेन सीलिंग',
    'Cat6 cable conduit pull': 'Cat6 केबल कंड्यूट वायरिंग',
    'Optimal focal blindspot check': 'ब्लाइंडस्पॉट व एंगल जांच',
    'Remote cloud mobile view setup': 'मोबाइल रिमोट व्यू सेटअप',
    'Concealed cabling': 'कंसील्ड केबलिंग',
    'Electronic strike latch link': 'इलेक्ट्रॉनिक लॉक कनेक्शन',
    'Tamper alarm test': 'टैम्पर अलार्म टेस्ट',
    'Sensor RF signal test': 'सेंसर RF सिग्नल जांच',
    'Siren decibel verification': 'सायरन ध्वनि स्तर जांच',
    'Battery backup test': 'बैटरी बैकअप जांच',
    'Hollow tile sonic hammer test': 'खोखली टाइल सोनिक हैमर जांच',
    'Spirit level floor slope scan': 'स्पिरिट लेवल फर्श ढलान जांच',
    'Comprehensive snag PDF report': 'विस्तृत स्नैग PDF रिपोर्ट',
    '10-point test grid on beam': 'बीम पर 10-पॉइंट टेस्ट ग्रिड',
    'Compressive MPa calculation': 'कंप्रेसिव MPa मजबूती गणना',
    'Structural health certificate': 'संरचनात्मक स्वास्थ्य प्रमाणपत्र',
    'Thermal imaging baseline scan': 'थर्मल इमेजिंग बेसलाइन स्कैन',
    'Damp moisture % mapping': 'नमी प्रतिशत (%) मैपिंग',
    'Evidence annotated photo audit': 'प्रमाण सहित फोटो ऑडिट रिपोर्ट',

    // Booking sheet
    'Date & Time Slot': 'तारीख और समय स्लॉट',
    'Select Date': 'तारीख चुनें',
    'Select Time Slot': 'समय स्लॉट चुनें',
    'Service Address': 'सेवा पता',
    'Full Name': 'पूरा नाम',
    'Mobile Number': 'मोबाइल नंबर',
    'Address': 'पता',
    'City': 'शहर',
    'Landmark (optional)': 'लैंडमार्क (वैकल्पिक)',
    'Review & Confirm': 'समीक्षा और पुष्टि',
    'Review & Pay': 'समीक्षा और भुगतान',
    'Payment Summary': 'भुगतान सारांश',
    'Total Payable Now': 'विज़िट चार्ज (अभी)',
    'Continue to Address →': 'पते पर जाएं →',
    'Review & Pay →': 'समीक्षा और भुगतान →',
    'Pay': 'दें',
    '& Book Now →': 'और अभी बुक करें →',
    
    // Step progress
    'Date & Time': 'तारीख और समय',
    'You pay the visiting charge now. Any additional work cost will be shared after expert assessment.':
        'आप विज़िट चार्ज अभी देते हैं। अतिरिक्त काम की कीमत विशेषज्ञ आकलन के बाद बताई जाएगी।',
    'Pay visiting charge now — additional work cost will be shared after expert visit':
        'विज़िट चार्ज अभी दें — विशेषज्ञ की विज़िट के बाद अतिरिक्त काम की जानकारी दी जाएगी',
    'Visiting charge paid now. Final cost depends on work scope — expert will share details after assessment.':
        'विज़िट चार्ज अभी दिया। अंतिम कीमत काम के दायरे पर निर्भर — विशेषज्ञ आकलन के बाद जानकारी देंगे।',
    'Visiting charge is non-refundable if you cancel after expert is assigned.':
        'विशेषज्ञ को असाइन करने के बाद रद्द करने पर विज़िट चार्ज वापस नहीं होगा।',
    'Non-refundable': 'वापस नहीं होगा',

    // Success
    'Payment Successful!': 'भुगतान सफल!',
    'Booking Confirmed': 'बुकिंग पुष्टि',
    
    // Errors & dialogs
    'Booking Notice': 'बुकिंग सूचना',
    'Your payment was processed, but the booking record could not be confirmed automatically by the server.':
        'आपका भुगतान हो गया, लेकिन सर्वर पर बुकिंग रिकॉर्ड पुष्टि नहीं हो सका।',
    'Retry Now': 'फिर से प्रयास करें',
    'Contact Support': 'सहायता से संपर्क करें',
    'Close': 'बंद करें',
    'Error': 'त्रुटि',

    // Profile
    'Profile': 'प्रोफ़ाइल',
    'Settings': 'सेटिंग्स',
    'Language': 'भाषा',
    'Select Language': 'भाषा चुनें',
    'English': 'English',
    'Hindi': 'हिंदी',

    // Cart
    'Add to Cart': 'कार्ट में जोड़ें',
    'View Cart': 'कार्ट देखें',
    'Remove from Cart': 'कार्ट से हटाएं',
    'Cart': 'कार्ट',

    // Misc
    'Chat': 'चैट',
    'Verified Experts': 'सत्यापित विशेषज्ञ',
    'Service Guarantees': 'सेवा गारंटी',
  };
}

/// Widget wrapper that rebuilds when language changes
class LanguageBuilder extends StatelessWidget {
  final String textKey;
  final TextStyle? style;

  const LanguageBuilder({
    super.key,
    required this.textKey,
    this.style,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: AppTranslations.localeNotifier,
      builder: (_, __, ___) => Text(
        AppTranslations.translate(textKey),
        style: style,
      ),
    );
  }
}