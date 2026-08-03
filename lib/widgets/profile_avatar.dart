import 'package:flutter/material.dart';

import 'app_dialogs.dart';

/// 默认用户头像资源（无自定义头像时使用）。
const String kDefaultAvatarAsset = 'assets/avatars/default_avatar.png';

/// 预设头像（演示；生产环境 avatar_url 可换为 Storage URL）。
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
    if (key == null || key.isEmpty) {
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
  });

  final String? avatarUrl;
  final String displayName;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final String? presetKey = _presetKeyFromUrl(avatarUrl);
    final AvatarOption option = AvatarPresets.resolve(presetKey);

    final Widget avatar = option.hasAsset
        ? CircleAvatar(
            radius: radius,
            backgroundColor: Colors.white,
            backgroundImage: AssetImage(option.assetPath!),
          )
        : CircleAvatar(
            radius: radius,
            backgroundColor: option.color,
            child: Icon(option.icon, color: Colors.white, size: radius),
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

  static String? _presetKeyFromUrl(String? avatarUrl) {
    if (avatarUrl == null || !avatarUrl.startsWith('preset:')) {
      return null;
    }
    return avatarUrl.substring('preset:'.length);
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
                        ? AppTheme.accent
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
