import 'city_icon_registry.g.dart';
import 'city_name_utils.dart';

/// 本地图标根路径：`assets/city_icons/{adcode}.jpg`。
const String kCityIconAssetDir = 'assets/city_icons';

/// 按展示名匹配本地城市图标；无文件则返回 `null`（不显示占位）。
String? cityIconAssetPathForName(String name) {
  final String normalized = normalizeCityDisplayName(name);
  if (normalized.isEmpty) {
    return null;
  }
  final String? adcode = kCityDisplayNameToAdcode[normalized];
  if (adcode == null || !kAvailableCityIconAdcodes.contains(adcode)) {
    return null;
  }
  return '$kCityIconAssetDir/$adcode.jpg';
}
