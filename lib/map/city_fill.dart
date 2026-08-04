import '../data/city_icon_registry.g.dart';
import '../data/city_name_utils.dart';
import '../data/hot_city_pool.dart';
import '../models/travel_city.dart';
import 'china_geo.dart';

/// 已点亮城市填色（半透明；无描边，避免直辖市各区碎成一块一块）。
const String kLitCityFillColor = '#FF9800';
const double kLitCityFillOpacity = 0.34;
const String kLitCityStrokeColor = '#EF6C00';
/// 填色块不画边界线，多区/多环拼接后视觉上是一整块。
const double kLitCityStrokeWeight = 0;

/// 从已访问城市解析出用于填色匹配的 adcode 集合。
///
/// 同时收录完整 6 位码与前缀（如 `5101` / `510100`、`11` / `110000`），
/// 以便匹配 DistrictLayer 与 GeoJSON 中的省级/市级/区级编码。
Set<String> litAdcodesFromVisitedCities(Iterable<TravelCity> cities) {
  final Set<String> output = <String>{};
  for (final TravelCity city in cities) {
    final String display = normalizeCityDisplayName(city.name);
    final String? fromName = kCityDisplayNameToAdcode[display];
    if (fromName != null && fromName.isNotEmpty) {
      output.add(fromName);
    }
    final String? prefix = city.adcodePrefix?.trim();
    if (prefix == null || prefix.isEmpty) {
      continue;
    }
    output.add(prefix);
    if (prefix.length == 2) {
      output.add('${prefix}0000');
    } else if (prefix.length == 4) {
      output.add('${prefix}00');
    }
    // 6 位县级码不扩散到地级市，避免只去过某县却点亮整市
  }
  return output;
}

/// 判断行政区 adcode 是否应被点亮。
bool adcodeIsLit(String? adcode, Set<String> litAdcodes) {
  if (adcode == null || adcode.isEmpty || litAdcodes.isEmpty) {
    return false;
  }
  if (litAdcodes.contains(adcode)) {
    return true;
  }
  for (final String key in litAdcodes) {
    if (key.isEmpty) {
      continue;
    }
    if (adcode.startsWith(key) || key.startsWith(adcode)) {
      return true;
    }
  }
  return false;
}

/// 从 GeoJSON 中取出需要填色的多边形。
///
/// - 普通地级市：只用 `city` 面
/// - 直辖市/特别行政区：GeoJSON 只有 `district`，用其下全部区面拼成整市
///   （渲染时不加描边，避免出现区内碎块线）
List<ChinaGeoRegion> litCityPolygons({
  required List<ChinaGeoRegion> all,
  required Set<String> litAdcodes,
}) {
  if (litAdcodes.isEmpty) {
    return const <ChinaGeoRegion>[];
  }

  final Set<String> litMunicipalityPrefixes = <String>{};
  for (final String code in litAdcodes) {
    if (code.length < 2) {
      continue;
    }
    final String prefix = code.substring(0, 2);
    if (kSpecialMainCityNames.containsKey(prefix)) {
      litMunicipalityPrefixes.add(prefix);
    }
  }

  return all
      .where((ChinaGeoRegion region) {
        if (region.points.length < 3 || region.adcode == null) {
          return false;
        }
        final String adcode = region.adcode!;
        final String prefix = adcode.length >= 2 ? adcode.substring(0, 2) : '';

        if (litMunicipalityPrefixes.contains(prefix)) {
          return region.level == 'district';
        }
        if (region.level == 'city') {
          return adcodeIsLit(adcode, litAdcodes);
        }
        // 点亮到县：仅精确匹配该区县面
        if (region.level == 'district') {
          return litAdcodes.contains(adcode);
        }
        return false;
      })
      .toList(growable: false);
}
