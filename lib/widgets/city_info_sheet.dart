import 'package:flutter/material.dart';

import '../models/travel_city.dart';
import '../services/amap_city_guide_service.dart';
import 'app_dialogs.dart';

/// City info bottom sheet: intro + attractions + actions.
abstract final class CityInfoSheet {
  static Future<void> show(
    BuildContext context, {
    required TravelCity city,
    required bool isVisited,
    required bool inWishlist,
    required Future<void> Function() onPrimary,
    required Future<void> Function() onWishlist,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) {
        return _CityInfoSheetBody(
          city: city,
          isVisited: isVisited,
          inWishlist: inWishlist,
          onPrimary: onPrimary,
          onWishlist: onWishlist,
        );
      },
    );
  }
}

class _CityInfoSheetBody extends StatefulWidget {
  const _CityInfoSheetBody({
    required this.city,
    required this.isVisited,
    required this.inWishlist,
    required this.onPrimary,
    required this.onWishlist,
  });

  final TravelCity city;
  final bool isVisited;
  final bool inWishlist;
  final Future<void> Function() onPrimary;
  final Future<void> Function() onWishlist;

  @override
  State<_CityInfoSheetBody> createState() => _CityInfoSheetBodyState();
}

class _CityInfoSheetBodyState extends State<_CityInfoSheetBody> {
  late final Future<CityGuide> _guideFuture;

  @override
  void initState() {
    super.initState();
    _guideFuture = AmapCityGuideService.fetchGuide(
      cityName: widget.city.name,
      location: widget.city.coordinate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(24),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x1A2D3436),
            blurRadius: 24,
            offset: Offset(0, -4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD0D5DD),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.city.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.title,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppTheme.subtitle,
                  ),
                ],
              ),
            ),
            Flexible(
              child: FutureBuilder<CityGuide>(
                future: _guideFuture,
                builder: (BuildContext context, AsyncSnapshot<CityGuide> snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 36),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final CityGuide guide = snap.data ??
                      CityGuide(
                        cityName: widget.city.name,
                        intro: '${widget.city.name}\u662f\u4e00\u5ea7\u503c\u5f97\u63a2\u7d22\u7684\u57ce\u5e02\u3002',
                        attractions: const <CityAttraction>[],
                      );
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          '\u57ce\u5e02\u4ecb\u7ecd',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.title,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          guide.intro,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.55,
                            color: AppTheme.subtitle,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          '\u4e3b\u8981\u666f\u70b9',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.title,
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (guide.attractions.isEmpty)
                          const Text(
                            '\u6682\u65f6\u6ca1\u6709\u83b7\u53d6\u5230\u666f\u70b9\u4fe1\u606f\uff0c\u8bf7\u68c0\u67e5\u7f51\u7edc\u6216 Web \u670d\u52a1 Key\u3002',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.subtitle,
                            ),
                          )
                        else
                          for (final CityAttraction item in guide.attractions)
                            _AttractionTile(item),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomInset),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await widget.onPrimary();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 12,
                        ),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        widget.isVisited ? '查看游记' : '打卡',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await widget.onWishlist();
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.accent,
                        side: const BorderSide(color: AppTheme.border),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 12,
                        ),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        widget.inWishlist ? '移出想去' : '加入想去',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
    );
  }
}

class _AttractionTile extends StatelessWidget {
  const _AttractionTile(this.attraction);

  final CityAttraction attraction;

  @override
  Widget build(BuildContext context) {
    final List<String> meta = <String>[
      if (attraction.districtName != null) attraction.districtName!,
      if (attraction.type != null) attraction.type!,
      if (attraction.rating != null) '\u8bc4\u5206 ${attraction.rating}',
      if (attraction.cost != null) '\u95e8\u7968 ${attraction.cost}',
    ];

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 72,
              height: 72,
              child: attraction.photoUrl == null
                  ? Container(
                      color: const Color(0xFFE8EEF4),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.photo_outlined,
                        color: AppTheme.subtitle,
                        size: 28,
                      ),
                    )
                  : Image.network(
                      attraction.photoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (
                        BuildContext context,
                        Object error,
                        StackTrace? stackTrace,
                      ) {
                        return Container(
                          color: const Color(0xFFE8EEF4),
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.broken_image_outlined,
                            color: AppTheme.subtitle,
                            size: 26,
                          ),
                        );
                      },
                      loadingBuilder: (
                        BuildContext context,
                        Widget child,
                        ImageChunkEvent? progress,
                      ) {
                        if (progress == null) {
                          return child;
                        }
                        return Container(
                          color: const Color(0xFFE8EEF4),
                          alignment: Alignment.center,
                          child: const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        );
                      },
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  attraction.name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.title,
                  ),
                ),
                if (meta.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    meta.join(' \u00b7 '),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.subtitle,
                    ),
                  ),
                ],
                if (attraction.address != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    attraction.address!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: AppTheme.subtitle,
                    ),
                  ),
                ],
                if (attraction.tag != null) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    attraction.tag!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppTheme.subtitle,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
