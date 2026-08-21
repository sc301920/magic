import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../utils/welcome_prefs.dart';
import '../widgets/app_dialogs.dart';

/// 首次打开 App 的欢迎启动页。
class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key, required this.onFinished});

  final VoidCallback onFinished;

  static const List<String> _collageAssets = <String>[
    'assets/city_icons/110000.jpg',
    'assets/city_icons/310000.jpg',
    'assets/city_icons/330100.jpg',
    'assets/city_icons/440100.jpg',
    'assets/city_icons/510100.jpg',
    'assets/city_icons/500000.jpg',
    'assets/city_icons/320100.jpg',
    'assets/city_icons/420200.jpg',
    'assets/city_icons/370200.jpg',
  ];

  Future<void> _start() async {
    await WelcomePrefs.markSeen();
    onFinished();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        top: false,
        child: Stack(
          children: <Widget>[
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: size.height * 0.58,
              child: _PhotoCollage(assets: _collageAssets),
            ),
            Positioned(
              left: -size.width * 0.28,
              top: size.height * 0.34,
              child: IgnorePointer(
                child: Container(
                  width: size.width * 0.72,
                  height: size.width * 0.72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE8EDF2),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: size.height * 0.42,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0),
                      Colors.white.withValues(alpha: 0.88),
                      Colors.white,
                      Colors.white,
                    ],
                    stops: const <double>[0, 0.18, 0.36, 1],
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 28),
                child: Column(
                  children: <Widget>[
                    const Spacer(flex: 11),
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F4F7),
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/app_icon.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.map_rounded,
                          size: 36,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      '自游记',
                      style: TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                        color: Color(0xFF1A1A1A),
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      '点亮足迹，写下属于你的旅程',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF2C2C2C),
                        height: 1.4,
                      ),
                    ),
                    const Spacer(flex: 5),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: FilledButton(
                        onPressed: _start,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF111111),
                          foregroundColor: Colors.white,
                          shape: const StadiumBorder(),
                          elevation: 0,
                          textStyle: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        child: const Text('立即开启'),
                      ),
                    ),
                    SizedBox(height: MediaQuery.paddingOf(context).bottom > 0 ? 4 : 12),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoCollage extends StatelessWidget {
  const _PhotoCollage({required this.assets});

  final List<String> assets;

  @override
  Widget build(BuildContext context) {
    final List<_TileSpec> tiles = <_TileSpec>[
      _TileSpec(asset: assets[0], left: 0.04, top: 0.08, w: 0.30, h: 0.34, rot: -0.12),
      _TileSpec(asset: assets[1], left: 0.36, top: 0.03, w: 0.28, h: 0.30, rot: 0.08),
      _TileSpec(asset: assets[2], left: 0.66, top: 0.10, w: 0.30, h: 0.32, rot: -0.06),
      _TileSpec(asset: assets[3], left: -0.02, top: 0.40, w: 0.28, h: 0.30, rot: 0.10),
      _TileSpec(asset: assets[4], left: 0.28, top: 0.34, w: 0.32, h: 0.36, rot: -0.04),
      _TileSpec(asset: assets[5], left: 0.62, top: 0.42, w: 0.30, h: 0.32, rot: 0.14),
      _TileSpec(asset: assets[6], left: 0.08, top: 0.68, w: 0.26, h: 0.28, rot: -0.16),
      _TileSpec(asset: assets[7], left: 0.40, top: 0.70, w: 0.28, h: 0.28, rot: 0.05),
      _TileSpec(asset: assets[8], left: 0.70, top: 0.72, w: 0.26, h: 0.26, rot: -0.08),
    ];

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        return Stack(
          clipBehavior: Clip.hardEdge,
          children: <Widget>[
            for (final _TileSpec t in tiles)
              Positioned(
                left: c.maxWidth * t.left,
                top: c.maxHeight * t.top,
                width: c.maxWidth * t.w,
                height: c.maxHeight * t.h,
                child: Transform.rotate(
                  angle: t.rot * math.pi,
                  child: _PhotoTile(asset: t.asset),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.white.withValues(alpha: 0.05),
                      Colors.white.withValues(alpha: 0.55),
                      Colors.white,
                    ],
                    stops: const <double>[0.35, 0.72, 1],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TileSpec {
  const _TileSpec({
    required this.asset,
    required this.left,
    required this.top,
    required this.w,
    required this.h,
    required this.rot,
  });

  final String asset;
  final double left;
  final double top;
  final double w;
  final double h;
  final double rot;
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: const Color(0xFFE8EEF3),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        asset,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          color: const Color(0xFFE8EEF3),
          alignment: Alignment.center,
          child: Icon(
            Icons.photo_outlined,
            color: Colors.grey.shade400,
          ),
        ),
      ),
    );
  }
}
