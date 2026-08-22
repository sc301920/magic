import 'package:latlong2/latlong.dart';

/// 地图/详情页使用的城市（可与 `/v1/locations` 同步）。
class TravelCity {
  const TravelCity({
    this.id,
    required this.name,
    required this.coordinate,
    required this.days,
    required this.photos,
    this.status = 'visited',
    this.adcodePrefix,
    this.visitStartDate,
    this.visitEndDate,
    this.thought,
    this.companions = const <String>[],
    this.photoItems = const <LocationPhoto>[],
  });

  final String? id;
  final String name;
  final LatLng coordinate;
  final int days;
  final int photos;
  final String status;
  final String? adcodePrefix;
  final DateTime? visitStartDate;
  final DateTime? visitEndDate;
  final String? thought;
  final List<String> companions;
  final List<LocationPhoto> photoItems;

  bool get isPersisted => id != null && id!.isNotEmpty;
  bool get isVisited => status == 'visited';
  bool get isWishlist => status == 'wishlist';
  bool get hasTravelogue => isPersisted && isVisited;

  static final List<TravelCity> demoVisited = <TravelCity>[
    TravelCity(
      name: '北京',
      coordinate: LatLng(39.9042, 116.4074),
      days: 6,
      photos: 28,
      adcodePrefix: '11',
      visitStartDate: DateTime(2025, 10, 1),
      visitEndDate: DateTime(2025, 10, 6),
      thought: '故宫的秋，一年中最美的时节。',
      companions: const <String>['小明', '小红'],
    ),
    TravelCity(
      name: '成都',
      coordinate: LatLng(30.5728, 104.0668),
      days: 5,
      photos: 21,
      adcodePrefix: '5101',
      visitStartDate: DateTime(2025, 5, 12),
      visitEndDate: DateTime(2025, 5, 16),
      thought: '慢下来的成都，最懂生活。',
      companions: const <String>['小陈', '阿杰'],
    ),
    TravelCity(
      name: '重庆',
      coordinate: LatLng(29.5630, 106.5516),
      days: 4,
      photos: 16,
      adcodePrefix: '50',
      visitStartDate: DateTime(2024, 8, 3),
      visitEndDate: DateTime(2024, 8, 6),
      thought: '山城夜景，百看不厌。',
      companions: const <String>['阿杰'],
    ),
    TravelCity(
      name: '厦门',
      coordinate: LatLng(24.4798, 118.0894),
      days: 3,
      photos: 14,
      adcodePrefix: '3502',
      visitStartDate: DateTime(2024, 3, 20),
      visitEndDate: DateTime(2024, 3, 22),
      thought: '鼓浪屿的风，带着咸咸的海味。',
      companions: const <String>['小陈'],
    ),
  ];

  factory TravelCity.fromSummary(Map<String, dynamic> json) {
    final List<dynamic> rawCompanions =
        json['companions'] as List<dynamic>? ?? <dynamic>[];
    final String? coverPhotoUrl = json['coverPhotoUrl']?.toString();
    final List<LocationPhoto> photoItems = <LocationPhoto>[];
    if (coverPhotoUrl != null && coverPhotoUrl.isNotEmpty) {
      photoItems.add(
        LocationPhoto(
          id: 'cover-${json['id']}',
          url: coverPhotoUrl,
          isCover: true,
        ),
      );
    }
    return TravelCity(
      id: json['id']?.toString(),
      name: json['name']?.toString() ?? '',
      coordinate: LatLng(
        _asDouble(json['latitude']),
        _asDouble(json['longitude']),
      ),
      days: json['visitDays'] as int? ?? 0,
      photos: json['photoCount'] as int? ?? 0,
      status: json['status']?.toString() ?? 'visited',
      adcodePrefix: json['adcodePrefix']?.toString(),
      visitStartDate: _parseDate(json['visitStartDate']),
      visitEndDate: _parseDate(json['visitEndDate']),
      thought: json['thought']?.toString(),
      companions: rawCompanions.map((dynamic e) => e.toString()).toList(),
      photoItems: photoItems,
    );
  }

  factory TravelCity.fromDetail(Map<String, dynamic> json) {
    final List<dynamic> rawCompanions =
        json['companions'] as List<dynamic>? ?? <dynamic>[];
    final List<dynamic> rawPhotos =
        json['photos'] as List<dynamic>? ?? <dynamic>[];
    return TravelCity(
      id: json['id']?.toString(),
      name: json['name']?.toString() ?? '',
      coordinate: LatLng(
        _asDouble(json['latitude']),
        _asDouble(json['longitude']),
      ),
      days: json['visitDays'] as int? ?? 0,
      photos: json['photoCount'] as int? ?? 0,
      status: json['status']?.toString() ?? 'visited',
      adcodePrefix: json['adcodePrefix']?.toString(),
      visitStartDate: _parseDate(json['visitStartDate']),
      visitEndDate: _parseDate(json['visitEndDate']),
      thought: json['thought']?.toString(),
      companions: rawCompanions.map((dynamic e) => e.toString()).toList(),
      photoItems: rawPhotos
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              LocationPhoto.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toCreateBody({required String status}) {
    return <String, dynamic>{
      'name': name,
      'latitude': coordinate.latitude,
      'longitude': coordinate.longitude,
      'status': status,
      if (adcodePrefix != null && adcodePrefix!.isNotEmpty)
        'adcodePrefix': adcodePrefix,
      if (visitStartDate != null) 'visitStartDate': _formatDate(visitStartDate!),
      if (visitEndDate != null) 'visitEndDate': _formatDate(visitEndDate!),
      if (thought != null && thought!.isNotEmpty) 'thought': thought,
      if (companions.isNotEmpty) 'companions': companions,
    };
  }

  Map<String, dynamic> toUpdateBody({
    DateTime? visitStartDate,
    DateTime? visitEndDate,
    String? thought,
    List<String>? companions,
    String? status,
  }) {
    return <String, dynamic>{
      if (visitStartDate != null)
        'visitStartDate': _formatDate(visitStartDate),
      if (visitEndDate != null) 'visitEndDate': _formatDate(visitEndDate),
      if (thought != null) 'thought': thought,
      if (companions != null) 'companions': companions,
      if (status != null) 'status': status,
    };
  }

  TravelCity copyWith({
    String? id,
    String? name,
    LatLng? coordinate,
    int? days,
    int? photos,
    String? status,
    String? adcodePrefix,
    DateTime? visitStartDate,
    DateTime? visitEndDate,
    String? thought,
    List<String>? companions,
    List<LocationPhoto>? photoItems,
  }) {
    return TravelCity(
      id: id ?? this.id,
      name: name ?? this.name,
      coordinate: coordinate ?? this.coordinate,
      days: days ?? this.days,
      photos: photos ?? this.photos,
      status: status ?? this.status,
      adcodePrefix: adcodePrefix ?? this.adcodePrefix,
      visitStartDate: visitStartDate ?? this.visitStartDate,
      visitEndDate: visitEndDate ?? this.visitEndDate,
      thought: thought ?? this.thought,
      companions: companions ?? this.companions,
      photoItems: photoItems ?? this.photoItems,
    );
  }

  static double _asDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) {
      return null;
    }
    final String s = value.toString();
    if (s.isEmpty) {
      return null;
    }
    return DateTime.tryParse(s);
  }

  static String _formatDate(DateTime date) {
    final DateTime d = DateTime(date.year, date.month, date.day);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }
}

class LocationPhoto {
  const LocationPhoto({
    required this.id,
    required this.url,
    this.mimeType,
    this.fileSizeBytes,
    this.width,
    this.height,
    this.sortOrder = 0,
    this.isCover = false,
    this.moderationStatus = 'PASS',
    this.moderationReason,
    this.moderationRiskLevel,
  });

  final String id;
  final String url;
  final String? mimeType;
  final int? fileSizeBytes;
  final int? width;
  final int? height;
  final int sortOrder;
  final bool isCover;
  /// PASS | PENDING | BLOCK
  final String moderationStatus;
  final String? moderationReason;
  /// none | low | medium | high
  final String? moderationRiskLevel;

  bool get isPass => moderationStatus == 'PASS';
  bool get isPending => moderationStatus == 'PENDING';
  bool get isBlocked => moderationStatus == 'BLOCK';

  factory LocationPhoto.fromJson(Map<String, dynamic> json) {
    return LocationPhoto(
      id: json['id']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      mimeType: json['mimeType']?.toString(),
      fileSizeBytes: json['fileSizeBytes'] as int?,
      width: json['width'] as int?,
      height: json['height'] as int?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      isCover: json['isCover'] == true,
      moderationStatus: json['moderationStatus']?.toString() ?? 'PASS',
      moderationReason: json['moderationReason']?.toString(),
      moderationRiskLevel: json['moderationRiskLevel']?.toString(),
    );
  }
}
