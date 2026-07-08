import 'package:latlong2/latlong.dart';

import '../map/china_geo.dart';
import '../models/travel_city.dart';
import 'city_name_utils.dart';

/// 直辖市 / 特别行政区在 GeoJSON 中无独立 `city` 层，需单独映射。
const Map<String, String> kSpecialMainCityNames = <String, String>{
  '11': '北京',
  '12': '天津',
  '31': '上海',
  '50': '重庆',
  '81': '香港',
  '82': '澳门',
};

/// 热门列表最多展示数量。
const int kHotRecommendLimit = 20;

/// 热门列表优先展示（其余按名称排序）。
const List<String> kHotCityPriority = <String>[
  '杭州',
  '三亚',
  '青岛',
  '西安',
  '拉萨',
  '哈尔滨',
  '乌鲁木齐',
  '海口',
  '大理',
  '桂林',
  '敦煌',
  '张家界',
  '苏州',
  '丽江',
  '北海',
  '厦门',
  '成都',
  '重庆',
  '北京',
  '上海',
];

/// GeoJSON 中未单独成块、但常用的旅游点。
const List<TravelCity> kSupplementalHotCities = <TravelCity>[
  TravelCity(
    name: '敦煌',
    coordinate: LatLng(40.1421, 94.6619),
    days: 0,
    photos: 0,
    adcodePrefix: '6209',
  ),
];

bool isSpecialMunicipalityOrSarAdcode(String? adcode) {
  if (adcode == null || adcode.length < 2) {
    return false;
  }
  return kSpecialMainCityNames.containsKey(adcode.substring(0, 2));
}

String? adcodePrefixFromRegion(ChinaGeoRegion region) {
  final String? adcode = region.adcode;
  if (adcode == null || adcode.length < 4) {
    return null;
  }
  return adcode.substring(0, 4);
}

/// 从 `china.geojson` 解析结果构建热门候选城市（地级 + 直辖市 + 补充点）。
List<TravelCity> buildHotRecommendPool(List<ChinaGeoRegion> regions) {
  final Map<String, TravelCity> byName = <String, TravelCity>{};

  for (final TravelCity city in kSupplementalHotCities) {
    byName[city.name] = city;
  }

  final Map<String, ChinaGeoRegion> uniqueByAdcode = <String, ChinaGeoRegion>{};
  for (final ChinaGeoRegion region in regions) {
    final String? adcode = region.adcode;
    if (adcode == null || adcode.isEmpty) {
      continue;
    }
    uniqueByAdcode.putIfAbsent(adcode, () => region);
  }

  for (final ChinaGeoRegion region in uniqueByAdcode.values) {
    if (region.level != 'city' ||
        region.center == null ||
        region.name == null ||
        region.name!.isEmpty) {
      continue;
    }
    if (isSpecialMunicipalityOrSarAdcode(region.adcode)) {
      continue;
    }
    final String display = normalizeCityDisplayName(region.name!);
    if (display.isEmpty) {
      continue;
    }
    byName.putIfAbsent(
      display,
      () => TravelCity(
        name: display,
        coordinate: region.center!,
        days: 0,
        photos: 0,
        adcodePrefix: adcodePrefixFromRegion(region),
      ),
    );
  }

  for (final MapEntry<String, String> entry in kSpecialMainCityNames.entries) {
    ChinaGeoRegion? anchor;
    for (final ChinaGeoRegion region in uniqueByAdcode.values) {
      final String? adcode = region.adcode;
      if (region.center == null ||
          adcode == null ||
          adcode.length < 2 ||
          adcode.substring(0, 2) != entry.key) {
        continue;
      }
      anchor = region;
      break;
    }
    if (anchor?.center == null) {
      continue;
    }
    byName.putIfAbsent(
      entry.value,
      () => TravelCity(
        name: entry.value,
        coordinate: anchor!.center!,
        days: 0,
        photos: 0,
        adcodePrefix: entry.key,
      ),
    );
  }

  final List<TravelCity> cities = byName.values.toList();
  int priorityIndex(String name) {
    final int index = kHotCityPriority.indexOf(name);
    return index < 0 ? kHotCityPriority.length : index;
  }

  cities.sort((TravelCity a, TravelCity b) {
    final int cmp = priorityIndex(a.name).compareTo(priorityIndex(b.name));
    if (cmp != 0) {
      return cmp;
    }
    return a.name.compareTo(b.name);
  });
  if (cities.length > kHotRecommendLimit) {
    return cities.sublist(0, kHotRecommendLimit);
  }
  return cities;
}
