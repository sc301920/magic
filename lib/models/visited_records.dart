import 'travel_city.dart';

/// 城市记录分页结果。
class PagedLocations {
  const PagedLocations({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.hasMore,
  });

  final List<TravelCity> items;
  final int page;
  final int size;
  final int total;
  final bool hasMore;

  factory PagedLocations.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw =
        json['items'] as List<dynamic>? ?? <dynamic>[];
    return PagedLocations(
      items: raw
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              TravelCity.fromSummary(Map<String, dynamic>.from(e)))
          .toList(),
      page: json['page'] as int? ?? 0,
      size: json['size'] as int? ?? 20,
      total: (json['total'] as num?)?.toInt() ?? raw.length,
      hasMore: json['hasMore'] as bool? ?? false,
    );
  }
}

class VisitedYearBreakdown {
  const VisitedYearBreakdown({
    required this.year,
    required this.cityCount,
    required this.photoCount,
  });

  final int year;
  final int cityCount;
  final int photoCount;

  factory VisitedYearBreakdown.fromJson(Map<String, dynamic> json) {
    return VisitedYearBreakdown(
      year: json['year'] as int? ?? 0,
      cityCount: json['cityCount'] as int? ?? 0,
      photoCount: json['photoCount'] as int? ?? 0,
    );
  }
}

/// 去过的城市总览统计。
class VisitedOverview {
  const VisitedOverview({
    required this.cityCount,
    required this.photoCount,
    required this.totalVisitDays,
    required this.byYear,
  });

  final int cityCount;
  final int photoCount;
  final int totalVisitDays;
  final List<VisitedYearBreakdown> byYear;

  factory VisitedOverview.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawYears =
        json['byYear'] as List<dynamic>? ?? <dynamic>[];
    return VisitedOverview(
      cityCount: json['cityCount'] as int? ?? 0,
      photoCount: json['photoCount'] as int? ?? 0,
      totalVisitDays: json['totalVisitDays'] as int? ?? 0,
      byYear: rawYears
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              VisitedYearBreakdown.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  static VisitedOverview fromCities(List<TravelCity> cities) {
    final Map<int, VisitedYearBreakdown> yearMap = <int, VisitedYearBreakdown>{};
    int photoTotal = 0;
    int daysTotal = 0;
    for (final TravelCity city in cities) {
      photoTotal += city.photos;
      daysTotal += city.days;
      final int year = city.visitStartDate?.year ?? DateTime.now().year;
      final VisitedYearBreakdown? prev = yearMap[year];
      yearMap[year] = VisitedYearBreakdown(
        year: year,
        cityCount: (prev?.cityCount ?? 0) + 1,
        photoCount: (prev?.photoCount ?? 0) + city.photos,
      );
    }
    final List<VisitedYearBreakdown> byYear = yearMap.values.toList()
      ..sort((VisitedYearBreakdown a, VisitedYearBreakdown b) =>
          b.year.compareTo(a.year));
    return VisitedOverview(
      cityCount: cities.length,
      photoCount: photoTotal,
      totalVisitDays: daysTotal,
      byYear: byYear,
    );
  }
}
