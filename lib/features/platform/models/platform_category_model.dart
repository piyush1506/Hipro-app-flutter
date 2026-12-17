import 'package:flutter/material.dart';

import '../../../config/constants/app_constants.dart';

class PlatformCategory {
  final String slug;
  final String name;
  final String subtitle;
  final String moduleType;
  final String tagline;
  final String themeColor;
  final String iconUrl;
  final String badge;
  final String feedEndpoint;
  final String searchEndpoint;

  const PlatformCategory({
    required this.slug,
    required this.name,
    required this.subtitle,
    required this.moduleType,
    this.tagline = '',
    this.themeColor = '#1864E8',
    this.iconUrl = '',
    this.badge = '',
    this.feedEndpoint = '',
    this.searchEndpoint = '',
  });

  /// Returns a resolved real photo URL for the category, preferring the backend
  /// `iconUrl` when present. Returns an empty string when no image is available
  /// (no hardcoded fallbacks — images come from the backend API only).
  String get effectiveImageUrl {
    var cur = iconUrl.trim();
    if (cur.toLowerCase() == 'null') cur = '';

    if (cur.isNotEmpty &&
        !cur.startsWith('http://') &&
        !cur.startsWith('https://') &&
        (cur.startsWith('/') || cur.startsWith('uploads/'))) {
      final origin = Uri.parse(AppConstants.baseUrl).origin;
      cur = cur.startsWith('/') ? '$origin$cur' : '$origin/$cur';
    }

    if (cur.isNotEmpty &&
        (cur.startsWith('http://') || cur.startsWith('https://')) &&
        !cur.contains('flaticon') &&
        !cur.contains('cdn-icons-png')) {
      return cur;
    }

    return '';
  }

  /// Parses [themeColor] hex into a [Color] with a safe fallback.
  Color parsedThemeColor({Color fallback = const Color(0xFF1864E8)}) {
    final clean = themeColor.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      final value = int.tryParse('FF$clean', radix: 16);
      if (value != null) return Color(value);
    } else if (clean.length == 8) {
      final value = int.tryParse(clean, radix: 16);
      if (value != null) return Color(value);
    }
    return fallback;
  }

  factory PlatformCategory.fromJson(Map<String, dynamic> json) {
    final rawImg = (json['imageUrl'] ?? json['iconUrl'])?.toString() ?? '';
    return PlatformCategory(
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      moduleType: json['moduleType']?.toString() ?? 'service_booking',
      tagline: json['tagline']?.toString() ?? '',
      themeColor: json['themeColor']?.toString() ?? '#1864E8',
      iconUrl: rawImg,
      badge: json['badge']?.toString() ?? '',
      feedEndpoint: json['feedEndpoint']?.toString() ?? '',
      searchEndpoint: json['searchEndpoint']?.toString() ?? '',
    );
  }
}
