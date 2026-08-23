import 'dart:async';

import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/feedback_api.dart';
import '../services/feedback_inbox_service.dart';
import '../services/help_api.dart';
import '../utils/auth_gate.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/profile_avatar.dart';

/// 帮助与反馈：帮助 FAQ / 我的反馈 双 Tab。
class HelpFeedbackPage extends StatefulWidget {
  const HelpFeedbackPage({
    super.key,
    this.initialTabIndex = 0,
  });

  /// 0 帮助 / 1 我的反馈。
  final int initialTabIndex;

  @override
  State<HelpFeedbackPage> createState() => _HelpFeedbackPageState();
}

class _HelpFeedbackPageState extends State<HelpFeedbackPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  final FeedbackApi _feedbackApi = FeedbackApi.instance;
  final HelpApi _helpApi = HelpApi.instance;
  List<FeedbackItem> _feedbacks = <FeedbackItem>[];
  bool _feedbackLoading = false;
  bool _feedbackFetching = false;
  String? _feedbackError;
  bool _feedbackLoadedOnce = false;

  List<_FaqSection> _sections = _fallbackSections;
  bool _helpLoading = false;

  static const List<_FaqSection> _fallbackSections = <_FaqSection>[
    _FaqSection(
      title: '常见问题',
      icon: Icons.help_outline_rounded,
      items: <_FaqItem>[
        _FaqItem(
          question: '如何点亮城市？',
          answer:
              '在首页地图点击城市区域，或使用搜索/语音添加。确认城市与出行信息后即可点亮，点亮后会在地图上显示足迹。',
        ),
        _FaqItem(
          question: '照片上传失败怎么办？',
          answer:
              '请检查网络连接，并确认照片格式为 JPEG/PNG/WebP。若仍失败，可稍后重试；会员套餐对照片数量有上限，达上限需升级或删除部分照片。',
        ),
        _FaqItem(
          question: '如何编辑已发布的游记？',
          answer:
              '在地图上点击已点亮城市进入详情页，可直接修改旅行随感、日期、同行人与精彩瞬间照片，修改后会自动保存。',
        ),
      ],
    ),
    _FaqSection(
      title: '足迹与点亮',
      icon: Icons.location_on_outlined,
      items: <_FaqItem>[
        _FaqItem(
          question: '定位不准确如何修正？',
          answer:
              '点亮时请选择正确的城市名称。若城市选错，可在详情中核对后重新添加正确城市；地图缩放后点击更精确的行政区更不易误选。',
        ),
        _FaqItem(
          question: '如何导入历史轨迹？',
          answer:
              '目前支持通过「AI 语音 / 文字整理」批量描述行程，或手动逐个点亮城市。完整轨迹文件导入功能后续版本会开放。',
        ),
      ],
    ),
    _FaqSection(
      title: '账号与数据',
      icon: Icons.manage_accounts_outlined,
      items: <_FaqItem>[
        _FaqItem(
          question: '如何导出我的旅行数据？',
          answer:
              '数据导出功能即将上线。当前可在各城市详情页查看与备份你的文字与照片；云端同步需登录账号。',
        ),
        _FaqItem(
          question: '账号注销流程说明',
          answer:
              '进入「我的 → 注销账号」，提交后进入冷静期，期间可撤销。冷静期结束后账号与关联数据将按规则清除，请谨慎操作。',
        ),
      ],
    ),
    _FaqSection(
      title: '会员特权',
      icon: Icons.workspace_premium_outlined,
      highlight: true,
      items: <_FaqItem>[
        _FaqItem(
          question: '会员有哪些专属权益？',
          answer:
              'Pro / Max 可提升每城照片上限、解锁更多海报模板与协作能力等。具体权益请在「开通会员」页查看对比。',
        ),
        _FaqItem(
          question: '如何管理自动续费？',
          answer:
              'iOS 请在系统「设置 → Apple ID → 订阅」中管理；Android 请在对应应用商店订阅页取消或更换方案。试用期内取消不会扣费。',
        ),
      ],
    ),
  ];

  static IconData _iconForSection(String title) {
    return switch (title) {
      '足迹与点亮' => Icons.location_on_outlined,
      '账号与数据' => Icons.manage_accounts_outlined,
      '会员特权' => Icons.workspace_premium_outlined,
      _ => Icons.help_outline_rounded,
    };
  }

  @override
  void initState() {
    super.initState();
    final int initial =
        widget.initialTabIndex.clamp(0, 1);
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initial,
    );
    _tabController.addListener(_onTabChanged);
    _loadHelp();
    if (initial == 1) {
      _ensureFeedbackLoaded();
    }
  }

  Future<void> _loadHelp() async {
    setState(() => _helpLoading = true);
    try {
      final List<HelpFaqSection> remote = await _helpApi.listFaqs();
      if (!mounted || remote.isEmpty) {
        return;
      }
      setState(() {
        _sections = remote
            .map(
              (HelpFaqSection s) => _FaqSection(
                title: s.title,
                icon: _iconForSection(s.title),
                highlight: s.title == '会员特权',
                items: s.items
                    .map(
                      (HelpFaqItem e) => _FaqItem(
                        question: e.question,
                        answer: e.answer,
                      ),
                    )
                    .toList(),
              ),
            )
            .toList();
      });
    } catch (_) {
      // 保留本地 fallback
    } finally {
      if (mounted) {
        setState(() => _helpLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabController.indexIsChanging) {
      return;
    }
    if (_tabController.index == 1) {
      _ensureFeedbackLoaded();
    }
  }

  Future<void> _ensureFeedbackLoaded({bool force = false}) async {
    if (!AuthService.instance.isLoggedIn) {
      setState(() {
        _feedbacks = <FeedbackItem>[];
        _feedbackError = null;
        _feedbackLoading = false;
        _feedbackLoadedOnce = true;
      });
      return;
    }
    if (_feedbackFetching) {
      return;
    }
    if (_feedbackLoadedOnce && !force) {
      return;
    }
    _feedbackFetching = true;
    setState(() {
      _feedbackLoading = true;
      _feedbackError = null;
    });
    try {
      final List<FeedbackItem> items = await _feedbackApi.listMine();
      if (!mounted) {
        return;
      }
      setState(() {
        _feedbacks = items;
        _feedbackLoadedOnce = true;
      });
    } on FeedbackException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _feedbackError = e.message;
        _feedbackLoadedOnce = true;
      });
    } finally {
      _feedbackFetching = false;
      if (mounted) {
        setState(() {
          _feedbackLoading = false;
        });
      }
    }
  }

  List<_FaqSection> get _filteredSections {
    final String q = _query.trim().toLowerCase();
    if (q.isEmpty) {
      return _sections;
    }
    final List<_FaqSection> out = <_FaqSection>[];
    for (final _FaqSection section in _sections) {
      final List<_FaqItem> items = section.items
          .where(
            (_FaqItem e) =>
                e.question.toLowerCase().contains(q) ||
                e.answer.toLowerCase().contains(q),
          )
          .toList();
      if (items.isNotEmpty) {
        out.add(
          _FaqSection(
            title: section.title,
            icon: section.icon,
            highlight: section.highlight,
            items: items,
          ),
        );
      }
    }
    return out;
  }

  Future<void> _openFaq(_FaqItem item) async {
    await AppDialogs.alert(
      context,
      title: item.question,
      message: item.answer,
    );
  }

  Future<void> _submitFeedback() async {
    if (!await AuthGate.requireLogin(context)) {
      return;
    }
    if (!mounted) {
      return;
    }
    final TextEditingController content = TextEditingController();
    final String? submitted = await AppDialogs.dialog<String>(
      context,
      title: '提交反馈',
      content: TextField(
        controller: content,
        maxLines: 5,
        maxLength: 500,
        decoration: InputDecoration(
          hintText: '说说你的建议或遇到的问题…',
          filled: true,
          fillColor: AppTheme.surfaceMuted,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: AppDialogs.cancelButtonStyle,
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, content.text.trim()),
          style: AppDialogs.primaryButtonStyle,
          child: const Text('提交'),
        ),
      ],
    );
    content.dispose();
    if (!mounted || submitted == null) {
      return;
    }
    if (submitted.isEmpty) {
      AppDialogs.tip(context, '请填写反馈内容');
      return;
    }
    try {
      final FeedbackItem created = await _feedbackApi.create(submitted);
      if (!mounted) {
        return;
      }
      setState(() {
        _feedbacks = <FeedbackItem>[created, ..._feedbacks];
        _feedbackLoadedOnce = true;
      });
      AppDialogs.tip(context, '感谢反馈，我们已收到');
    } on FeedbackException catch (e) {
      if (mounted) {
        AppDialogs.tip(context, e.message);
      }
    }
  }

  Future<void> _openFeedbackDetail(FeedbackItem item) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FeedbackDetailPage(feedbackId: item.id, initial: item),
      ),
    );
    if (!mounted) {
      return;
    }
    // 详情内才会 markRead；返回后刷新列表项红点与底部角标
    await _ensureFeedbackLoaded(force: true);
    await FeedbackInboxService.instance.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.surfaceMuted,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceMuted,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppTheme.title,
        title: const Text(
          '帮助与反馈',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.title,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 42,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.border),
                boxShadow: AppTheme.cardShadow,
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: AppTheme.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                labelColor: Colors.white,
                unselectedLabelColor: AppTheme.subtitle,
                labelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const <Widget>[
                  Tab(text: '帮助'),
                  Tab(text: '反馈'),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          _HelpTab(
            searchCtrl: _searchCtrl,
            query: _query,
            onQueryChanged: (String v) => setState(() => _query = v),
            sections: _filteredSections,
            onOpenFaq: _openFaq,
          ),
          _FeedbackTab(
            loading: _feedbackLoading ||
                (!_feedbackLoadedOnce && AuthService.instance.isLoggedIn),
            error: _feedbackError,
            items: _feedbacks,
            loggedIn: AuthService.instance.isLoggedIn,
            onRefresh: () => _ensureFeedbackLoaded(force: true),
            onLogin: () async {
              if (await AuthGate.requireLogin(context) && mounted) {
                await _ensureFeedbackLoaded(force: true);
              }
            },
            onOpenDetail: _openFeedbackDetail,
            onSubmit: _submitFeedback,
          ),
        ],
      ),
    );
  }
}

class _HelpTab extends StatelessWidget {
  const _HelpTab({
    required this.searchCtrl,
    required this.query,
    required this.onQueryChanged,
    required this.sections,
    required this.onOpenFaq,
  });

  final TextEditingController searchCtrl;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final List<_FaqSection> sections;
  final ValueChanged<_FaqItem> onOpenFaq;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: <Widget>[
        _SearchField(controller: searchCtrl, onChanged: onQueryChanged),
        const SizedBox(height: 16),
        if (sections.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                '没有找到相关问题，试试换个关键词',
                style: TextStyle(color: AppTheme.muted),
              ),
            ),
          )
        else
          for (int i = 0; i < sections.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 12),
            _FaqSectionCard(section: sections[i], onTapItem: onOpenFaq),
          ],
        const SizedBox(height: 28),
        const Text(
          '自游记 v1.0.0',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: AppTheme.muted),
        ),
        const SizedBox(height: 4),
        const Text(
          '© 自游记 Travel Album',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppTheme.muted),
        ),
      ],
    );
  }
}

class _FeedbackTab extends StatelessWidget {
  const _FeedbackTab({
    required this.loading,
    required this.error,
    required this.items,
    required this.loggedIn,
    required this.onRefresh,
    required this.onLogin,
    required this.onOpenDetail,
    required this.onSubmit,
  });

  final bool loading;
  final String? error;
  final List<FeedbackItem> items;
  final bool loggedIn;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLogin;
  final ValueChanged<FeedbackItem> onOpenDetail;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Expanded(
          child: !loggedIn
              ? _FeedbackLoginGate(onLogin: onLogin)
              : loading && items.isEmpty
                  ? const _FeedbackLoading()
                  : error != null && items.isEmpty
                      ? _FeedbackError(message: error!, onRetry: onRefresh)
                      : RefreshIndicator(
                          onRefresh: onRefresh,
                          child: items.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    48,
                                    16,
                                    24,
                                  ),
                                  children: const <Widget>[
                                    Icon(
                                      Icons.chat_bubble_outline_rounded,
                                      size: 48,
                                      color: AppTheme.muted,
                                    ),
                                    SizedBox(height: 12),
                                    Text(
                                      '还没有反馈记录',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.title,
                                      ),
                                    ),
                                    SizedBox(height: 6),
                                    Text(
                                      '点击下方按钮告诉我们你的建议或问题',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: AppTheme.muted,
                                      ),
                                    ),
                                  ],
                                )
                              : ListView.separated(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    8,
                                    16,
                                    16,
                                  ),
                                  itemCount: items.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 10),
                                  itemBuilder:
                                      (BuildContext context, int index) {
                                    final FeedbackItem item = items[index];
                                    return _FeedbackListTile(
                                      item: item,
                                      onTap: () => onOpenDetail(item),
                                    );
                                  },
                                ),
                        ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onSubmit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accent,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: const Text(
                  '提交反馈',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedbackLoading extends StatelessWidget {
  const _FeedbackLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.6),
          ),
          SizedBox(height: 14),
          Text(
            '加载反馈中…',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackLoginGate extends StatelessWidget {
  const _FeedbackLoginGate({required this.onLogin});

  final Future<void> Function() onLogin;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.lock_outline_rounded,
              size: 44,
              color: AppTheme.muted,
            ),
            const SizedBox(height: 12),
            const Text(
              '登录后查看你的反馈记录',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.title,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '提交与回复都会同步到你的账号',
              style: TextStyle(fontSize: 13, color: AppTheme.muted),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onLogin,
              style: AppDialogs.primaryButtonStyle,
              child: const Text('去登录'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackError extends StatelessWidget {
  const _FeedbackError({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onRetry,
              style: AppDialogs.primaryButtonStyle,
              child: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackListTile extends StatelessWidget {
  const _FeedbackListTile({
    required this.item,
    required this.onTap,
  });

  final FeedbackItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool replied = item.hasReply;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: replied
                                  ? const Color(0xFFE8F5E9)
                                  : AppTheme.primarySoft,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item.statusLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: replied
                                    ? const Color(0xFF2E7D32)
                                    : AppTheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _formatDateTime(item.createdAt),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.muted,
                            ),
                          ),
                          if (item.hasUnreadStaffReply) ...<Widget>[
                            const Spacer(),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFA5151),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: AppTheme.title,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (replied) ...<Widget>[
                        const SizedBox(height: 6),
                        Text(
                          '客服：${item.previewReply}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.subtitle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

/// 反馈详情：我的内容 + 客服回复。
class FeedbackDetailPage extends StatefulWidget {
  const FeedbackDetailPage({
    super.key,
    required this.feedbackId,
    this.initial,
  });

  final String feedbackId;
  final FeedbackItem? initial;

  @override
  State<FeedbackDetailPage> createState() => _FeedbackDetailPageState();
}

class _FeedbackDetailPageState extends State<FeedbackDetailPage> {
  FeedbackItem? _item;
  bool _loading = true;
  bool _sending = false;
  String? _error;
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _item = widget.initial;
    _load();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _item == null;
      _error = null;
    });
    try {
      final FeedbackItem fresh =
          await FeedbackApi.instance.getMine(widget.feedbackId);
      try {
        await FeedbackApi.instance.markRead(widget.feedbackId);
        // 只按服务端未读数刷新；有其他未读时红点应保留
        await FeedbackInboxService.instance.refresh();
      } catch (_) {
        // 已读标记失败不影响详情展示
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _item = fresh;
        _loading = false;
      });
      _scrollToBottom();
    } on FeedbackException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) {
        return;
      }
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendFollowUp() async {
    final String text = _inputCtrl.text.trim();
    if (text.isEmpty || _sending) {
      return;
    }
    setState(() => _sending = true);
    try {
      final FeedbackItem updated =
          await FeedbackApi.instance.append(widget.feedbackId, text);
      if (!mounted) {
        return;
      }
      _inputCtrl.clear();
      setState(() {
        _item = updated;
        _sending = false;
      });
      _scrollToBottom();
      AppDialogs.tip(context, '已发送，我们会尽快回复');
    } on FeedbackException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() => _sending = false);
      AppDialogs.tip(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FeedbackItem? item = _item;
    final List<FeedbackMessage> timeline =
        item?.timeline ?? const <FeedbackMessage>[];
    final bool canContinue = item?.canContinue ?? false;
    const Color wxBg = Color(0xFFEDEDED);

    return Scaffold(
      backgroundColor: wxBg,
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F7),
        surfaceTintColor: Colors.transparent,
        elevation: 0.5,
        shadowColor: const Color(0x22000000),
        foregroundColor: AppTheme.title,
        title: Column(
          children: <Widget>[
            const Text(
              '反馈详情',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
            ),
            if (item != null)
              Text(
                item.statusLabel,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.muted,
                ),
              ),
          ],
        ),
        centerTitle: true,
      ),
      body: _loading && item == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && item == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _load,
                        style: AppDialogs.primaryButtonStyle,
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                        itemCount: timeline.length,
                        itemBuilder: (BuildContext context, int index) {
                          final FeedbackMessage msg = timeline[index];
                          final bool showTime = index == 0 ||
                              timeline[index]
                                      .createdAt
                                      .difference(
                                        timeline[index - 1].createdAt,
                                      )
                                      .inMinutes
                                      .abs() >=
                                  5;
                          return _ChatBubble(
                            message: msg,
                            showTime: showTime,
                          );
                        },
                      ),
                    ),
                    if (!item!.hasReply)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
                        child: Text(
                          '客服暂未回复，请耐心等待。你也可以补充说明。',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: AppTheme.muted,
                          ),
                        ),
                      ),
                    SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                        color: const Color(0xFFF7F7F7),
                        child: canContinue
                            ? Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: <Widget>[
                                  Expanded(
                                    child: TextField(
                                      controller: _inputCtrl,
                                      minLines: 1,
                                      maxLines: 4,
                                      maxLength: 500,
                                      style: const TextStyle(fontSize: 16),
                                      decoration: InputDecoration(
                                        hintText: '继续反馈…',
                                        hintStyle: const TextStyle(
                                          color: Color(0xFFB2B2B2),
                                          fontSize: 16,
                                        ),
                                        counterText: '',
                                        filled: true,
                                        fillColor: Colors.white,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          borderSide: BorderSide.none,
                                        ),
                                      ),
                                      onChanged: (_) => setState(() {}),
                                      onSubmitted: (_) => _sendFollowUp(),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    height: 36,
                                    child: FilledButton(
                                      onPressed: _sending ||
                                              _inputCtrl.text.trim().isEmpty
                                          ? null
                                          : _sendFollowUp,
                                      style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF07C160),
                                        disabledBackgroundColor:
                                            const Color(0xFFB2E0C4),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                        ),
                                        minimumSize: const Size(56, 36),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                      ),
                                      child: _sending
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            )
                                          : const Text(
                                              '发送',
                                              style: TextStyle(fontSize: 15),
                                            ),
                                    ),
                                  ),
                                ],
                              )
                            : const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8),
                                child: Center(
                                  child: Text(
                                    '该反馈已关闭，无法继续回复',
                                    style: TextStyle(color: AppTheme.muted),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

/// 左右对话气泡：尽量贴近微信会话样式。
class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.message,
    this.showTime = true,
  });

  final FeedbackMessage message;
  final bool showTime;

  static const Color _wxGreen = Color(0xFF95EC69);

  @override
  Widget build(BuildContext context) {
    final bool mine = message.isMine;
    final AuthService auth = AuthService.instance;
    final Widget avatar = mine
        ? ProfileAvatar(
            avatarUrl: auth.user?.avatarUrl,
            displayName: auth.user?.displayName ?? '我',
            radius: 20,
            imageBytes: auth.avatarBytes,
          )
        : const _StaffAvatar(radius: 20);

    final Widget bubbleBody = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.62,
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: mine ? _wxGreen : Colors.white,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        message.content,
        style: const TextStyle(
          fontSize: 16,
          height: 1.4,
          color: Color(0xFF191919),
        ),
      ),
    );

    final Widget bubbleWithTail = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: mine
          ? <Widget>[
              bubbleBody,
              CustomPaint(
                size: const Size(6, 12),
                painter: _BubbleTailPainter(color: _wxGreen, pointRight: true),
              ),
            ]
          : <Widget>[
              CustomPaint(
                size: const Size(6, 12),
                painter: _BubbleTailPainter(
                  color: Colors.white,
                  pointRight: false,
                ),
              ),
              bubbleBody,
            ],
    );

    final Widget content = Column(
      crossAxisAlignment:
          mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        if (!mine)
          const Padding(
            padding: EdgeInsets.only(left: 2, bottom: 4),
            child: Text(
              '客服',
              style: TextStyle(fontSize: 12, color: Color(0xFFB2B2B2)),
            ),
          ),
        bubbleWithTail,
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: <Widget>[
          if (showTime)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _formatDateTime(message.createdAt),
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFB2B2B2),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment:
                mine ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: mine
                ? <Widget>[
                    Flexible(child: content),
                    const SizedBox(width: 8),
                    avatar,
                  ]
                : <Widget>[
                    avatar,
                    const SizedBox(width: 8),
                    Flexible(child: content),
                  ],
          ),
        ],
      ),
    );
  }
}

class _BubbleTailPainter extends CustomPainter {
  _BubbleTailPainter({required this.color, required this.pointRight});

  final Color color;
  final bool pointRight;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;
    final Path path = Path();
    if (pointRight) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, size.height * 0.35)
        ..lineTo(0, size.height * 0.7)
        ..close();
    } else {
      path
        ..moveTo(size.width, 0)
        ..lineTo(0, size.height * 0.35)
        ..lineTo(size.width, size.height * 0.7)
        ..close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointRight != pointRight;
}

class _StaffAvatar extends StatelessWidget {
  const _StaffAvatar({this.radius = 20});

  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE8F5E9),
      child: Icon(
        Icons.support_agent_rounded,
        size: radius + 2,
        color: const Color(0xFF07C160),
      ),
    );
  }
}

String _formatDateTime(DateTime dt) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${dt.year}-${two(dt.month)}-${two(dt.day)} '
      '${two(dt.hour)}:${two(dt.minute)}';
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppTheme.cardShadow,
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: '搜索常见问题…',
          hintStyle: const TextStyle(color: AppTheme.muted, fontSize: 14),
          prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.muted),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppTheme.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppTheme.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: AppTheme.primary, width: 1.2),
          ),
        ),
      ),
    );
  }
}

class _FaqSectionCard extends StatelessWidget {
  const _FaqSectionCard({
    required this.section,
    required this.onTapItem,
  });

  final _FaqSection section;
  final ValueChanged<_FaqItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
        gradient: section.highlight
            ? const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: <Color>[
                  Colors.white,
                  Color(0xFFF3F8FC),
                ],
              )
            : null,
        boxShadow: AppTheme.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: AppTheme.primarySoft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    section.icon,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  section.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.title,
                  ),
                ),
              ],
            ),
          ),
          for (int i = 0; i < section.items.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(
                height: 1,
                indent: 14,
                endIndent: 14,
                color: AppTheme.border,
              ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => onTapItem(section.items[i]),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          section.items[i].question,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.title,
                            height: 1.35,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey.shade400,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _FaqSection {
  const _FaqSection({
    required this.title,
    required this.icon,
    required this.items,
    this.highlight = false,
  });

  final String title;
  final IconData icon;
  final List<_FaqItem> items;
  final bool highlight;
}

class _FaqItem {
  const _FaqItem({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}
