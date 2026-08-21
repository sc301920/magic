import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../config/api_config.dart';
import '../data/city_name_utils.dart';
import '../models/travel_city.dart';
import 'app_dialogs.dart';
import 'profile_avatar.dart';

/// 杂志风旅行分享海报（按照片数切换布局，默认推荐 5 张：主图 + 四宫格）。
class MagazineTravelPoster extends StatelessWidget {
  const MagazineTravelPoster({
    super.key,
    required this.cityName,
    required this.cityCoordinate,
    required this.dateRangeLabel,
    required this.thought,
    required this.photos,
    required this.imageHeaders,
    this.companions = const <String>[],
    this.visitDate,
    this.displayName = '旅人',
    this.avatarUrl,
    this.avatarBytes,
    this.achievementTitle = '准备出发',
    this.achievementEyebrow = 'Lv.0',
  });

  final String cityName;
  final LatLng cityCoordinate;
  final String dateRangeLabel;
  final String thought;
  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;
  final List<String> companions;
  final DateTime? visitDate;
  final String displayName;
  final String? avatarUrl;
  final Uint8List? avatarBytes;
  final String achievementTitle;
  final String achievementEyebrow;

  static const Color _navy = AppTheme.primary;
  static const Color _ink = AppTheme.title;
  static const Color _muted = Color(0xFF6B7280);
  static const Color _quoteBg = AppTheme.primarySoft;
  static const Color _quoteMark = Color(0xFFBDBDBD);
  static const Color _divider = Color(0xFFE6E9EE);
  static const Color _placeholder = Color(0xFF9E9E9E);

  /// 封面优先，最多取 6 张。
  static List<LocationPhoto> pickPhotos(List<LocationPhoto> source) {
    if (source.isEmpty) {
      return const <LocationPhoto>[];
    }
    final List<LocationPhoto> sorted = List<LocationPhoto>.of(source)
      ..sort((LocationPhoto a, LocationPhoto b) {
        if (a.isCover != b.isCover) {
          return a.isCover ? -1 : 1;
        }
        return a.sortOrder.compareTo(b.sortOrder);
      });
    return sorted.take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<LocationPhoto> selected = pickPhotos(photos);
    final String displayCity = normalizeCityDisplayName(cityName);
    final DateTime seasonDate = visitDate ?? DateTime.now();
    final String seasonCn = _seasonCn(seasonDate);
    final String heroEn = _seasonEn(seasonDate);
    final String companionsLabel =
        companions.isEmpty ? '独行' : companions.join('、');
    final String quote = thought.trim().isEmpty
        ? '世界很大，我还在继续出发。'
        : thought.trim();

    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _PhotoLayout(
            photos: selected,
            imageHeaders: imageHeaders,
            heroTitle: heroEn,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 3.5,
                      height: 22,
                      decoration: BoxDecoration(
                        color: _navy,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$displayCity · $seasonCn',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _ink,
                          height: 1.25,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetaItem(
                        icon: Icons.people_outline_rounded,
                        text: '同行人：$companionsLabel',
                      ),
                    ),
                    Expanded(
                      child: _MetaItem(
                        icon: Icons.calendar_today_outlined,
                        text: '时间：$dateRangeLabel',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _QuoteBox(text: quote),
                const SizedBox(height: 18),
                const Divider(height: 1, thickness: 1, color: _divider),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'LOCATION COORDINATES',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.1,
                              color: _navy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _formatCoord(cityCoordinate),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: _ink,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            '自游记',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: _ink,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Travel Life Map',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: _muted.withValues(alpha: 0.9),
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _AuthorBlock(
                      displayName: displayName,
                      avatarUrl: avatarUrl,
                      avatarBytes: avatarBytes,
                      achievementTitle: achievementTitle,
                      achievementEyebrow: achievementEyebrow,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _seasonCn(DateTime d) {
    final int m = d.month;
    if (m >= 3 && m <= 5) {
      return '春日漫游';
    }
    if (m >= 6 && m <= 8) {
      return '夏日漫游';
    }
    if (m >= 9 && m <= 11) {
      return '秋日漫游';
    }
    return '冬日漫游';
  }

  static String _seasonEn(DateTime d) {
    final int m = d.month;
    if (m >= 3 && m <= 5) {
      return 'Spring Wanderlust';
    }
    if (m >= 6 && m <= 8) {
      return 'Summer Wanderlust';
    }
    if (m >= 9 && m <= 11) {
      return 'Autumn Wanderlust';
    }
    return 'Winter Wanderlust';
  }

  static String _formatCoord(LatLng c) {
    final String ns = c.latitude >= 0 ? 'N' : 'S';
    final String ew = c.longitude >= 0 ? 'E' : 'W';
    return '${c.latitude.abs().toStringAsFixed(4)}° $ns, '
        '${c.longitude.abs().toStringAsFixed(4)}° $ew';
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(icon, size: 14, color: MagazineTravelPoster._muted),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: MagazineTravelPoster._muted,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _QuoteBox extends StatelessWidget {
  const _QuoteBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: MagazineTravelPoster._quoteBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: <Widget>[
          const Positioned(
            left: 0,
            top: -6,
            child: Text(
              '“',
              style: TextStyle(
                fontSize: 48,
                height: 1,
                color: MagazineTravelPoster._quoteMark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, top: 10),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: MagazineTravelPoster._ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthorBlock extends StatelessWidget {
  const _AuthorBlock({
    required this.displayName,
    required this.achievementTitle,
    required this.achievementEyebrow,
    this.avatarUrl,
    this.avatarBytes,
  });

  final String displayName;
  final String? avatarUrl;
  final Uint8List? avatarBytes;
  final String achievementTitle;
  final String achievementEyebrow;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 118,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ProfileAvatar(
            avatarUrl: avatarUrl,
            displayName: displayName,
            radius: 28,
            imageBytes: avatarBytes,
          ),
          const SizedBox(height: 8),
          Text(
            displayName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: MagazineTravelPoster._ink,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            achievementEyebrow,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: MagazineTravelPoster._navy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            achievementTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: MagazineTravelPoster._muted,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// 按照片数量选择布局。
class _PhotoLayout extends StatelessWidget {
  const _PhotoLayout({
    required this.photos,
    required this.imageHeaders,
    required this.heroTitle,
  });

  final List<LocationPhoto> photos;
  final Map<String, String> imageHeaders;
  final String heroTitle;

  @override
  Widget build(BuildContext context) {
    final int n = photos.length;
    if (n <= 0) {
      return _HeroPhoto(
        photo: null,
        imageHeaders: imageHeaders,
        heroTitle: heroTitle,
        height: 200,
      );
    }
    if (n == 1) {
      return _HeroPhoto(
        photo: photos[0],
        imageHeaders: imageHeaders,
        heroTitle: heroTitle,
        height: 260,
      );
    }
    if (n == 2) {
      return Column(
        children: <Widget>[
          _HeroPhoto(
            photo: photos[0],
            imageHeaders: imageHeaders,
            heroTitle: heroTitle,
            height: 180,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _RoundedPhoto(
                photo: photos[1],
                imageHeaders: imageHeaders,
                radius: 12,
              ),
            ),
          ),
        ],
      );
    }
    if (n == 3) {
      return Column(
        children: <Widget>[
          _HeroPhoto(
            photo: photos[0],
            imageHeaders: imageHeaders,
            heroTitle: heroTitle,
            height: 190,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _RoundedPhoto(
                      photo: photos[1],
                      imageHeaders: imageHeaders,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _RoundedPhoto(
                      photo: photos[2],
                      imageHeaders: imageHeaders,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    if (n == 4) {
      return Column(
        children: <Widget>[
          _HeroPhoto(
            photo: photos[0],
            imageHeaders: imageHeaders,
            heroTitle: heroTitle,
            height: 170,
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: <Widget>[
                for (int i = 1; i <= 3; i++) ...<Widget>[
                  if (i > 1) const SizedBox(width: 8),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _RoundedPhoto(
                        photo: photos[i],
                        imageHeaders: imageHeaders,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    }
    if (n == 5) {
      // 产品默认推荐：主图 + 四宫格
      return Column(
        children: <Widget>[
          _HeroPhoto(
            photo: photos[0],
            imageHeaders: imageHeaders,
            heroTitle: heroTitle,
            height: 200,
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _RoundedPhoto(
                          photo: photos[1],
                          imageHeaders: imageHeaders,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _RoundedPhoto(
                          photo: photos[2],
                          imageHeaders: imageHeaders,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _RoundedPhoto(
                          photo: photos[3],
                          imageHeaders: imageHeaders,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: _RoundedPhoto(
                          photo: photos[4],
                          imageHeaders: imageHeaders,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    }

    // 6 张：杂志拼贴
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 0),
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 210,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 7,
                  child: _HeroPhoto(
                    photo: photos[0],
                    imageHeaders: imageHeaders,
                    heroTitle: heroTitle,
                    height: 210,
                    borderRadius: 0,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 4,
                  child: Column(
                    children: <Widget>[
                      Expanded(
                        child: _RoundedPhoto(
                          photo: photos[1],
                          imageHeaders: imageHeaders,
                          radius: 0,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: _RoundedPhoto(
                          photo: photos[2],
                          imageHeaders: imageHeaders,
                          radius: 0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 0),
            child: Row(
              children: <Widget>[
                for (int i = 3; i <= 5; i++) ...<Widget>[
                  if (i > 3) const SizedBox(width: 6),
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1.05,
                      child: _RoundedPhoto(
                        photo: photos[i],
                        imageHeaders: imageHeaders,
                        radius: 0,
                      ),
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

class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({
    required this.photo,
    required this.imageHeaders,
    required this.heroTitle,
    required this.height,
    this.borderRadius = 0,
  });

  final LocationPhoto? photo;
  final Map<String, String> imageHeaders;
  final String heroTitle;
  final double height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            _RoundedPhoto(
              photo: photo,
              imageHeaders: imageHeaders,
              radius: 0,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0x33000000),
                    Color(0x00000000),
                    Color(0x66000000),
                  ],
                  stops: <double>[0, 0.45, 1],
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 16,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: MagazineTravelPoster._navy,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  'FEATURED JOURNEY',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 18,
              right: 56,
              child: Text(
                heroTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.15,
                  fontFamily: 'serif',
                  fontFamilyFallback: <String>[
                    'Times New Roman',
                    'Georgia',
                    'Songti SC',
                  ],
                  shadows: <Shadow>[
                    Shadow(
                      color: Color(0x66000000),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              right: 14,
              bottom: 14,
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.22),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.55),
                  ),
                ),
                child: const Icon(
                  Icons.favorite_border_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundedPhoto extends StatelessWidget {
  const _RoundedPhoto({
    required this.photo,
    required this.imageHeaders,
    this.radius = 12,
  });

  final LocationPhoto? photo;
  final Map<String, String> imageHeaders;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final String? url =
        photo == null || photo!.url.isEmpty ? null : ApiConfig.uri(photo!.url).toString();
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: url == null
          ? const ColoredBox(
              color: MagazineTravelPoster._placeholder,
              child: Center(
                child: Icon(
                  Icons.image_outlined,
                  color: Color(0xD9FFFFFF),
                  size: 28,
                ),
              ),
            )
          : Image.network(
              url,
              headers: imageHeaders,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, __, ___) => const ColoredBox(
                color: MagazineTravelPoster._placeholder,
                child: Center(
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: Color(0xD9FFFFFF),
                    size: 28,
                  ),
                ),
              ),
            ),
    );
  }
}
