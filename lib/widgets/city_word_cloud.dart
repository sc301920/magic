import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../data/city_display_aliases.dart';
import '../models/travel_city.dart';

/// 经行地词云：字号按停留天数/照片数加权，中心大、外围小。
class CityWordCloud extends StatelessWidget {
  const CityWordCloud({
    super.key,
    required this.cities,
    this.height = 280,
  });

  final List<TravelCity> cities;
  final double height;

  static const List<Color> palette = <Color>[
    Color(0xFF1E4F9C),
    Color(0xFF2A7A7A),
    Color(0xFFE07A2F),
    Color(0xFF4C9E3A),
    Color(0xFF6B4FA8),
    Color(0xFFC45C3A),
    Color(0xFF2F6F9E),
    Color(0xFF8B7355),
  ];

  @override
  Widget build(BuildContext context) {
    if (cities.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(
          child: Text(
            '暂无经行城市',
            style: TextStyle(color: Color(0xFF9AA3AD)),
          ),
        ),
      );
    }

    final List<_CloudWord> words = _buildWords(cities);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _CityWordCloudPainter(words: words),
      ),
    );
  }

  static List<_CloudWord> _buildWords(List<TravelCity> cities) {
    final List<TravelCity> sorted = List<TravelCity>.from(cities)
      ..sort((TravelCity a, TravelCity b) {
        final int wa = a.days * 3 + a.photos;
        final int wb = b.days * 3 + b.photos;
        if (wa != wb) {
          return wb.compareTo(wa);
        }
        return a.name.compareTo(b.name);
      });

    final int take = math.min(sorted.length, 24);
    final List<_CloudWord> words = <_CloudWord>[];
    for (int i = 0; i < take; i++) {
      final TravelCity city = sorted[i];
      final String label = kCityDisplayAliases[city.name] ?? city.name;
      final double t = take <= 1 ? 1 : 1 - i / (take - 1);
      final double fontSize = ui.lerpDouble(13, 34, math.pow(t, 0.7).toDouble())!;
      words.add(
        _CloudWord(
          text: label,
          fontSize: fontSize,
          color: palette[i % palette.length],
          weight: city.days * 3 + city.photos,
        ),
      );
    }
    return words;
  }
}

class _CloudWord {
  const _CloudWord({
    required this.text,
    required this.fontSize,
    required this.color,
    required this.weight,
  });

  final String text;
  final double fontSize;
  final Color color;
  final int weight;
}

class _PlacedWord {
  _PlacedWord({
    required this.word,
    required this.offset,
    required this.size,
  });

  final _CloudWord word;
  final Offset offset;
  final Size size;

  Rect get rect => Rect.fromLTWH(
        offset.dx,
        offset.dy,
        size.width,
        size.height,
      ).inflate(3);
}

class _CityWordCloudPainter extends CustomPainter {
  _CityWordCloudPainter({required this.words});

  final List<_CloudWord> words;

  @override
  void paint(Canvas canvas, Size size) {
    _drawBackdrop(canvas, size);
    _drawCircuitAccent(canvas, size);

    final List<_PlacedWord> placed = _layout(size);
    for (final _PlacedWord item in placed) {
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: item.word.text,
          style: TextStyle(
            fontSize: item.word.fontSize,
            fontWeight: FontWeight.w800,
            color: item.word.color,
            height: 1.05,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, item.offset);
    }
  }

  void _drawBackdrop(Canvas canvas, Size size) {
    final Rect rect = Offset.zero & size;
    final Paint paint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.5, size.height * 0.48),
        size.shortestSide * 0.72,
        const <Color>[
          Color(0xFFEAF4FB),
          Color(0xFFF7FBFE),
          Colors.white,
        ],
        const <double>[0, 0.55, 1],
      );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(16)),
      paint,
    );
  }

  void _drawCircuitAccent(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = const Color(0x552A6FBF)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint dot = Paint()..color = const Color(0x882A6FBF);

    void node(Offset p, {double r = 2.2}) {
      canvas.drawCircle(p, r, dot);
    }

    void branch(Offset from, Offset mid, Offset to) {
      final Path path = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(mid.dx, mid.dy)
        ..lineTo(to.dx, to.dy);
      canvas.drawPath(path, line);
      node(from);
      node(mid, r: 1.8);
      node(to);
    }

    branch(
      Offset(size.width * 0.08, size.height * 0.22),
      Offset(size.width * 0.04, size.height * 0.38),
      Offset(size.width * 0.1, size.height * 0.52),
    );
    branch(
      Offset(size.width * 0.92, size.height * 0.28),
      Offset(size.width * 0.97, size.height * 0.45),
      Offset(size.width * 0.9, size.height * 0.62),
    );
    branch(
      Offset(size.width * 0.2, size.height * 0.9),
      Offset(size.width * 0.32, size.height * 0.96),
      Offset(size.width * 0.42, size.height * 0.88),
    );
    branch(
      Offset(size.width * 0.78, size.height * 0.12),
      Offset(size.width * 0.68, size.height * 0.06),
      Offset(size.width * 0.58, size.height * 0.14),
    );
  }

  List<_PlacedWord> _layout(Size size) {
    final List<_PlacedWord> placed = <_PlacedWord>[];
    final Offset center = Offset(size.width / 2, size.height / 2);
    final Rect bounds = Rect.fromLTWH(10, 10, size.width - 20, size.height - 20);

    for (int i = 0; i < words.length; i++) {
      final _CloudWord word = words[i];
      final TextPainter painter = TextPainter(
        text: TextSpan(
          text: word.text,
          style: TextStyle(
            fontSize: word.fontSize,
            fontWeight: FontWeight.w800,
            height: 1.05,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final Size wordSize = painter.size;

      Offset? found;
      if (i == 0) {
        found = Offset(
          center.dx - wordSize.width / 2,
          center.dy - wordSize.height / 2,
        );
      } else {
        found = _findSlot(
          wordSize: wordSize,
          center: center,
          bounds: bounds,
          placed: placed,
          seed: i * 17 + word.text.hashCode,
        );
      }
      if (found == null) {
        continue;
      }
      placed.add(
        _PlacedWord(word: word, offset: found, size: wordSize),
      );
    }
    return placed;
  }

  Offset? _findSlot({
    required Size wordSize,
    required Offset center,
    required Rect bounds,
    required List<_PlacedWord> placed,
    required int seed,
  }) {
    final math.Random rng = math.Random(seed);
    double angle = rng.nextDouble() * math.pi * 2;
    double radius = 8;
    const double angleStep = 0.35;
    const double radiusStep = 4.5;

    for (int attempt = 0; attempt < 420; attempt++) {
      final Offset candidate = Offset(
        center.dx + math.cos(angle) * radius - wordSize.width / 2,
        center.dy + math.sin(angle) * radius * 0.72 - wordSize.height / 2,
      );
      final Rect rect = Rect.fromLTWH(
        candidate.dx,
        candidate.dy,
        wordSize.width,
        wordSize.height,
      ).inflate(3);

      if (bounds.contains(rect.topLeft) &&
          bounds.contains(rect.bottomRight) &&
          !_overlaps(rect, placed)) {
        return candidate;
      }
      angle += angleStep;
      radius += radiusStep * 0.08;
    }
    return null;
  }

  bool _overlaps(Rect rect, List<_PlacedWord> placed) {
    for (final _PlacedWord item in placed) {
      if (rect.overlaps(item.rect)) {
        return true;
      }
    }
    return false;
  }

  @override
  bool shouldRepaint(covariant _CityWordCloudPainter oldDelegate) {
    return oldDelegate.words != words;
  }
}
