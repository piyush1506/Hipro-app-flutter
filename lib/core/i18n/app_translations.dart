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
  static String serviceTitle(String name, String? titleHi) {
    if (isHindi) {
      if (titleHi != null && titleHi.trim().isNotEmpty) {
        return titleHi.trim();
      }
      return _hi[name] ?? name;
    }
    return name;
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
    'Fixed': 'निश्चित',
    'Visit': 'विज़िट',
    'Visiting': 'विज़िट',
    'Book': 'बुक करें',
    'Quote': 'कोट',
    'Request Quote': 'कोट अनुरोध करें',
    'View Details': 'विवरण देखें',
    'Services': 'सेवाएं',
    'All Services': 'सभी सेवाएं',
    'Popular Services': 'लोकप्रिय सेवाएं',
    'Explore Services': 'सेवाएं देखें',
    'View All': 'सभी देखें',
    'Home': 'होम',
    'My Bookings': 'मेरी बुकिंग',
    'Bookings': 'बुकिंग',
    'Requests': 'अनुरोध',
    'Quotations': 'कोटेशन',
    'Offers': 'ऑफ़र',
    'Favorites': 'पसंदीदा',
    'Notifications': 'सूचनाएं',
    'Search services...': 'सेवाएं खोजें...',

    // Common service categories
    'Civil Construction': 'सिविल निर्माण',
    'Water Leakage Solutions': 'पानी रिसाव समाधान',
    'Waterproofing': 'वाटरप्रूफिंग',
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