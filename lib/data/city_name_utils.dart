import 'package:latlong2/latlong.dart';

import '../models/travel_city.dart';
import 'city_display_aliases.dart';

const Set<String> _directControlledCityNames = <String>{
  '北京',
  '上海',
  '天津',
  '重庆',
  '香港',
  '澳门',
};

/// 判断是否为县级行政区名（县 / 旗 / 自治县 / 林区 / 综合实验区等）。
bool isCountyLevelAdminName(String name) {
  final String trimmed = name.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  if (RegExp(r'(自治县|林区|县|旗)$').hasMatch(trimmed)) {
    return true;
  }
  return trimmed.endsWith('综合实验区');
}

/// 判断是否为地级市热点名（过滤 POI、县、区等）。
bool isCityLevelAdminName(String name) {
  final String trimmed = name.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  for (final String city in _directControlledCityNames) {
    if (trimmed == city ||
        trimmed == '${city}市' ||
        trimmed.startsWith('$city')) {
      return true;
    }
  }
  if (trimmed.contains('香港') || trimmed.contains('澳门')) {
    return true;
  }
  if (RegExp(r'(县|区|省|镇|乡|街道|村|路|街|站|店|公司|学校|公园|广场|大学|医院|银行|酒店|餐厅|咖啡)$')
      .hasMatch(trimmed)) {
    return false;
  }
  if (RegExp(r'(市|地区|盟|自治州|特别行政区)$').hasMatch(trimmed)) {
    return true;
  }
  // 高德热点/逆地理常省略「市」：杭州、成都
  if (RegExp(r'^[\u4e00-\u9fff]{2,4}$').hasMatch(trimmed)) {
    return true;
  }
  return false;
}

bool isLatLngInChina(LatLng point) {
  return point.latitude >= 3.5 &&
      point.latitude <= 54.0 &&
      point.longitude >= 73.0 &&
      point.longitude <= 135.5;
}

/// 标准行政区划名（省/市/县/区等）。
bool isStandardAdminPlaceName(String name) {
  final String trimmed = name.trim();
  if (trimmed.isEmpty) {
    return false;
  }
  if (RegExp(r'(省|自治区|特别行政区)$').hasMatch(trimmed)) {
    return true;
  }
  if (RegExp(r'(自治县|林区|县|区|旗)$').hasMatch(trimmed)) {
    return true;
  }
  if (RegExp(r'(市|地区|盟|自治州)$').hasMatch(trimmed)) {
    return true;
  }
  return false;
}

/// 是否为「具体地点」记录（非标准地级市/县级行政区）。
bool isPlacePoiRecord(TravelCity city) {
  if (city.isPersisted) {
    return false;
  }
  // 地图行政区（有 adcode）按城市处理，避免「临汾」等短名被当成 POI。
  if (city.adcodePrefix != null && city.adcodePrefix!.trim().isNotEmpty) {
    return false;
  }
  return !isStandardAdminPlaceName(city.name);
}

/// 将 GeoJSON / 用户输入的地名规范为展示用短名（与热门池、图标映射一致）。
String normalizeCityDisplayName(String name) {
  final String trimmed = name.trim();
  if (trimmed.isEmpty) {
    return trimmed;
  }
  final String? alias = kCityDisplayAliases[trimmed];
  if (alias != null) {
    return alias;
  }
  return trimmed
      .replaceAll(RegExp(r'(市|地区|盟|特别行政区)$'), '')
      .replaceAll(RegExp(r'(县|林区)$'), '')
      .replaceAll(RegExp(r'(黎族自治县|黎族苗族自治县)$'), '');
}
