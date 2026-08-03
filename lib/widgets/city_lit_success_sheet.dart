import 'package:flutter/material.dart';

import '../data/city_icon_assets.dart';
import '../data/city_name_utils.dart';
import '../models/travel_city.dart';

enum CityLitSuccessAction { viewFootprint, share }

/// 点亮城市成功弹层（对齐设计稿：成就徽章 + 封面图 + 查看足迹 / 分享）。
class CityLitSuccessSheet extends StatelessWidget {
  const CityLitSuccessSheet({
    super.key,
    required this.city,
    required this.litCityCount,
    this.messagePrefix = '',
  });

  final TravelCity city;
  final int litCityCount;
  final String messagePrefix;

  static const Color _navy = Color(0xFF1B3A5C);
  static const Color _blue = Color(0xFF21638D);
  static const Color _sub = Color(0xFF7A8794);

  static Future<CityLitSuccessAction?> show(
    BuildContext context, {
    required TravelCity city,
    required int litCityCount,
    String messagePrefix = '',
  }) {
    return showModalBottomSheet<CityLitSuccessAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.45),
      builder: (BuildContext ctx) {
        return CityLitSuccessSheet(
          city: city,
          litCityCount: litCityCount,
          messagePrefix: messagePrefix,
        );
      },
    );
  }

  String get _displayName => normalizeCityDisplayName(city.name);

  String get _badgeLabel {
    final int n = litCityCount > 0 ? litCityCount : 1;
    return '第 $n 座城市';
  }

  String get _subtitle {
    final String prefix =
        messagePrefix.isEmpty ? '' : messagePrefix.trim();
    final int photos =
        city.photos > 0 ? city.photos : city.photoItems.length;
    final String body = photos > 0
        ? '在这座充满烟火气的城市，你留下了 $photos 组珍贵回忆。'
            '$_displayName已正式加入你的自游记地图。'
        : '$_displayName已正式加入你的自游记地图。'
            '去写下第一段旅行记忆吧。';
    if (prefix.isEmpty) {
      return body;
    }
    return '$prefix$body';
  }

  String get _dateLabel {
    final DateTime date = city.visitStartDate ?? DateTime.now();
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '${date.year}.$m.$d';
  }

  String get _placeLabel => _displayName;

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final String? iconPath = cityIconAssetPathForName(city.name);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(22, 10, 22, 18 + bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFD8DEE6),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F2FB),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(
                      Icons.location_on_rounded,
                      size: 15,
                      color: _blue,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _badgeLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '已点亮$_displayName',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1A1C1E),
                  height: 1.2,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.55,
                  color: _sub,
                ),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: AspectRatio(
                  aspectRatio: 16 / 11,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (iconPath != null)
                        Image.asset(
                          iconPath,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _coverFallback(),
                        )
                      else
                        _coverFallback(),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: <Color>[
                              Color(0x00000000),
                              Color(0x66000000),
                            ],
                            stops: <double>[0.45, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 14,
                        bottom: 14,
                        right: 14,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              _dateLabel,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withOpacity(0.92),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _placeLabel,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Expanded(
                    child: SizedBox(
                      height: 52,
                      child: FilledButton(
                        onPressed: () => Navigator.pop(
                          context,
                          CityLitSuccessAction.viewFootprint,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                        ),
                        child: const Text(
                          '查看足迹',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(
                        context,
                        CityLitSuccessAction.share,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _blue,
                        side: const BorderSide(color: Color(0xFFD5DEE8)),
                        shape: const CircleBorder(),
                        padding: EdgeInsets.zero,
                      ),
                      child: const Icon(Icons.share_outlined, size: 22),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coverFallback() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF7EB6E8),
            Color(0xFF1B3A5C),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.travel_explore_rounded,
        size: 56,
        color: Colors.white70,
      ),
    );
  }
}
