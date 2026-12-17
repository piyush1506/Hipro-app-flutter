import '../../../config/constants/app_constants.dart';

class SlideItem {
  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final String targetRoute;
  final String badgeText;
  final String section;
  final int order;
  final bool isActive;

  const SlideItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.targetRoute,
    this.badgeText = '',
    this.section = '',
    this.order = 0,
    this.isActive = true,
  });

  String get resolvedImageUrl {
    final trimmed = imageUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final origin = Uri.parse(AppConstants.baseUrl).origin;
    return trimmed.startsWith('/') ? '$origin$trimmed' : '$origin/$trimmed';
  }

  factory SlideItem.fromJson(Map<String, dynamic> json) {
    return SlideItem(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subtitle: (json['subtitle'] ?? '').toString(),
      imageUrl: (json['imageUrl'] ?? '').toString(),
      targetRoute:
          (json['targetRoute'] ?? json['route'] ?? '').toString(),
      badgeText: (json['badgeText'] ?? json['badge'] ?? '').toString(),
      section: (json['section'] ?? '').toString(),
      order: (json['order'] as num?)?.toInt() ?? 0,
      isActive: json['isActive'] == null ? true : (json['isActive'] == true),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'imageUrl': imageUrl,
      'targetRoute': targetRoute,
      'badgeText': badgeText,
      'section': section,
      'order': order,
      'isActive': isActive,
    };
  }
}
