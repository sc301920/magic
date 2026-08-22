import 'dart:async';
import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:webview_windows/webview_windows.dart';

/// Dart ↔ 高德 JS API WebView 通信桥。
class AmapWebBridge {
  WebviewController? _controller;
  bool _mapReady = false;
  LatLng? _pendingCenter;
  double? _pendingZoom;
  Map<String, dynamic>? _pendingScene;
  List<Map<String, dynamic>>? _lastPolylines;
  List<Map<String, dynamic>>? _lastPhotoMarkers;

  bool get isReady => _mapReady;

  void attach(WebviewController controller) {
    _controller = controller;
  }

  void detach() {
    _controller = null;
    _mapReady = false;
    _pendingCenter = null;
    _pendingZoom = null;
    _pendingScene = null;
    _lastPolylines = null;
    _lastPhotoMarkers = null;
  }

  void markReady() {
    _mapReady = true;
    unawaited(_flushPending());
  }

  Future<void> setCamera(LatLng center, double zoom) async {
    if (!_mapReady || _controller == null) {
      _pendingCenter = center;
      _pendingZoom = zoom;
      return;
    }
    final double lng = center.longitude;
    final double lat = center.latitude;
    try {
      await _controller!.executeScript(
        'try{window.__amapBridge&&window.__amapBridge.setCamera('
        '$lng,$lat,$zoom);}catch(e){}',
      );
    } catch (_) {
      await _postMessage(<String, dynamic>{
        'type': 'setCamera',
        'lng': lng,
        'lat': lat,
        'zoom': zoom,
      });
    }
  }

  Future<void> updateScene(Map<String, dynamic> payload) async {
    if (!_mapReady || _controller == null) {
      _pendingScene = payload;
      return;
    }
    await _postMessage(<String, dynamic>{
      'type': 'updateScene',
      'payload': payload,
    });
    // 不在此处回补折线：场景 payload 可能已含路线；
    // 空的 _lastPolylines 回补会把刚画上的线清掉。由 TravelMapView.onMapReady 再推动画帧。
  }

  /// 仅更新路线折线（动画帧用，避免整场景重建）。
  ///
  /// 使用 executeScript 直调 JS，比 postWebMessage 更可靠。
  Future<void> updatePolylines(List<Map<String, dynamic>> lines) async {
    _lastPolylines = lines;
    if (!_mapReady || _controller == null) {
      return;
    }
    await _applyPolylinesScript(lines);
  }

  Future<void> _applyPolylinesScript(List<Map<String, dynamic>> lines) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    final String json = jsonEncode(lines);
    try {
      await controller.executeScript(
        'try{window.__amapBridge&&window.__amapBridge.updatePolylines($json);}catch(e){}',
      );
    } catch (_) {
      // WebView 尚未可执行脚本时忽略，待下次推送
    }
  }

  /// 更新已点亮城市照片标记（原生 Marker，跟随地图不漂移）。
  Future<void> updatePhotoMarkers(List<Map<String, dynamic>> items) async {
    _lastPhotoMarkers = items;
    if (!_mapReady || _controller == null) {
      return;
    }
    await _applyPhotoMarkersScript(items);
  }

  Future<void> _applyPhotoMarkersScript(List<Map<String, dynamic>> items) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    final String json = jsonEncode(items);
    // 热重载后 WebView 可能仍是旧脚本：同步「下方卡片 + 水平居中锚点」。
    const String patch = r'''
(function(){
  var b = window.__amapBridge;
  if(!b || !window.AMap) return;
  if (!document.getElementById('pm-ins-theme')) {
    var style = document.createElement('style');
    style.id = 'pm-ins-theme';
    style.textContent =
      '.pm .card .btn{background:#E7C15A!important}' +
      '.pm .card .head{display:flex;align-items:flex-start;gap:8px}' +
      '.pm .card .name{flex:1;min-width:0}' +
      '.pm .card .close{flex:0 0 auto;width:22px;height:22px;border:0;border-radius:999px;background:#F2F2F2;color:#6C737A;font-size:15px;line-height:22px;padding:0;cursor:pointer}' +
      '.pm .card .meta{display:flex;align-items:center;gap:4px;overflow:hidden}' +
      '.pm .card .meta svg{flex:0 0 auto;width:14px;height:14px;fill:#757575}' +
      '.pm .card .meta span{min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}';
    document.head.appendChild(style);
  }
  b.iconClock = function(){
    return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 10.6 3.2 1.9-.8 1.3L11 13.2V7h2v5.6z"/></svg>';
  };
  b.iconPeople = function(){
    return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16 11c1.7 0 3-1.3 3-3s-1.3-3-3-3-3 1.3-3 3 1.3 3 3 3zM8 11c1.7 0 3-1.3 3-3S9.7 5 8 5 5 6.3 5 8s1.3 3 3 3zm0 2c-2.3 0-7 1.2-7 3.5V19h14v-2.5C15 14.2 10.3 13 8 13zm8 0c-.3 0-.6 0-1 .1 1.2.9 2 2 2 3.4V19h7v-2.5c0-2.3-4.7-3.5-8-3.5z"/></svg>';
  };
  b.buildPhotoMarkerHtml = function(item){
    var selected = !!item.selected;
    var size = selected ? 76 : 52;
    var img = item.imageUrl
      ? ('<img src="' + b.escapeHtml(item.imageUrl) + '" alt="" />')
      : '<div class="ph"></div>';
    var html = '<div class="pm' + (selected ? ' sel' : '') + '" data-id="' +
      b.escapeHtml(item.id) + '"' +
      (selected ? ' style="width:200px"' : '') +
      '><div class="thumb" style="width:' + size +
      'px;height:' + size + 'px;">' + img + '</div>';
    if (selected) {
      html += '<div class="card"><div class="head"><div class="name">' +
        b.escapeHtml(item.name || item.title || '') +
        '</div><button class="close" type="button" data-action="close" aria-label="关闭">×</button></div>';
      if (item.dateText) {
        html += '<div class="meta">' + b.iconClock() +
          '<span>' + b.escapeHtml(item.dateText) + '</span></div>';
      }
      if (item.hasTravelogue && item.companionsText) {
        html += '<div class="meta">' + b.iconPeople() +
          '<span>' + b.escapeHtml(item.companionsText) + '</span></div>';
      }
      html += '<button class="btn" type="button" data-action="view">' +
        b.escapeHtml(item.actionLabel || (item.hasTravelogue ? '查看游记' : '查看详情')) +
        '</button></div>';
    }
    html += '</div>';
    return html;
  };
  b.updatePhotoMarkers = function(items){
    if (!b.map || !window.AMap) return;
    b.lastPhotoMarkers = items || [];
    b.clearPhotoMarkers();
    (b.lastPhotoMarkers).forEach(function(item){
      if (!item || !item.position) return;
      var selected = !!item.selected;
      var size = selected ? 76 : 52;
      var content = b.buildPhotoMarkerHtml(item);
      // 选中时内容宽 200：锚点必须按 200 居中，否则卡片会偏到照片右侧。
      var offsetX = selected ? -100 : -(size / 2);
      var marker = new AMap.Marker({
        position: item.position,
        content: content,
        offset: new AMap.Pixel(offsetX, -size),
        zIndex: selected ? 300 : 200,
        extData: { id: item.id },
      });
      marker.on('click', function(event){
        b.suppressMapClick = true;
        setTimeout(function(){ b.suppressMapClick = false; }, 160);
        var target = event && event.originEvent && event.originEvent.target;
        var action = null;
        var el = target;
        while (el && !action) {
          if (el.getAttribute) {
            action = el.getAttribute('data-action');
          }
          el = el.parentElement;
        }
        if (action === 'view') {
          b.postToDart({ type: 'viewTravelogue', id: item.id });
          return;
        }
        if (action === 'close') {
          b.postToDart({ type: 'closeMarker', id: item.id });
          return;
        }
        b.postToDart({ type: 'markerTap', id: item.id });
      });
      b.map.add(marker);
      b.overlays.markers.push(marker);
    });
  };
})();
''';
    try {
      await controller.executeScript(
        'try{$patch'
        'window.__amapBridge&&window.__amapBridge.updatePhotoMarkers($json);'
        '}catch(e){}',
      );
    } catch (_) {
      // WebView 尚未可执行脚本时忽略
    }
  }

  Future<void> _flushPending() async {
    if (_pendingScene != null) {
      final Map<String, dynamic> scene = _pendingScene!;
      _pendingScene = null;
      await updateScene(scene);
    }
    if (_pendingCenter != null && _pendingZoom != null) {
      final LatLng center = _pendingCenter!;
      final double zoom = _pendingZoom!;
      _pendingCenter = null;
      _pendingZoom = null;
      await setCamera(center, zoom);
    }
    final List<Map<String, dynamic>>? lines = _lastPolylines;
    if (lines != null) {
      await _applyPolylinesScript(lines);
    }
    final List<Map<String, dynamic>>? markers = _lastPhotoMarkers;
    if (markers != null) {
      await _applyPhotoMarkersScript(markers);
    }
  }

  Future<void> _postMessage(Map<String, dynamic> message) async {
    final WebviewController? controller = _controller;
    if (controller == null) {
      return;
    }
    await controller.postWebMessage(jsonEncode(message));
  }
}
