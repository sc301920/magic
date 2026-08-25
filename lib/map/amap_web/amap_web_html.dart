/// 高德 JS API 2.0 页面（WebView2 内嵌）。
abstract final class AmapWebHtml {
  static String build({
    required String webKey,
    required String securityCode,
    required double centerLat,
    required double centerLng,
    required double zoom,
    required double minZoom,
    required double maxZoom,
  }) {
    final String escapedKey = _escapeJs(webKey);
    final String escapedSecurity = _escapeJs(securityCode);

    return '''
<!DOCTYPE html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8" />
  <!-- iOS WKWebView：禁止整页 pinch，否则会与地图缩放抢手势，出现「放大缩小闪缩」 -->
  <meta name="viewport" content="width=device-width, initial-scale=1, maximum-scale=1, minimum-scale=1, user-scalable=no, viewport-fit=cover" />
  <style>
    html, body, #container {
      margin: 0; padding: 0; width: 100%; height: 100%; overflow: hidden;
      background: #e8eef3;
      touch-action: none;
      overscroll-behavior: none;
      -webkit-text-size-adjust: 100%;
      -webkit-touch-callout: none;
      -webkit-user-select: none;
      user-select: none;
    }
    .pm {
      display: flex;
      flex-direction: column;
      align-items: center;
      pointer-events: auto;
      user-select: none;
      -webkit-user-select: none;
      box-sizing: border-box;
    }
    .pm.sel {
      width: 200px;
    }
    .pm .thumb {
      box-sizing: border-box;
      border: 3px solid #fff;
      border-radius: 14px;
      overflow: hidden;
      background: #e8eef3;
      box-shadow: 0 6px 14px rgba(0,0,0,0.16);
    }
    .pm.sel .thumb {
      border-width: 3.5px;
      border-radius: 16px;
      box-shadow: 0 8px 18px rgba(0,0,0,0.22);
    }
    .pm .thumb img {
      width: 100%;
      height: 100%;
      object-fit: cover;
      display: block;
    }
    .pm .thumb .ph {
      width: 100%;
      height: 100%;
      background: #e8eef3;
    }
    .pm .card {
      margin-top: 8px;
      width: 200px;
      padding: 12px 14px;
      background: #fff;
      border-radius: 16px;
      box-shadow: 0 8px 20px rgba(0,0,0,0.12);
      color: #1a1a1a;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
    }
    .pm .card .name {
      flex: 1;
      min-width: 0;
      font-size: 16px;
      font-weight: 800;
      line-height: 1.2;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }
    .pm .card .head {
      display: flex;
      align-items: flex-start;
      gap: 8px;
    }
    .pm .card .close {
      flex: 0 0 auto;
      width: 22px;
      height: 22px;
      border: 0;
      border-radius: 999px;
      background: #F2F2F2;
      color: #6C737A;
      font-size: 15px;
      line-height: 22px;
      padding: 0;
      cursor: pointer;
    }
    .pm .card .meta {
      margin-top: 6px;
      font-size: 12px;
      color: #616161;
      display: flex;
      align-items: center;
      gap: 4px;
      white-space: nowrap;
      overflow: hidden;
    }
    .pm .card .meta svg {
      flex: 0 0 auto;
      width: 14px;
      height: 14px;
      fill: #757575;
    }
    .pm .card .meta span {
      min-width: 0;
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }
    .pm .card .btn {
      margin-top: 10px;
      width: 100%;
      height: 36px;
      border: 0;
      border-radius: 10px;
      background: #4FAF76;
      color: #fff;
      font-size: 13px;
      font-weight: 700;
      cursor: pointer;
    }
  </style>
  <script>
    window._AMapSecurityConfig = { securityJsCode: "$escapedSecurity" };
  </script>
  <script>
    window.__amapLoadError = function (msg) {
      try {
        var el = document.getElementById('container');
        if (el) {
          el.innerHTML = '<div style="padding:24px;font:14px/1.5 -apple-system,sans-serif;color:#333;background:#fff3e0">'
            + String(msg || '地图脚本加载失败') + '</div>';
        }
      } catch (e) {}
      try {
        if (window.__amapBridge && window.__amapBridge.postToDart) {
          window.__amapBridge.postToDart({ type: 'error', message: String(msg || '地图脚本加载失败') });
        } else if (window.AmapDartChannel && window.AmapDartChannel.postMessage) {
          window.AmapDartChannel.postMessage(JSON.stringify({
            type: 'error',
            message: String(msg || '地图脚本加载失败')
          }));
        }
      } catch (e) {}
    };
  </script>
  <script
    src="https://webapi.amap.com/loader.js"
    onerror="window.__amapLoadError('无法下载高德 loader.js，请检查网络或 ATS')">
  </script>
</head>
<body>
  <div id="container"></div>
  <script>
    (function () {
      // 阻断 Safari/WKWebView 页面级双指缩放，只留给高德地图处理。
      try {
        document.addEventListener('gesturestart', function (e) { e.preventDefault(); }, { passive: false });
        document.addEventListener('gesturechange', function (e) { e.preventDefault(); }, { passive: false });
        document.addEventListener('gestureend', function (e) { e.preventDefault(); }, { passive: false });
      } catch (e) {}

      var MAP_STYLE = 'amap://styles/whitesmoke';
      var bridge = {
        map: null,
        applyMapStyle: function () {
          if (!this.map) return;
          try {
            this.map.setMapStyle(MAP_STYLE);
          } catch (e) {}
        },
        geocoder: null,
        overlays: { polygons: [], markers: [], polylines: [] },
        lastPhotoMarkers: [],
        suppressEvents: false,
        suppressMapClick: false,
        ready: false,

        postToDart: function (payload) {
          var raw = JSON.stringify(payload);
          try {
            if (window.chrome && window.chrome.webview) {
              window.chrome.webview.postMessage(raw);
              return;
            }
          } catch (e) {}
          try {
            if (window.AmapDartChannel && window.AmapDartChannel.postMessage) {
              window.AmapDartChannel.postMessage(raw);
              return;
            }
          } catch (e) {}
          // iOS 偶发 channel 尚未注入：短暂重试
          var tries = 0;
          var timer = setInterval(function () {
            tries += 1;
            try {
              if (window.AmapDartChannel && window.AmapDartChannel.postMessage) {
                clearInterval(timer);
                window.AmapDartChannel.postMessage(raw);
              } else if (tries >= 40) {
                clearInterval(timer);
              }
            } catch (e) {
              clearInterval(timer);
            }
          }, 100);
        },

        clearOverlays: function () {
          var self = this;
          ['polygons', 'markers', 'polylines'].forEach(function (kind) {
            self.overlays[kind].forEach(function (item) {
              self.map.remove(item);
            });
            self.overlays[kind] = [];
          });
        },

        clearPolylines: function () {
          var self = this;
          self.overlays.polylines.forEach(function (item) {
            self.map.remove(item);
          });
          self.overlays.polylines = [];
        },

        updatePolylines: function (lines) {
          if (!this.map || !window.AMap) return;
          this.clearPolylines();
          var self = this;
          (lines || []).forEach(function (line) {
            var path = line.path || [];
            if (path.length < 2) return;
            var polyline = new AMap.Polyline({
              path: path,
              strokeColor: line.strokeColor || '#1E88E5',
              strokeWeight: typeof line.strokeWeight === 'number' ? line.strokeWeight : 4,
              strokeOpacity: typeof line.strokeOpacity === 'number' ? line.strokeOpacity : 1,
              lineJoin: 'round',
              lineCap: 'round',
              showDir: !!line.showDir,
              zIndex: typeof line.zIndex === 'number' ? line.zIndex : 120,
            });
            self.map.add(polyline);
            self.overlays.polylines.push(polyline);
          });
        },

        clearPhotoMarkers: function () {
          var self = this;
          (this.overlays.markers || []).forEach(function (item) {
            self.map.remove(item);
          });
          this.overlays.markers = [];
        },

        escapeHtml: function (value) {
          return String(value == null ? '' : value)
            .replace(/&/g, '&amp;')
            .replace(/</g, '&lt;')
            .replace(/>/g, '&gt;')
            .replace(/"/g, '&quot;')
            .replace(/'/g, '&#39;');
        },

        iconClock: function () {
          return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm1 10.6 3.2 1.9-.8 1.3L11 13.2V7h2v5.6z"/></svg>';
        },

        iconPeople: function () {
          return '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M16 11c1.7 0 3-1.3 3-3s-1.3-3-3-3-3 1.3-3 3 1.3 3 3 3zM8 11c1.7 0 3-1.3 3-3S9.7 5 8 5 5 6.3 5 8s1.3 3 3 3zm0 2c-2.3 0-7 1.2-7 3.5V19h14v-2.5C15 14.2 10.3 13 8 13zm8 0c-.3 0-.6 0-1 .1 1.2.9 2 2 2 3.4V19h7v-2.5c0-2.3-4.7-3.5-8-3.5z"/></svg>';
        },

        buildPhotoMarkerHtml: function (item) {
          var selected = !!item.selected;
          var size = selected ? 76 : 52;
          var img = item.imageUrl
            ? '<img src="' + this.escapeHtml(item.imageUrl) + '" alt="" />'
            : '<div class="ph"></div>';
          var html = '<div class="pm' + (selected ? ' sel' : '') + '" data-id="' +
            this.escapeHtml(item.id) + '"' +
            (selected ? ' style="width:200px"' : '') + '>' +
            '<div class="thumb" style="width:' + size + 'px;height:' + size + 'px;">' +
            img + '</div>';
          if (selected) {
            html += '<div class="card">' +
              '<div class="head">' +
              '<div class="name">' + this.escapeHtml(item.name || item.title || '') + '</div>' +
              '<button class="close" type="button" data-action="close" aria-label="关闭">×</button>' +
              '</div>';
      if (item.dateText) {
        html += '<div class="meta">' + this.iconClock() +
          '<span>' + this.escapeHtml(item.dateText) + '</span></div>';
      }
      if (item.hasTravelogue && item.companionsText) {
        html += '<div class="meta">' + this.iconPeople() +
          '<span>' + this.escapeHtml(item.companionsText) + '</span></div>';
      }
      html += '<button class="btn" type="button" data-action="view">' +
        this.escapeHtml(item.actionLabel || (item.hasTravelogue ? '查看游记' : '查看详情')) +
        '</button>' +
              '</div>';
          }
          html += '</div>';
          return html;
        },

        updatePhotoMarkers: function (items) {
          if (!this.map || !window.AMap) return;
          this.lastPhotoMarkers = items || [];
          this.clearPhotoMarkers();
          var self = this;
          (this.lastPhotoMarkers).forEach(function (item) {
            if (!item || !item.position) return;
            var selected = !!item.selected;
            var size = selected ? 76 : 52;
            var content = self.buildPhotoMarkerHtml(item);
            var offsetX = selected ? -100 : -size / 2;
            var marker = new AMap.Marker({
              position: item.position,
              content: content,
              offset: new AMap.Pixel(offsetX, -size),
              zIndex: selected ? 300 : 200,
              extData: { id: item.id },
            });
            marker.on('click', function (event) {
              self.suppressMapClick = true;
              setTimeout(function () { self.suppressMapClick = false; }, 160);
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
                self.postToDart({ type: 'viewTravelogue', id: item.id });
                return;
              }
              if (action === 'close') {
                self.postToDart({ type: 'closeMarker', id: item.id });
                return;
              }
              self.postToDart({ type: 'markerTap', id: item.id });
            });
            self.map.add(marker);
            self.overlays.markers.push(marker);
          });
        },

        updateScene: function (payload) {
          if (!this.map || !window.AMap) return;
          this.clearOverlays();
          var self = this;

          (payload.polygons || []).forEach(function (poly) {
            var polygon = new AMap.Polygon({
              path: poly.path,
              fillColor: poly.fillColor || '#FF9800',
              fillOpacity: typeof poly.fillOpacity === 'number' ? poly.fillOpacity : 0.32,
              strokeColor: poly.strokeColor || '#EF6C00',
              strokeWeight: typeof poly.strokeWeight === 'number' ? poly.strokeWeight : 1,
              strokeOpacity: 0.85,
              bubble: true,
            });
            self.map.add(polygon);
            self.overlays.polygons.push(polygon);
          });

          // 场景重建会清掉 marker；立刻用缓存恢复，避免短暂消失。
          if (payload.markers && payload.markers.length) {
            self.updatePhotoMarkers(payload.markers);
          } else if (self.lastPhotoMarkers && self.lastPhotoMarkers.length) {
            self.updatePhotoMarkers(self.lastPhotoMarkers);
          }

          self.updatePolylines(payload.polylines || []);
        },

        setCamera: function (lng, lat, zoom) {
          if (!this.map) return;
          this.suppressEvents = true;
          this.map.setZoomAndCenter(zoom, [lng, lat]);
          var self = this;
          setTimeout(function () { self.suppressEvents = false; }, 120);
        },

        bindMapEvents: function () {
          var self = this;
          this.map.on('hotspotclick', function (result) {
            var lnglat = result.lnglat;
            if (!lnglat) {
              return;
            }
            // 盖住随后的 map click + 异步逆地理，避免同一点连开两次详情。
            self.suppressMapClick = true;
            setTimeout(function () { self.suppressMapClick = false; }, 600);
            self.postToDart({
              type: 'hotspotTap',
              name: result.name || '',
              lng: lnglat.getLng(),
              lat: lnglat.getLat(),
              zoom: self.map.getZoom(),
            });
          });
          this.map.on('click', function (event) {
            if (self.suppressMapClick) {
              return;
            }
            var lng = event.lnglat.getLng();
            var lat = event.lnglat.getLat();
            var zoom = self.map.getZoom();
            var payload = {
              type: 'mapTap',
              lng: lng,
              lat: lat,
              zoom: zoom,
            };
            if (!self.geocoder) {
              if (self.suppressMapClick) {
                return;
              }
              self.postToDart(payload);
              return;
            }
            self.geocoder.getAddress([lng, lat], function (status, result) {
              // 热点已处理时，丢弃迟到的逆地理回调。
              if (self.suppressMapClick) {
                return;
              }
              if (status === 'complete' && result.regeocode) {
                var component = result.regeocode.addressComponent || {};
                var city = component.city;
                if (Array.isArray(city)) {
                  city = city.length ? city[0] : '';
                }
                var district = component.district;
                if (Array.isArray(district)) {
                  district = district.length ? district[0] : '';
                }
                payload.district = district || '';
                payload.city = city || '';
                payload.province = component.province || '';
              }
              self.postToDart(payload);
            });
          });
          // zoom 也会触发 moveend，勿再绑 zoomend，否则 camera 事件翻倍。
          this.map.on('moveend', function () {
            if (self.suppressEvents) return;
            var center = self.map.getCenter();
            self.postToDart({
              type: 'camera',
              lng: center.getLng(),
              lat: center.getLat(),
              zoom: self.map.getZoom(),
            });
          });
        },

        handleMessage: function (raw) {
          var msg = raw;
          if (typeof raw === 'string') {
            try { msg = JSON.parse(raw); } catch (e) { return; }
          }
          if (!msg || !msg.type) return;
          if (msg.type === 'updateScene') {
            this.updateScene(msg.payload || {});
          } else if (msg.type === 'updatePolylines') {
            this.updatePolylines(msg.lines || []);
          } else if (msg.type === 'updatePhotoMarkers') {
            this.updatePhotoMarkers(msg.items || []);
          } else if (msg.type === 'setCamera') {
            this.setCamera(msg.lng, msg.lat, msg.zoom);
          }
        },

        initMap: function (AMap) {
          window.AMap = AMap;
          // 限制拖拽到中国附近；不叠遮罩多边形（会盖住底图地名），不用 mask（易发虚）
          var chinaBounds = new AMap.Bounds(
            [73.0, 3.5],
            [135.5, 53.8]
          );
          this.map = new AMap.Map("container", {
            viewMode: "2D",
            zoom: $zoom,
            center: [$centerLng, $centerLat],
            zooms: [$minZoom, $maxZoom],
            isHotspot: true,
            dragEnable: true,
            zoomEnable: true,
            doubleClickZoom: false,
            scrollWheel: false,
            rotateEnable: false,
            pitchEnable: false,
            jogEnable: false,
            animateEnable: false,
            showOversea: false,
            resizeEnable: false,
            // 浅灰白烟底图；iOS 上须在 complete 后再强制一遍，否则常仍是默认彩图
            mapStyle: MAP_STYLE,
            // 仅用 setLimitBounds；构造时塞 limitBounds 在 iOS 捏合时易回弹「闪缩」
          });
          this.map.setLimitBounds(chinaBounds);
          this.applyMapStyle();
          this.bindMapEvents();
          this.geocoder = new AMap.Geocoder({ radius: 5000 });
          var self = this;
          this.map.on('complete', function () {
            self.applyMapStyle();
            // 样式资源偶发晚到：再补两次，避免真机仍停在默认样式
            setTimeout(function () { self.applyMapStyle(); }, 400);
            setTimeout(function () { self.applyMapStyle(); }, 1200);
            if (self.ready) {
              return;
            }
            self.ready = true;
            self.postToDart({ type: 'ready' });
          });
          // 兜底：部分环境 complete 延迟异常时仍放行
          setTimeout(function () {
            self.applyMapStyle();
            if (self.ready) {
              return;
            }
            self.ready = true;
            self.postToDart({ type: 'ready' });
          }, 3500);
        },
      };

      window.__amapBridge = bridge;

      if (window.chrome && window.chrome.webview) {
        window.chrome.webview.addEventListener('message', function (event) {
          bridge.handleMessage(event.data);
        });
      }

      try {
        if (typeof AMapLoader === 'undefined') {
          window.__amapLoadError(
            'AMapLoader 未定义：loader.js 未加载成功（网络 / Key / Referer）'
          );
          return;
        }
        AMapLoader.load({
          key: "$escapedKey",
          version: "2.0",
          plugins: ["AMap.Geocoder"],
        }).then(function (AMap) {
          bridge.initMap(AMap);
        }).catch(function (error) {
          window.__amapLoadError(
            '高德 JS 加载失败: ' + String(error)
            + '。请检查 Web Key + 安全密钥，App WebView 建议不校验 Referer'
          );
        });
      } catch (error) {
        window.__amapLoadError('高德初始化异常: ' + String(error));
      }
    })();
  </script>
</body>
</html>
''';
  }

  static String _escapeJs(String value) {
    return value
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', '');
  }
}
