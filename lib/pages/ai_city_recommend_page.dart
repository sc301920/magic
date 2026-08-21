import 'package:flutter/material.dart';

import '../services/ai_city_recommend_api.dart';
import '../services/city_recommend_service.dart';
import '../models/travel_city.dart';
import '../widgets/ai_recommend_loading.dart';
import '../widgets/app_dialogs.dart';
import 'ai_city_recommend_detail_page.dart';

/// AI 推荐下一站：加载后直达详情轮播（一次 3 个）。
class AiCityRecommendPage extends StatefulWidget {
  const AiCityRecommendPage({
    super.key,
    required this.visited,
    required this.wishlist,
    this.onFocusCity,
  });

  final List<TravelCity> visited;
  final List<TravelCity> wishlist;
  final ValueChanged<TravelCity>? onFocusCity;

  static const Color navy = AppTheme.primary;
  static const Color primary = AppTheme.primary;
  static const Color muted = Color(0xFF8A94A0);
  static const Color pageBg = Color(0xFFF5F7FA);

  @override
  State<AiCityRecommendPage> createState() => _AiCityRecommendPageState();
}

class _AiCityRecommendPageState extends State<AiCityRecommendPage> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAndOpen();
  }

  Future<void> _loadAndOpen() async {
    setState(() {
      _error = null;
    });
    try {
      final AiRecommendResult result =
          await AiCityRecommendApi.instance.recommend(
        visited: widget.visited,
        wishlist: widget.wishlist,
      );
      if (!mounted) {
        return;
      }
      final List<CityRecommendation> items = result.items;
      if (items.isEmpty) {
        setState(() {
          _error = '暂时没有可推荐的城市，去点亮更多足迹后再来看看吧。';
        });
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AiCityRecommendDetailPage(
            recommendations: items,
            visited: widget.visited,
            wishlist: widget.wishlist,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = '推荐失败，请稍后重试';
      });
      AppDialogs.tip(context, '推荐失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AiCityRecommendPage.pageBg,
      appBar: AppBar(
        backgroundColor: AiCityRecommendPage.pageBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
        ),
        title: const Text(
          'AI 推荐',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AiCityRecommendPage.navy,
          ),
        ),
        centerTitle: true,
      ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: AiCityRecommendPage.muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _loadAndOpen,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.accent,
                      ),
                      child: const Text('再试一次'),
                    ),
                  ],
                ),
              ),
            )
          : const AiRecommendLoadingView(
              primary: AiCityRecommendPage.primary,
              navy: AiCityRecommendPage.navy,
              muted: AiCityRecommendPage.muted,
            ),
    );
  }
}
