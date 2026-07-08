/// 埋点事件名常量。
abstract final class AnalyticsEvents {
  // 登录漏斗
  static const String loginPageView = 'login_page_view';
  static const String otpSend = 'otp_send';
  static const String otpVerifySuccess = 'otp_verify_success';
  static const String registerComplete = 'register_complete';

  // 核心行为
  static const String memoryAdd = 'memory_add';
  static const String cityVisited = 'city_visited';
  static const String wishlistAdd = 'wishlist_add';
  static const String posterExport = 'poster_export';
  static const String posterShare = 'poster_share';

  // 地图
  static const String mapCityClick = 'map_city_click';
  static const String routeToggle = 'route_toggle';
}
