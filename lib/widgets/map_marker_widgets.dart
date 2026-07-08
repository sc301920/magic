import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/travel_city.dart';
import '../map/travel_map_overlays.dart';

class VisitedCityMarker extends StatelessWidget {
  const VisitedCityMarker({
    super.key,
    required this.city,
    required this.onTap,
  });

  final TravelCity city;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xF9FFFFFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD8E8F8)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              city.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF5B3D22),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          const Icon(
            Icons.location_on_rounded,
            size: 18,
            color: Color(0xFFEB8A4A),
          ),
        ],
      ),
    );
  }
}

class ProvinceCapitalMarker extends StatelessWidget {
  const ProvinceCapitalMarker({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: <Widget>[
        const DecoratedBox(
          decoration: BoxDecoration(
            color: Color(0xFFFFC84A),
            shape: BoxShape.circle,
          ),
          child: SizedBox(width: 8, height: 8),
        ),
        Positioned(
          left: 72,
          right: 0,
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF6B563C),
            ),
          ),
        ),
      ],
    );
  }
}

class CityNameLabel extends StatelessWidget {
  const CityNameLabel({
    super.key,
    required this.name,
    this.onTap,
    this.isSelected = false,
  });

  final String name;
  final VoidCallback? onTap;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        name,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
          color:
              isSelected ? const Color(0xFF2D4E73) : const Color(0xFF3E4B59),
        ),
      ),
    );
  }
}

class DistrictNameLabel extends StatelessWidget {
  const DistrictNameLabel({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Text(
      name,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 9,
        fontWeight: FontWeight.w500,
        color: Color(0xFF4A5D6E),
      ),
    );
  }
}

class AnimatedRouteLayer extends StatelessWidget {
  const AnimatedRouteLayer({
    super.key,
    required this.animation,
    required this.points,
  });

  final Animation<double> animation;
  final List<LatLng> points;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (BuildContext context, Widget? child) {
        final List<LatLng> visiblePoints =
            TravelMapOverlayBuilder.visibleRoutePoints(points, animation.value);
        if (visiblePoints.length < 2) {
          return const SizedBox.shrink();
        }

        return PolylineLayer(
          polylines: <Polyline>[
            Polyline(
              points: visiblePoints,
              strokeWidth: 7.2,
              color: const Color(0x332196F3),
            ),
            Polyline(
              points: visiblePoints,
              strokeWidth: 4.2,
              color: const Color(0xFF1E88E5),
            ),
          ],
        );
      },
    );
  }
}
