import 'dart:convert';
import 'package:flutter/material.dart';

class ServiceChargeItem {
  final String title;
  final double amount;
  final bool isFree;
  final String? subtitle;

  const ServiceChargeItem({
    required this.title,
    required this.amount,
    this.isFree = false,
    this.subtitle,
  });

  factory ServiceChargeItem.fromJson(Map<String, dynamic> json) {
    final amt = (json['amount'] is num)
        ? (json['amount'] as num).toDouble()
        : (double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0);
    final isFreeVal = json['isFree'] == true || (amt == 0 && json['isFree'] != false);
    return ServiceChargeItem(
      title: json['title']?.toString() ??
          json['name']?.toString() ??
          json['label']?.toString() ??
          'Additional Fee',
      amount: amt,
      isFree: isFreeVal,
      subtitle: json['subtitle']?.toString() ?? json['desc']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'amount': amount,
      'isFree': isFree,
      if (subtitle != null) 'subtitle': subtitle,
    };
  }
}

class SubService {
  final String id;
  final String name;
  final String? titleHi;
  final String desc;
  final String? image;
  final double visitingCharge;
  final List<ServiceChargeItem> additionalCharges;
  final bool bookNowEnabled;
  final bool getQuoteEnabled; 
  final bool isActive;
  final String defaultNotes;
  final List<String> checklist;
  final List<dynamic> requiredFields;

  const SubService({
    required this.id,
    required this.name,
    this.titleHi,
    required this.desc,
    this.image,
    this.visitingCharge = 199.0,
    this.additionalCharges = const [],
    this.bookNowEnabled = true,
    this.getQuoteEnabled = true,
    this.isActive = true,
    this.defaultNotes = '',
    this.checklist = const [],
    this.requiredFields = const [],
  });

  double get totalAmount {
    double total = visitingCharge;
    for (var c in additionalCharges) {
      if (!c.isFree) total += c.amount;
    }
    return total;
  }

  bool get supportsInstant => isActive && bookNowEnabled;
  bool get supportsQuotable => isActive && getQuoteEnabled;

  factory SubService.fromJson(Map<String, dynamic> json) {
    bool parseBool(dynamic val, {bool defaultValue = true}) {
      if (val == null) return defaultValue;
      if (val is bool) return val;
      if (val is num) return val != 0;
      if (val is String) {
        final s = val.trim().toLowerCase();
        if (s == 'true' || s == '1') return true;
        if (s == 'false' || s == '0') return false;
      }
      return defaultValue;
    }

    List<dynamic> parsedRequiredFields = [];
    final rawRf = json['requiredFields'] ?? json['customFields'] ?? json['questions'];
    if (rawRf is List) {
      parsedRequiredFields = List<dynamic>.from(rawRf);
    } else if (rawRf is String && rawRf.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawRf);
        if (decoded is List) {
          parsedRequiredFields = List<dynamic>.from(decoded);
        } else if (decoded is Map) {
          parsedRequiredFields = [decoded];
        }
      } catch (_) {}
    } else if (rawRf is Map) {
      parsedRequiredFields = [rawRf];
    }

    List<ServiceChargeItem> parsedCharges = [];

    final rawCharges = json['additionalCharges'] ?? json['charges'] ?? json['feeBreakdown'];
    if (rawCharges is List) {
      for (var c in rawCharges) {
        if (c is Map) parsedCharges.add(ServiceChargeItem.fromJson(Map<String, dynamic>.from(c)));
      }
    } else if (json['requiredFields'] is Map) {
      final rf = json['requiredFields'] as Map;
      final cList = rf['charges'] ?? rf['additionalCharges'] ?? rf['fees'];
      if (cList is List) {
        for (var c in cList) {
          if (c is Map) parsedCharges.add(ServiceChargeItem.fromJson(Map<String, dynamic>.from(c)));
        }
      }
    }

    // Extract any charge items from requiredFields
    for (var f in parsedRequiredFields) {
      if (f is Map &&
          (f['fieldType'] == 'charge' || f['fieldType'] == 'fee' || f['isCharge'] == true)) {
        parsedCharges.add(ServiceChargeItem.fromJson(Map<String, dynamic>.from(f)));
      }
    }

    // Customer questions (excluding internal charge items)
    final actualQuestions = parsedRequiredFields.where((f) {
      if (f is Map) {
        final type = f['fieldType']?.toString().toLowerCase();
        if (type == 'charge' || type == 'fee' || f['isCharge'] == true) return false;
      }
      return true;
    }).toList();

    final sName = json['name']?.toString() ?? json['titleEn']?.toString() ?? '';
    final rawImg = json['image']?.toString() ?? json['imageUrl']?.toString();

    return SubService(
      id: json['id']?.toString() ?? '',
      name: sName,
      titleHi: json['titleHi']?.toString(),
      desc: json['desc']?.toString() ?? '',
      image: ServiceImageResolver.resolve(sName, rawImg),
      visitingCharge: (json['visitingCharge'] as num?)?.toDouble() ?? 199.0,
      additionalCharges: parsedCharges,
      bookNowEnabled: parseBool(
        json['bookNowEnabled'] ?? json['bookNow'] ?? json['isInstant'],
        defaultValue: true,
      ),
      getQuoteEnabled: parseBool(
        json['getQuoteEnabled'] ?? json['getQuote'] ?? json['isQuotable'],
        defaultValue: true,
      ),
      isActive: parseBool(json['isActive'] ?? json['active'], defaultValue: true),
      defaultNotes: json['defaultNotes']?.toString() ?? '',
      checklist: (json['checklist'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      requiredFields: actualQuestions,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'titleHi': titleHi,
      'desc': desc,
      'image': image,
      'visitingCharge': visitingCharge,
      'additionalCharges': additionalCharges.map((e) => e.toJson()).toList(),
      'bookNowEnabled': bookNowEnabled,
      'getQuoteEnabled': getQuoteEnabled,
      'isActive': isActive,
      'checklist': checklist,
      'requiredFields': requiredFields,
    };
  }
}

class ServiceCategory {
  final String id;
  final String? code;
  final String title;
  final String shortTitle;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color bg;
  final double rating;
  final String? imageUrl;
  final String? iconImage;
  final List<SubService> subcategories;

  const ServiceCategory({
    required this.id,
    this.code,
    required this.title,
    required this.shortTitle,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.bg,
    this.rating = 4.8,
    this.imageUrl,
    this.iconImage,
    required this.subcategories,
  });

  factory ServiceCategory.fromJson(Map<String, dynamic> json) {
    final rawSubs = json['subServices'] ?? json['subcategories'];
    final cTitle = json['name']?.toString() ?? json['title']?.toString() ?? '';
    final img = json['imageUrl']?.toString() ?? json['iconImage']?.toString() ?? json['icon']?.toString();
    final resolvedImg = ServiceImageResolver.resolve(cTitle, img);
    return ServiceCategory(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString(),
      title: cTitle,
      shortTitle: json['name']?.toString() ?? json['shortTitle']?.toString() ?? '',
      subtitle: json['de']?.toString() ?? json['desc']?.toString() ?? json['description']?.toString() ?? '',
      icon: Icons.grid_view_rounded,
      color: const Color(0xFF1864E8),
      bg: const Color(0xFFEBF2FE),
      rating: (json['rating'] as num?)?.toDouble() ?? 4.8,
      imageUrl: resolvedImg,
      iconImage: resolvedImg,
      subcategories: (rawSubs as List<dynamic>?)
              ?.map((e) => SubService.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class ServiceItem {
  final String id;
  final String? code;
  final String name;
  final String shortDescription;
  final double startingPrice;
  final double rating;
  final String unit;
  final String imageUrl;
  final List<String> includedPoints;
  final List<SubService> subServices;

  const ServiceItem({
    required this.id,
    this.code,
    required this.name,
    required this.shortDescription,
    required this.startingPrice,
    this.rating = 0,
    this.unit = '',
    required this.imageUrl,
    this.includedPoints = const [],
    this.subServices = const [],
  });

  String get effectiveImageUrl => ServiceImageResolver.resolve(name, imageUrl);

  factory ServiceItem.fromJson(Map<String, dynamic> json) {
    final rawSubs = json['subServices'] as List<dynamic>?;
    final List<SubService> parsedSubs = rawSubs != null
        ? rawSubs.map((e) => SubService.fromJson(e as Map<String, dynamic>)).toList()
        : [];

    final sName = json['name']?.toString() ?? '';
    final rawImg = json['iconImage']?.toString() ??
        json['imageUrl']?.toString() ??
        json['icon']?.toString() ??
        '';

    return ServiceItem(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString(),
      name: sName,
      shortDescription: json['shortDescription']?.toString() ??
          json['desc']?.toString() ??
          json['description']?.toString() ??
          '',
      startingPrice: (json['startingPrice'] as num?)?.toDouble() ??
          (json['price'] as num?)?.toDouble() ??
          (parsedSubs.isNotEmpty ? parsedSubs.first.visitingCharge : 0.0),
      rating: (json['rating'] as num?)?.toDouble() ?? 0,
      unit: json['unit']?.toString() ?? '',
      imageUrl: ServiceImageResolver.resolve(sName, rawImg),
      includedPoints: (json['includedPoints'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      subServices: parsedSubs,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'shortDescription': shortDescription,
      'startingPrice': startingPrice,
      'rating': rating,
      'unit': unit,
      'imageUrl': imageUrl,
      'includedPoints': includedPoints,
      'subServices': subServices.map((e) => e.toJson()).toList(),
    };
  }
}

/// Central high-definition photo resolver for all home & enterprise services
class ServiceImageResolver {
  static const Map<String, String> _keywordToImage = {
    // AC & Cooling
    'ac repair': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',
    'air conditioner': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',
    'hvac': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',
    'cooling': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',
    'ac ': 'https://images.unsplash.com/photo-1621905251189-08b45d6a269e?auto=format&fit=crop&w=600&q=80',

    // Plumbing & Water Works
    'plumb': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
    'leak': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
    'pipe': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
    'tap': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
    'drain': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',
    'sewer': 'https://images.unsplash.com/photo-1584622650111-993a426fbf0a?auto=format&fit=crop&w=600&q=80',

    // Electrical & Wiring
    'electr': 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?auto=format&fit=crop&w=600&q=80',
    'switch': 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?auto=format&fit=crop&w=600&q=80',
    'wir': 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?auto=format&fit=crop&w=600&q=80',
    'mcb': 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?auto=format&fit=crop&w=600&q=80',
    'fan': 'https://images.unsplash.com/photo-1621905252507-b35492cc74b4?auto=format&fit=crop&w=600&q=80',

    // Deep Cleaning & Sanitation
    'clean': 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
    'wash': 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
    'sofa': 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',
    'carpet': 'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80',

    // Painting & Wall Renovation
    'paint': 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=600&q=80',
    'putty': 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=600&q=80',
    'color': 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=600&q=80',
    'whitewash': 'https://images.unsplash.com/photo-1562259949-e8e7689d7828?auto=format&fit=crop&w=600&q=80',

    // Packers & Movers
    'packer': 'https://images.unsplash.com/photo-1600518464441-9154a4dea21b?auto=format&fit=crop&w=600&q=80',
    'mover': 'https://images.unsplash.com/photo-1600518464441-9154a4dea21b?auto=format&fit=crop&w=600&q=80',
    'shift': 'https://images.unsplash.com/photo-1600518464441-9154a4dea21b?auto=format&fit=crop&w=600&q=80',
    'relocat': 'https://images.unsplash.com/photo-1600518464441-9154a4dea21b?auto=format&fit=crop&w=600&q=80',

    // Pest Control
    'pest': 'https://images.unsplash.com/photo-1584820927498-cfe5211fd8bf?auto=format&fit=crop&w=600&q=80',
    'termite': 'https://images.unsplash.com/photo-1584820927498-cfe5211fd8bf?auto=format&fit=crop&w=600&q=80',
    'cockroach': 'https://images.unsplash.com/photo-1584820927498-cfe5211fd8bf?auto=format&fit=crop&w=600&q=80',
    'fumigat': 'https://images.unsplash.com/photo-1584820927498-cfe5211fd8bf?auto=format&fit=crop&w=600&q=80',
    'disinfect': 'https://images.unsplash.com/photo-1584820927498-cfe5211fd8bf?auto=format&fit=crop&w=600&q=80',

    // Carpentry & Furniture
    'carpent': 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=600&q=80',
    'wood': 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=600&q=80',
    'furnitur': 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=600&q=80',
    'door': 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=600&q=80',
    'cupboard': 'https://images.unsplash.com/photo-1538688525198-9b88f6f53126?auto=format&fit=crop&w=600&q=80',

    // Waterproofing
    'waterproof': 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',
    'damp': 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',
    'seep': 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',

    // Construction & Civil Works
    'rcc': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'slab': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'beam': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'column': 'https://images.unsplash.com/photo-1503387762-592deb58ef4e?auto=format&fit=crop&w=600&q=80',
    'retrofitting': 'https://images.unsplash.com/photo-1503387762-592deb58ef4e?auto=format&fit=crop&w=600&q=80',
    'plinth': 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?auto=format&fit=crop&w=600&q=80',
    'boundary': 'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?auto=format&fit=crop&w=600&q=80',
    'cutting': 'https://images.unsplash.com/photo-1504307651254-35680f356dfd?auto=format&fit=crop&w=600&q=80',
    'construct': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'civil': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'renovat': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'mason': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'builder': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',
    'building': 'https://images.unsplash.com/photo-1541888946425-d0fbb18615f7?auto=format&fit=crop&w=600&q=80',

    // Interior Design & Decor
    'interior': 'https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?auto=format&fit=crop&w=600&q=80',
    'decor': 'https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?auto=format&fit=crop&w=600&q=80',
    'ceiling': 'https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?auto=format&fit=crop&w=600&q=80',

    // Modular Kitchen
    'kitchen': 'https://images.unsplash.com/photo-1556911220-e15b29be8c8f?auto=format&fit=crop&w=600&q=80',

    // Appliance Repair
    'appliance': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'fridge': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'refrigerat': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'washing': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'geyser': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'heater': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'microwave': 'https://images.unsplash.com/photo-1585338107529-13afc5f02586?auto=format&fit=crop&w=600&q=80',
    'tv': 'https://images.unsplash.com/photo-1593359677879-a4bb92f829d1?auto=format&fit=crop&w=600&q=80',

    // RO & Water Purifier
    'purifier': 'https://images.unsplash.com/photo-1548839140-29a749e1bc4e?auto=format&fit=crop&w=600&q=80',
    'ro ': 'https://images.unsplash.com/photo-1548839140-29a749e1bc4e?auto=format&fit=crop&w=600&q=80',

    // CCTV & Security
    'cctv': 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?auto=format&fit=crop&w=600&q=80',
    'camera': 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?auto=format&fit=crop&w=600&q=80',
    'secur': 'https://images.unsplash.com/photo-1557597774-9d273605dfa9?auto=format&fit=crop&w=600&q=80',

    // Solar & Energy
    'solar': 'https://images.unsplash.com/photo-1509391365360-2e959784a276?auto=format&fit=crop&w=600&q=80',
    'inverter': 'https://images.unsplash.com/photo-1509391365360-2e959784a276?auto=format&fit=crop&w=600&q=80',

    // Gardening & Outdoors
    'garden': 'https://images.unsplash.com/photo-1558904541-efa8c4a08931?auto=format&fit=crop&w=600&q=80',
    'landscap': 'https://images.unsplash.com/photo-1558904541-efa8c4a08931?auto=format&fit=crop&w=600&q=80',
    'lawn': 'https://images.unsplash.com/photo-1558904541-efa8c4a08931?auto=format&fit=crop&w=600&q=80',

    // Flooring & Tiles
    'floor': 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=600&q=80',
    'tile': 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=600&q=80',
    'marble': 'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?auto=format&fit=crop&w=600&q=80',

    // Welding & Metal Fabrication
    'weld': 'https://images.unsplash.com/photo-1504917599217-d4dc5ebe6122?auto=format&fit=crop&w=600&q=80',
    'fabricat': 'https://images.unsplash.com/photo-1504917599217-d4dc5ebe6122?auto=format&fit=crop&w=600&q=80',

    // Glass & Windows
    'glass': 'https://images.unsplash.com/photo-1513694203232-719a280e022f?auto=format&fit=crop&w=600&q=80',
    'aluminium': 'https://images.unsplash.com/photo-1513694203232-719a280e022f?auto=format&fit=crop&w=600&q=80',

    // Bathroom & Sanitary
    'bath': 'https://images.unsplash.com/photo-1620626011761-996317b8d101?auto=format&fit=crop&w=600&q=80',
    'sanitary': 'https://images.unsplash.com/photo-1620626011761-996317b8d101?auto=format&fit=crop&w=600&q=80',
  };

  static const String defaultImage =
      'https://images.unsplash.com/photo-1581578731548-c64695cc6952?auto=format&fit=crop&w=600&q=80';

  /// Resolves the URL to a crisp, high-resolution photo.
  static String resolve(String? name, [String? currentUrl]) {
    final cur = currentUrl?.trim() ?? '';
    // If it's already a high-res photo and not a low-res flaticon/placeholder/document
    if (cur.isNotEmpty &&
        (cur.startsWith('http://') || cur.startsWith('https://')) &&
        !cur.contains('cdn-icons-png') &&
        !cur.contains('flaticon') &&
        !cur.contains('default-service') &&
        !cur.contains('placeholder') &&
        !cur.contains('quotation') &&
        !cur.contains('proposal') &&
        !cur.contains('invoice') &&
        !cur.contains('document')) {
      return cur;
    }

    final query = (name ?? '').toLowerCase();
    for (final entry in _keywordToImage.entries) {
      if (query.contains(entry.key)) {
        return entry.value;
      }
    }
    return defaultImage;
  }
}
