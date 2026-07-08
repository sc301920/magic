import 'city_display_aliases.dart';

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
