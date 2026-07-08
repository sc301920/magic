import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../models/travel_city.dart';
import '../widgets/app_dialogs.dart';

/// 全屏查看旅行照片，支持缩放与删除。
class PhotoViewerPage extends StatelessWidget {
  const PhotoViewerPage({
    super.key,
    required this.photo,
    required this.accessToken,
    this.canDelete = true,
    this.onDelete,
  });

  final LocationPhoto photo;
  final String? accessToken;
  final bool canDelete;
  final Future<void> Function()? onDelete;

  static Future<void> open(
    BuildContext context, {
    required LocationPhoto photo,
    required String? accessToken,
    bool canDelete = true,
    Future<void> Function()? onDelete,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerPage(
          photo: photo,
          accessToken: accessToken,
          canDelete: canDelete,
          onDelete: onDelete,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String url = ApiConfig.uri(photo.url).toString();
    final Map<String, String> headers = <String, String>{
      if (accessToken != null && accessToken!.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('查看照片'),
        actions: <Widget>[
          if (canDelete && onDelete != null)
            IconButton(
              tooltip: '删除',
              onPressed: () async {
                final bool? ok = await AppDialogs.confirm(
                  context,
                  title: '删除这张照片？',
                  message: '删除后无法恢复。',
                  confirmLabel: '删除',
                  destructive: true,
                );
                if (ok != true || !context.mounted) {
                  return;
                }
                await onDelete!();
                if (context.mounted) {
                  Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 4,
          child: Image.network(
            url,
            headers: headers,
            fit: BoxFit.contain,
            loadingBuilder: (
              BuildContext context,
              Widget child,
              ImageChunkEvent? progress,
            ) {
              if (progress == null) {
                return child;
              }
              return const Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(color: Colors.white),
              );
            },
            errorBuilder: (_, __, ___) => const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                '图片加载失败',
                style: TextStyle(color: Colors.white70),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
