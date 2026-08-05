import 'package:flutter/material.dart';

import '../widgets/app_dialogs.dart';

/// 帮助与反馈。
class HelpFeedbackPage extends StatefulWidget {
  const HelpFeedbackPage({super.key});

  @override
  State<HelpFeedbackPage> createState() => _HelpFeedbackPageState();
}

class _HelpFeedbackPageState extends State<HelpFeedbackPage> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  static const List<_FaqSection> _sections = <_FaqSection>[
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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

  Future<void> _openFeedback() async {
    final TextEditingController content = TextEditingController();
    final String? submitted = await AppDialogs.dialog<String>(
      context,
      title: '意见反馈',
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
    if (!mounted) {
      return;
    }
    if (submitted == null) {
      return;
    }
    if (submitted.isEmpty) {
      AppDialogs.tip(context, '请填写反馈内容');
      return;
    }
    AppDialogs.tip(context, '感谢反馈，我们已收到');
  }

  @override
  Widget build(BuildContext context) {
    final List<_FaqSection> sections = _filteredSections;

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
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
        children: <Widget>[
          _SearchField(
            controller: _searchCtrl,
            onChanged: (String v) => setState(() => _query = v),
          ),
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
              _FaqSectionCard(
                section: sections[i],
                onTapItem: _openFaq,
              ),
            ],
          const SizedBox(height: 16),
          _FeedbackEntry(onTap: _openFeedback),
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
      ),
    );
  }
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
    return TextField(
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
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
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
              const Divider(height: 1, indent: 14, endIndent: 14, color: AppTheme.border),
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

class _FeedbackEntry extends StatelessWidget {
  const _FeedbackEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.border),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(
                  color: AppTheme.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_bubble_outline_rounded,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '意见反馈',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.title,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      '告诉我们你的建议，帮助自游记变得更好',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.muted,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
            ],
          ),
        ),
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
