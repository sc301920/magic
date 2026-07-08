/// 地图合规配置：审图号与底图数据源切换。
abstract final class MapConfig {
  /// 审图号文案（生产环境请替换为自然资源部核准号）。
  static const String approvalNumber =
      String.fromEnvironment('MAP_APPROVAL_NUMBER', defaultValue: 'GS(2024)0000号（示例）');

  /// `geojson` = 本地 china.geojson；`tianditu` = 天地图瓦片（需配置 key）。
  static const String baseMapSource =
      String.fromEnvironment('MAP_BASE_SOURCE', defaultValue: 'geojson');

  static const String tiandituApiKey =
      String.fromEnvironment('TIANDITU_API_KEY', defaultValue: '');

  static bool get useComplianceTiles =>
      baseMapSource == 'tianditu' && tiandituApiKey.isNotEmpty;

  static String? get tiandituTileUrl {
    if (!useComplianceTiles) {
      return null;
    }
    return 'https://t0.tianditu.gov.cn/vec_w/wmts?SERVICE=WMTS&REQUEST=GetTile&VERSION=1.0.0&LAYER=vec&STYLE=default&TILEMATRIXSET=w&FORMAT=tiles&TILEMATRIX={z}&TILEROW={y}&TILECOL={x}&tk=$tiandituApiKey';
  }
}
