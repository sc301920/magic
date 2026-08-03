import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'permission_rationale.dart';

class DeviceLocationException implements Exception {
  DeviceLocationException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 获取设备当前位置；未授权时会先弹出用途说明并请求权限。
Future<Position> getCurrentDevicePosition(BuildContext context) async {
  final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    throw DeviceLocationException('请先开启系统定位服务');
  }

  LocationPermission permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    if (!context.mounted) {
      throw DeviceLocationException('未授予位置权限');
    }
    final bool proceed = await showPermissionRationale(
      context,
      title: '位置权限',
      message: '需要访问您的位置，以便在地图上定位到您当前所在位置。',
    );
    if (!proceed) {
      throw DeviceLocationException('未授予位置权限');
    }
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied) {
    throw DeviceLocationException('未授予位置权限');
  }
  if (permission == LocationPermission.deniedForever) {
    throw DeviceLocationException('位置权限已被永久拒绝，请在系统设置中开启');
  }

  return Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 12),
    ),
  );
}

/// 静默尝试获取定位：无权限或不支持时返回 `null`（不弹用途说明）。
Future<Position?> tryGetCurrentDevicePosition({
  bool requestIfDenied = true,
}) async {
  try {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && requestIfDenied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
  } catch (_) {
    return null;
  }
}

Future<void> openLocationSettings() => Geolocator.openAppSettings();
