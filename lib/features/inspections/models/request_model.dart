import '../../../config/constants/app_constants.dart';

enum RequestStatus {
  submitted,
  estimating,
  quoted,
  paid,
  inProgress,
  completed,
  cancelled,
}

class ServiceRequestModel {
  final String id;
  final String requestNumber;
  final String? serviceId;
  final String? subServiceId;
  final String categoryId;
  final String categoryName;
  final String subServiceName;
  final String issueDescription;
  final List<String> photos;
  final String propertyType; // House, Flat, Office
  final String address;
  final String propertySize;
  final String location;
  final String city;
  final double? latitude;
  final double? longitude;
  final String preferredDate;
  final String preferredTime;
  final String urgency;
  final RequestStatus status;
  final DateTime createdAt;
  final bool requiresSiteAudit;
  final String? technicianName;
  final String? technicianPhone;
  final String? technicianRole;
  final double? customerRating;
  final String? customerReview;
  final DateTime? ratedAt;

  ServiceRequestModel({
    required this.id,
    required this.requestNumber,
    this.serviceId,
    this.subServiceId,
    required this.categoryId,
    required this.categoryName,
    required this.subServiceName,
    required this.issueDescription,
    this.photos = const [],
    required this.propertyType,
    required this.address,
    this.propertySize = '',
    this.location = '',
    this.city = '',
    this.latitude,
    this.longitude,
    this.preferredDate = '',
    this.preferredTime = '',
    this.urgency = '',
    this.status = RequestStatus.submitted,
    required this.createdAt,
    this.requiresSiteAudit = false,
    this.technicianName,
    this.technicianPhone,
    this.technicianRole,
    this.customerRating,
    this.customerReview,
    this.ratedAt,
  });

  ServiceRequestModel copyWith({
    String? id,
    String? requestNumber,
    String? serviceId,
    String? subServiceId,
    String? categoryId,
    String? categoryName,
    String? subServiceName,
    String? issueDescription,
    List<String>? photos,
    String? propertyType,
    String? address,
    String? propertySize,
    String? location,
    String? city,
    double? latitude,
    double? longitude,
    String? preferredDate,
    String? preferredTime,
    String? urgency,
    RequestStatus? status,
    DateTime? createdAt,
    bool? requiresSiteAudit,
    String? technicianName,
    String? technicianPhone,
    String? technicianRole,
    double? customerRating,
    String? customerReview,
    DateTime? ratedAt,
  }) {
    return ServiceRequestModel(
      id: id ?? this.id,
      requestNumber: requestNumber ?? this.requestNumber,
      serviceId: serviceId ?? this.serviceId,
      subServiceId: subServiceId ?? this.subServiceId,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      subServiceName: subServiceName ?? this.subServiceName,
      issueDescription: issueDescription ?? this.issueDescription,
      photos: photos ?? this.photos,
      propertyType: propertyType ?? this.propertyType,
      address: address ?? this.address,
      propertySize: propertySize ?? this.propertySize,
      location: location ?? this.location,
      city: city ?? this.city,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      preferredDate: preferredDate ?? this.preferredDate,
      preferredTime: preferredTime ?? this.preferredTime,
      urgency: urgency ?? this.urgency,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      requiresSiteAudit: requiresSiteAudit ?? this.requiresSiteAudit,
      technicianName: technicianName ?? this.technicianName,
      technicianPhone: technicianPhone ?? this.technicianPhone,
      technicianRole: technicianRole ?? this.technicianRole,
      customerRating: customerRating ?? this.customerRating,
      customerReview: customerReview ?? this.customerReview,
      ratedAt: ratedAt ?? this.ratedAt,
    );
  }

  static String _resolveMediaUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final apiOrigin = AppConstants.baseUrl.replaceFirst(RegExp(r'/api/v\d+/?$'), '');
    if (trimmed.startsWith('/')) {
      return '$apiOrigin$trimmed';
    }
    if (trimmed.startsWith('http://localhost:') ||
        trimmed.startsWith('http://127.0.0.1:') ||
        trimmed.contains('hipro-app-8.onrender.com')) {
      final uri = Uri.tryParse(trimmed);
      if (uri != null) {
        return '$apiOrigin${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}';
      }
    }
    return trimmed;
  }

  factory ServiceRequestModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos = json['mediaUrl'] ?? json['photos'];
    final statusStr = (json['status'] ?? 'submitted').toString().toLowerCase();

    return ServiceRequestModel(
      id: json['id'] ?? '',
      requestNumber: json['requestNumber'] ?? '',
      serviceId: json['serviceId']?.toString(),
      subServiceId: json['subServiceId']?.toString(),
      categoryId: json['servicecode'] ?? json['categoryId'] ?? '',
      categoryName: json['servicecode'] ?? json['categoryName'] ?? '',
      subServiceName: json['subServiceCode'] ?? json['subServiceName'] ?? '',
      issueDescription: json['issueDescription'] ?? '',
      photos: rawPhotos is List
          ? rawPhotos
              .map((e) => _resolveMediaUrl(e.toString()))
              .where((u) => u.isNotEmpty)
              .toList()
          : [],
      propertyType: json['propertyType'] ?? '',
      address: json['addressline'] ?? json['address'] ?? json['location'] ?? '',
      propertySize: json['propertySize'] ?? '',
      location: json['location'] ?? json['addressline'] ?? '',
      city: (json['city'] ?? json['cityName'] ?? '').toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      preferredDate: json['preferredDate'] ?? '',
      preferredTime: json['preferredTime'] ?? '',
      urgency: json['urgency'] ?? '',
      technicianName: json['technicianName']?.toString(),
      technicianPhone: json['technicianPhone']?.toString(),
      technicianRole: json['technicianRole']?.toString(),
      customerRating: (json['customerRating'] as num?)?.toDouble(),
      customerReview: json['customerReview']?.toString(),
      ratedAt: json['ratedAt'] != null ? DateTime.tryParse(json['ratedAt'].toString()) : null,
      requiresSiteAudit: json['requiresSiteAudit'] == true ||
          json['siteAudit'] == true ||
          (json['auditStatus'] != null && json['auditStatus'] != 'none') ||
          (statusStr.contains('audit')),
      status: () {
        if (statusStr == 'accepted' || statusStr == 'approved' || statusStr == 'paid') {
          return RequestStatus.paid;
        }
        if (statusStr == 'inprogress' || statusStr == 'in_progress' || statusStr == 'active') {
          return RequestStatus.inProgress;
        }
        if (statusStr == 'completed' || statusStr == 'done' || statusStr == 'finished') {
          return RequestStatus.completed;
        }
        if (statusStr == 'cancelled' || statusStr == 'canceled' || statusStr == 'rejected') {
          return RequestStatus.cancelled;
        }
        if (statusStr == 'estimating' || statusStr == 'under_review' || statusStr == 'reviewing' || statusStr.contains('audit')) {
          return RequestStatus.estimating;
        }
        if (statusStr == 'quoted') {
          return RequestStatus.quoted;
        }
        return RequestStatus.values.firstWhere(
          (e) => e.name.toLowerCase() == statusStr,
          orElse: () => RequestStatus.submitted,
        );
      }(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }
}
