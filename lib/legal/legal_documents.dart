import 'package:flutter/material.dart';

import '../widgets/app_dialogs.dart';

/// 法律文档类型。
enum LegalDocumentKind { privacyPolicy, userAgreement }

extension LegalDocumentKindX on LegalDocumentKind {
  String get title => switch (this) {
        LegalDocumentKind.privacyPolicy => '隐私政策',
        LegalDocumentKind.userAgreement => '用户协议',
      };

  String get subtitle => switch (this) {
        LegalDocumentKind.privacyPolicy => 'ZiYouJi Privacy Policy · v1.0',
        LegalDocumentKind.userAgreement => 'ZiYouJi Terms of Service · v1.0',
      };

  String get updatedAt => '2026-01-01';
}

/// 打开完整法律文档页（登录 / 注册 / 我的 / 首启共用）。
Future<void> openLegalDocument(
  BuildContext context,
  LegalDocumentKind kind,
) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      builder: (_) => LegalDocumentPage(kind: kind),
    ),
  );
}

/// 自游记隐私政策 / 用户协议全文页。
class LegalDocumentPage extends StatelessWidget {
  const LegalDocumentPage({super.key, required this.kind});

  final LegalDocumentKind kind;

  @override
  Widget build(BuildContext context) {
    final List<_LegalBlock> blocks = kind == LegalDocumentKind.privacyPolicy
        ? _privacyBlocks
        : _termsBlocks;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: Row(
                children: <Widget>[
                  IconButton(
                    tooltip: '返回',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  ),
                  Expanded(
                    child: Text(
                      kind.title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.title,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: <Widget>[
                  _DocHero(
                    title: '自游记 ${kind.title}',
                    subtitle: kind.subtitle,
                  ),
                  const SizedBox(height: 12),
                  _MetaTable(
                    rows: <(String, String)>[
                      ('产品名称', '自游记'),
                      ('运营主体', '【运营主体全称】'),
                      ('版本号', 'v1.0'),
                      ('发布 / 生效', kind.updatedAt),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...blocks.map(_LegalBlockView.new),
                  const SizedBox(height: 24),
                  Text(
                    '完整网页版见仓库 docs/legal/。未尽事宜依照国家相关法律法规执行。',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DocHero extends StatelessWidget {
  const _DocHero({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.primary, Color(0xFF4A90B8)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaTable extends StatelessWidget {
  const _MetaTable({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        children: <Widget>[
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, color: AppTheme.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: 88,
                    child: Text(
                      rows[i].$1,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.subtitle,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.title,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

enum _BlockType { notice, h2, h3, p, bullets }

class _LegalBlock {
  const _LegalBlock.notice(this.text)
      : type = _BlockType.notice,
        items = null;

  const _LegalBlock.h2(this.text)
      : type = _BlockType.h2,
        items = null;

  const _LegalBlock.h3(this.text)
      : type = _BlockType.h3,
        items = null;

  const _LegalBlock.p(this.text)
      : type = _BlockType.p,
        items = null;

  const _LegalBlock.bullets(this.items)
      : type = _BlockType.bullets,
        text = null;

  final _BlockType type;
  final String? text;
  final List<String>? items;
}

class _LegalBlockView extends StatelessWidget {
  const _LegalBlockView(this.block);

  final _LegalBlock block;

  @override
  Widget build(BuildContext context) {
    switch (block.type) {
      case _BlockType.notice:
        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF6E9),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF3D9A8)),
          ),
          child: Text(
            block.text!,
            style: const TextStyle(
              fontSize: 14,
              height: 1.65,
              color: Color(0xFF6B563C),
            ),
          ),
        );
      case _BlockType.h2:
        return Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(
                left: BorderSide(color: AppTheme.primary, width: 4),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                block.text!,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.title,
                  height: 1.35,
                ),
              ),
            ),
          ),
        );
      case _BlockType.h3:
        return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(
            block.text!,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppTheme.title,
            ),
          ),
        );
      case _BlockType.p:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            block.text!,
            style: const TextStyle(
              fontSize: 14,
              height: 1.7,
              color: Color(0xFF5A6570),
            ),
          ),
        );
      case _BlockType.bullets:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final String item in block.items!)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Padding(
                        padding: EdgeInsets.only(top: 7),
                        child: Icon(
                          Icons.circle,
                          size: 5,
                          color: AppTheme.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.65,
                            color: Color(0xFF5A6570),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
    }
  }
}

const List<_LegalBlock> _privacyBlocks = <_LegalBlock>[
  _LegalBlock.notice(
    '特别提示：请您在使用本应用前仔细阅读并充分理解本政策，特别是粗体相关条款。'
    '一旦您开始使用或点击同意，即表示您已理解并同意本政策；若不同意，请停止使用。',
  ),
  _LegalBlock.h2('1. 引言'),
  _LegalBlock.p(
    '【运营主体全称】作为自游记的运营者，深知个人信息对您的重要性，并会尽全力保护您的个人信息安全可靠。'
    '我们恪守权责一致、目的明确、选择同意、最小必要、确保安全、主体参与、公开透明等原则。',
  ),
  _LegalBlock.p(
    '本政策旨在帮助您了解：我们会收集哪些信息、为何收集、如何使用与保护，以及您如何管理这些信息。'
    '适用于自游记以 App、桌面端及后续可能推出的小程序、Web 等形式提供的全部产品与服务。',
  ),
  _LegalBlock.h2('2. 定义'),
  _LegalBlock.bullets(<String>[
    '个人信息：能够单独或与其他信息结合识别特定自然人身份或反映其活动情况的各种信息。',
    '个人敏感信息：包括行踪轨迹（精确定位）等一旦泄露易造成危害的信息。',
    '去标识化 / 匿名化：对个人信息进行技术处理，使其无法识别或关联特定自然人。',
  ]),
  _LegalBlock.h2('3. 我们如何收集和使用您的个人信息'),
  _LegalBlock.h3('3.1 账号注册与登录'),
  _LegalBlock.bullets(<String>[
    '收集手机号码用于创建账号、身份校验、登录及找回密码。',
    '通过短信验证码校验，并存储登录密码的加密哈希值（不可还原明文）。',
    '未登录可浏览演示数据；点亮城市、云端同步、订阅等需登录。',
    '可能记录登录日志（时间、IP、设备标识等）用于安全审计。',
  ]),
  _LegalBlock.h3('3.2 个人资料'),
  _LegalBlock.p('您可自愿设置昵称、头像；头像由您从相册选择上传。'),
  _LegalBlock.h3('3.3 旅行足迹与游记内容'),
  _LegalBlock.bullets(<String>[
    '收集您主动提交的城市信息、出行日期、同行人、感想、照片等，用于足迹地图、总览、时间线与成就。',
    '我们不会将您的照片用于广告投放或对外模型训练。',
  ]),
  _LegalBlock.h3('3.4 地图与定位信息（敏感信息）'),
  _LegalBlock.bullets(<String>[
    '为定位到我的位置、辅助识别所在城市等，可能获取精确 GPS 定位。',
    '仅在您开启权限并使用相关功能时收集；拒绝不影响手动点亮与浏览足迹。',
    '地图服务由高德等第三方提供，规则以其隐私政策为准。',
  ]),
  _LegalBlock.h3('3.5 相册与麦克风'),
  _LegalBlock.bullets(<String>[
    '添加照片、更换头像需相册权限（仅读取您主动选择的文件）。',
    '语音录入行程需麦克风权限；识别文本用于辅助填写，提交前可修改。',
  ]),
  _LegalBlock.h3('3.6 AI 辅助功能'),
  _LegalBlock.p(
    '「AI 推荐下一站」、语音行程解析等，会将足迹摘要、偏好或转写文本发送至 AI 服务处理；'
    '仅用于完成当次服务，并通过协议约束处理方不得超范围使用。',
  ),
  _LegalBlock.h3('3.7 会员与支付'),
  _LegalBlock.p(
    '开通会员时处理交易记录与套餐状态；支付由第三方支付渠道完成，'
    '我们不存储完整银行卡号等支付敏感信息。',
  ),
  _LegalBlock.h3('3.8 通知、反馈与安全'),
  _LegalBlock.bullets(<String>[
    '开启通知时可能收集推送标识；可随时在系统设置关闭。',
    '意见反馈会收集反馈内容、联系方式与必要账号信息。',
    '可能收集设备型号、系统版本、崩溃日志等用于安全保障与故障排查。',
  ]),
  _LegalBlock.h2('4. Cookie 与同类技术'),
  _LegalBlock.p(
    '为实现登录保持、偏好记忆与安全防护，可能使用本地存储与缓存。'
    '您可通过清除缓存或卸载应用删除相关数据。',
  ),
  _LegalBlock.h2('5. 委托处理、共享、转让与公开披露'),
  _LegalBlock.bullets(<String>[
    '可能委托云服务、短信、地图、AI、对象存储等处理必要信息，并协议约束用途。',
    '不会向第三方共享，除非基于您主动选择、实现功能所必需的 SDK，或法律法规要求。',
    '足迹与照片默认仅对您本人可见（您主动分享的除外）。',
  ]),
  _LegalBlock.h2('6. 存储与保护'),
  _LegalBlock.bullets(<String>[
    '境内收集的个人信息存储在中国境内。',
    '仅在实现目的所必需期限内保留；注销后删除或匿名化（法律另有规定除外）。',
    '采用 HTTPS 传输、密码不可逆加密、最小授权访问；发生安全事件将依法告知。',
  ]),
  _LegalBlock.h2('7. 未成年人保护'),
  _LegalBlock.p(
    '未成年人请在监护人陪同下阅读本政策并在同意后使用。'
    '如发现未经监护人同意收集儿童个人信息，将尽快删除。',
  ),
  _LegalBlock.h2('8. 您的权利'),
  _LegalBlock.bullets(<String>[
    '查阅与更正：在「我的」管理昵称、头像与足迹。',
    '删除：可删除足迹/照片，或请求删除个人信息。',
    '撤回同意：关闭定位/相册/麦克风/通知等系统权限。',
    '注销账号：通过「帮助与反馈」或联系客服申请。',
    '我们将在通常不超过 15 个工作日内响应请求。',
  ]),
  _LegalBlock.h2('9. 政策更新与联系我们'),
  _LegalBlock.p(
    '政策重大变更将通过应用内公告或弹窗通知。'
    '疑问可通过「我的 → 帮助与反馈」或【客服邮箱】联系我们。',
  ),
  _LegalBlock.h2('附录：第三方 SDK / 服务（摘要）'),
  _LegalBlock.bullets(<String>[
    '高德地图：地图展示与定位相关能力。',
    '短信服务商：注册/找回密码验证码。',
    'AI 服务商：城市推荐、语音行程解析。',
    '云服务 / 对象存储：头像与旅行照片、接口服务。',
    '系统分享 / 推送：您主动分享的内容、服务提醒。',
  ]),
];

const List<_LegalBlock> _termsBlocks = <_LegalBlock>[
  _LegalBlock.notice(
    '重要提示：当您点击「同意」或开始使用本应用，即表示您已阅读、理解并接受本协议全部内容。'
    '若不同意，请勿注册或使用。未成年人应在监护人同意及指导下使用。',
  ),
  _LegalBlock.h2('1. 协议范围与主体'),
  _LegalBlock.p(
    '本协议是您与【运营主体全称】之间就使用自游记及相关服务所订立的协议。'
    '《隐私政策》、会员规则等构成本协议不可分割的组成部分。',
  ),
  _LegalBlock.h2('2. 定义'),
  _LegalBlock.bullets(<String>[
    '用户 / 您：注册、登录、使用本应用的自然人。',
    '访客：未登录、仅浏览演示内容的使用者。',
    '足迹 / 点亮：将去过的城市标记到地图并保存旅行记录。',
    'UGC 内容：您上传的照片、文字、昵称、头像等。',
  ]),
  _LegalBlock.h2('3. 账号注册与管理'),
  _LegalBlock.bullets(<String>[
    '需以手机号注册并设置密码，信息应真实准确。',
    '请妥善保管账号密码；发现盗用请立即通知我们。',
    '可通过手机号 + 短信验证码找回或重置密码。',
    '可通过帮助反馈申请注销；注销后足迹与照片通常不可恢复。',
    '对违规、盗用或存在安全风险的账号，我们可采取限制、暂停或注销措施。',
  ]),
  _LegalBlock.h2('4. 服务内容'),
  _LegalBlock.p(
    '本应用提供地图足迹、城市点亮与游记、旅行总览与成就、想去清单、'
    'AI 推荐、语音辅助录入、会员权益等功能（以实际提供为准）。'
    '地图数据、AI 推荐与语音解析可能存在误差，仅供参考。'
    '部分地图能力依赖高德等第三方。',
  ),
  _LegalBlock.h2('5. 用户行为规范'),
  _LegalBlock.bullets(<String>[
    '不得发布违法违规、侵权、骚扰或垃圾信息。',
    '不得上传未经授权的他人可识别形象内容。',
    '不得破解、干扰、滥用接口或进行未授权访问。',
    '保证旅行记录与照片合法；我们有权对违规内容下架或删除。',
  ]),
  _LegalBlock.h2('6. 用户内容与知识产权'),
  _LegalBlock.p(
    '您对合法创作的 UGC 享有权利。为提供云同步与展示服务，您授予本平台免费、非独家许可以存储、备份、展示相关内容；'
    '删除内容或注销后该授权终止（依法留存除外）。'
    '本应用软件、界面、文案、商标等知识产权归本平台或权利人所有。',
  ),
  _LegalBlock.h2('7. 会员与付费'),
  _LegalBlock.p(
    '付费前请阅读权益与价格说明。除法律另有规定或我们另行承诺外，'
    '虚拟商品一经开通通常不支持退款；异常扣款请联系客服。',
  ),
  _LegalBlock.h2('8. 免责声明与责任限制'),
  _LegalBlock.bullets(<String>[
    '法律允许范围内，除依法应由我们承担的情形外，使用本应用产生的损失由用户自行承担。',
    '不对不可抗力、第三方服务故障、设备问题、用户违约，以及 AI/地图数据偏差导致的损失承担责任。',
    '服务按「现状」提供，不保证绝对不中断或完全满足所有期望。',
  ]),
  _LegalBlock.h2('9. 违约处理'),
  _LegalBlock.p(
    '违反本协议或法律法规的，我们有权警告、删除内容、限制功能、封禁或注销账号，并保留追责权利。',
  ),
  _LegalBlock.h2('10. 未成年人'),
  _LegalBlock.p(
    '未成年人应在监护人同意与指导下使用；监护人应关注使用时间与内容安全。'
    '个人信息处理详见《隐私政策》。',
  ),
  _LegalBlock.h2('11. 变更、法律适用与联系'),
  _LegalBlock.p(
    '我们可能修订本协议并以适当方式通知；继续使用视为接受修订。'
    '本协议适用中华人民共和国大陆地区法律；争议协商不成时，'
    '可向【运营主体所在地】有管辖权的人民法院起诉。'
    '联系：我的 → 帮助与反馈，或【客服邮箱】。',
  ),
];
