import 'dart:async';
import 'dart:collection';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../services/amap_place_search_service.dart';

class _PlaceSuggestion {
  const _PlaceSuggestion({
    required this.label,
    this.subtitle,
    this.isPoi = false,
  });

  final String label;
  final String? subtitle;
  final bool isPoi;
}

/// 城市 / 地点输入：本地行政区联想 + 高德 POI 兜底（与地图搜索一致）。
class CityNameAutocompleteField extends StatefulWidget {
  const CityNameAutocompleteField({
    super.key,
    required this.controller,
    required this.cityNames,
    this.searchNear,
    this.onSelected,
    this.validator,
  });

  final TextEditingController controller;
  final List<String> cityNames;
  final LatLng? searchNear;
  final ValueChanged<String>? onSelected;
  final String? Function(String?)? validator;

  @override
  State<CityNameAutocompleteField> createState() =>
      _CityNameAutocompleteFieldState();
}

class _CityNameAutocompleteFieldState extends State<CityNameAutocompleteField> {
  final FocusNode _focusNode = FocusNode();
  List<_PlaceSuggestion> _poiSuggestions = const <_PlaceSuggestion>[];
  bool _poiLoading = false;
  bool _panelVisible = false;
  Timer? _poiDebounce;
  Timer? _hidePanelTimer;
  int _poiEpoch = 0;
  String _activeQuery = '';

  static const double _panelMaxHeight = 220;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _poiDebounce?.cancel();
    _hidePanelTimer?.cancel();
    widget.controller.removeListener(_onTextChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      _hidePanelTimer?.cancel();
      setState(() => _panelVisible = true);
      return;
    }
    _hidePanelTimer?.cancel();
    _hidePanelTimer = Timer(const Duration(milliseconds: 220), () {
      if (!mounted || _focusNode.hasFocus) {
        return;
      }
      setState(() => _panelVisible = false);
    });
  }

  void _onTextChanged() {
    _schedulePoiFetch(widget.controller.text);
  }

  void _schedulePoiFetch(String query) {
    _poiDebounce?.cancel();
    final String trimmed = query.trim();
    if (trimmed.length < 2) {
      if (_poiSuggestions.isNotEmpty || _poiLoading || _activeQuery.isNotEmpty) {
        setState(() {
          _poiSuggestions = const <_PlaceSuggestion>[];
          _poiLoading = false;
          _activeQuery = trimmed;
        });
      }
      return;
    }
    _poiDebounce = Timer(const Duration(milliseconds: 320), () {
      unawaited(_loadPoiSuggestions(trimmed));
    });
  }

  Future<void> _loadPoiSuggestions(String query) async {
    final int epoch = ++_poiEpoch;
    setState(() {
      _poiLoading = true;
      _activeQuery = query;
    });
    final List<AmapPlaceHit> hits = await AmapPlaceSearchService.suggestPlaces(
      query,
      near: widget.searchNear,
      limit: 8,
    );
    if (!mounted || epoch != _poiEpoch || _activeQuery != query) {
      return;
    }
    setState(() {
      _poiSuggestions = hits
          .map(
            (AmapPlaceHit hit) => _PlaceSuggestion(
              label: hit.name,
              subtitle: hit.subtitle,
              isPoi: true,
            ),
          )
          .toList(growable: false);
      _poiLoading = false;
    });
  }

  List<_PlaceSuggestion> _localSuggestions(String query) {
    if (query.isEmpty) {
      return const <_PlaceSuggestion>[];
    }
    final String q = query.toLowerCase();
    return widget.cityNames
        .where((String name) {
          final String n = name.toLowerCase();
          return n.contains(q) || n.startsWith(q);
        })
        .take(12)
        .map(
          (String name) => _PlaceSuggestion(label: name),
        )
        .toList(growable: false);
  }

  List<_PlaceSuggestion> _mergedSuggestions(String query) {
    final LinkedHashMap<String, _PlaceSuggestion> merged =
        LinkedHashMap<String, _PlaceSuggestion>();
    for (final _PlaceSuggestion item in _localSuggestions(query)) {
      merged[item.label] = item;
    }
    for (final _PlaceSuggestion item in _poiSuggestions) {
      merged.putIfAbsent(item.label, () => item);
    }
    return merged.values.take(12).toList(growable: false);
  }

  void _pickSuggestion(_PlaceSuggestion suggestion) {
    _hidePanelTimer?.cancel();
    widget.controller.text = suggestion.label;
    widget.onSelected?.call(suggestion.label);
    setState(() => _panelVisible = false);
    _focusNode.unfocus();
  }

  Widget _buildSuggestionTile(_PlaceSuggestion item) {
    return ListTile(
      dense: true,
      leading: Icon(
        item.isPoi ? Icons.place_outlined : Icons.location_city_outlined,
        size: 20,
      ),
      title: Text(item.label),
      subtitle: item.subtitle == null
          ? null
          : Text(
              item.subtitle!,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
      onTap: () => _pickSuggestion(item),
    );
  }

  Widget _buildSuggestionsPanel(String query) {
    final List<_PlaceSuggestion> items = _mergedSuggestions(query);
    if (items.isEmpty) {
      if (!_poiLoading) {
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            '未找到「$query」，请尝试具体地名（如涠洲岛、平潭）',
            style: TextStyle(
              fontSize: 13,
              height: 1.45,
              color: Colors.grey.shade600,
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.grey.shade500,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '正在搜索地点…',
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    // AlertDialog 使用 IntrinsicWidth，不能用 shrinkWrap ListView，需固定高度。
    final double rowHeight = items.any((_) => _.subtitle != null) ? 56.0 : 48.0;
    final double panelHeight =
        math.min(_panelMaxHeight, items.length * rowHeight);

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: panelHeight,
          width: double.infinity,
          child: ListView.separated(
            padding: EdgeInsets.zero,
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              return _buildSuggestionTile(items[index]);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.maxFinite,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TextFormField(
            controller: widget.controller,
            focusNode: _focusNode,
            decoration: const InputDecoration(
              labelText: '城市 / 地点',
              hintText: '输入或选择，如：杭州、涠洲岛、平潭',
              helperText: '支持地级市、县及具体地点；本地行政区 + 高德 POI',
              helperMaxLines: 2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              suffixIcon: Icon(Icons.search_rounded),
            ),
            validator: widget.validator,
            onTap: () => setState(() => _panelVisible = true),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: widget.controller,
            builder: (BuildContext context, TextEditingValue value, Widget? _) {
              final String query = value.text.trim();
              final bool showPanel = _panelVisible &&
                  query.isNotEmpty &&
                  (_focusNode.hasFocus || _panelVisible);
              if (!showPanel) {
                return const SizedBox.shrink();
              }
              return _buildSuggestionsPanel(query);
            },
          ),
        ],
      ),
    );
  }
}
