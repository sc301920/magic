import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'app_dialogs.dart';

/// 默认用户头像资源（无自定义头像时使用）。
const String kDefaultAvatarAsset = 'assets/avatars/default_avatar.png';

/// 预设头像（兼容旧数据；新流程以相册自定义头像为主）。
class AvatarPresets {
  const AvatarPresets._();

  static const String defaultKey = 'default';

  static const List<AvatarOption> options = <AvatarOption>[
    AvatarOption(
      key: defaultKey,
      icon: Icons.landscape_outlined,
      color: Color(0xFFE8F2FB),
      assetPath: kDefaultAvatarAsset,
    ),
    AvatarOption(key: 'globe', icon: Icons.public, color: Color(0xFF21638D)),
    AvatarOption(key: 'sunset', icon: Icons.wb_twilight, color: Color(0xFFFFB74D)),
    AvatarOption(key: 'mountain', icon: Icons.landscape, color: Color(0xFF66BB6A)),
    AvatarOption(key: 'camera', icon: Icons.photo_camera, color: Color(0xFF8E6BBE)),
    AvatarOption(key: 'compass', icon: Icons.explore, color: Color(0xFFEF5350)),
    AvatarOption(key: 'pin', icon: Icons.location_on, color: Color(0xFF42A5F5)),
  ];

  static AvatarOption get defaultOption => options.first;

  static AvatarOption resolve(String? key) {
    if (key == null || key.isEmpty || key == defaultKey) {
      return defaultOption;
    }
    return options.firstWhere(
      (AvatarOption o) => o.key == key,
      orElse: () => defaultOption,
    );
  }
}

class AvatarOption {
  const AvatarOption({
    required this.key,
    required this.icon,
    required this.color,
    this.assetPath,
  });

  final String key;
  final IconData icon;
  final Color color;
  final String? assetPath;

  String get storageKey => 'preset:$key';

  bool get hasAsset => assetPath != null;
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.avatarUrl,
    required this.displayName,
    this.radius = 28,
    this.onTap,
    this.imageBytes,
  });

  final String? avatarUrl;
  final String displayName;
  final double radius;
  final VoidCallback? onTap;
  /// 自定义头像字节；为空时展示默认插画。
  final Uint8List? imageBytes;

  @override
  Widget build(BuildContext context) {
    final Uint8List? bytes = imageBytes ?? AuthService.instance.avatarBytes;
    final bool useCustom = bytes != null &&
        bytes.isNotEmpty &&
        _isCustomAvatarUrl(avatarUrl ?? AuthService.instance.user?.avatarUrl);

    final Widget avatar = useCustom
        ? CircleAvatar(
            radius: radius,
            backgroundColor: Colors.white,
            backgroundImage: MemoryImage(bytes!),
          )
        : CircleAvatar(
            radius: radius,
            backgroundColor: Colors.white,
            backgroundImage: const AssetImage(kDefaultAvatarAsset),
          );

    if (onTap == null) {
      return avatar;
    }
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: avatar,
    );
  }

  static bool _isCustomAvatarUrl(String? avatarUrl) {
    if (avatarUrl == null || avatarUrl.trim().isEmpty) {
      return false;
    }
    if (avatarUrl.startsWith('preset:')) {
      return false;
    }
    return true;
  }
}

Future<String?> showAvatarPickerSheet(BuildContext context, {String? currentKey}) {
  return AppDialogs.sheet<String>(
    context,
    title: '选择头像',
    icon: Icons.face_outlined,
    child: Builder(
      builder: (BuildContext ctx) {
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          alignment: WrapAlignment.center,
          children: AvatarPresets.options.map((AvatarOption option) {
            final bool selected = option.key == currentKey;
            return InkWell(
              onTap: () => Navigator.pop(ctx, option.key),
              customBorder: const CircleBorder(),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? AppTheme.primary
                        : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      option.hasAsset ? Colors.white : option.color,
                  backgroundImage: option.hasAsset
                      ? AssetImage(option.assetPath!)
                      : null,
                  child: option.hasAsset
                      ? null
                      : Icon(option.icon, color: Colors.white),
                ),
              ),
            );
          }).toList(),
        );
      },
    ),
  );
}

String? avatarKeyFromUrl(String? avatarUrl) {
  if (avatarUrl == null || !avatarUrl.startsWith('preset:')) {
    return null;
  }
  return avatarUrl.substring('preset:'.length);
}
