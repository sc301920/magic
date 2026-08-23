import '../services/api_client.dart';
import '../services/auth_service.dart';

class FeedbackMessage {
  const FeedbackMessage({
    required this.id,
    required this.sender,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String sender;
  final String content;
  final DateTime createdAt;

  bool get isMine => sender.toUpperCase() == 'USER';

  factory FeedbackMessage.fromJson(Map<String, dynamic> json) {
    return FeedbackMessage(
      id: json['id']?.toString() ?? '',
      sender: json['sender']?.toString() ?? 'USER',
      content: json['content']?.toString() ?? '',
      createdAt: FeedbackItem.parseTime(json['createdAt']) ?? DateTime.now(),
    );
  }
}

class FeedbackItem {
  const FeedbackItem({
    required this.id,
    required this.content,
    required this.status,
    this.reply,
    this.repliedAt,
    required this.createdAt,
    this.updatedAt,
    this.messages = const <FeedbackMessage>[],
    this.hasUnreadStaffReply = false,
  });

  final String id;
  final String content;
  final String status;
  final String? reply;
  final DateTime? repliedAt;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final List<FeedbackMessage> messages;
  final bool hasUnreadStaffReply;

  bool get hasReply =>
      (reply != null && reply!.trim().isNotEmpty) ||
      messages.any((FeedbackMessage m) => !m.isMine);

  bool get canContinue => status.toUpperCase() != 'CLOSED';

  FeedbackItem copyWith({bool? hasUnreadStaffReply}) {
    return FeedbackItem(
      id: id,
      content: content,
      status: status,
      reply: reply,
      repliedAt: repliedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      messages: messages,
      hasUnreadStaffReply: hasUnreadStaffReply ?? this.hasUnreadStaffReply,
    );
  }

  String get statusLabel => switch (status.toUpperCase()) {
        'REPLIED' => '已回复',
        'CLOSED' => '已关闭',
        _ => '处理中',
      };

  String get previewReply {
    for (int i = messages.length - 1; i >= 0; i--) {
      if (!messages[i].isMine) {
        return messages[i].content;
      }
    }
    return reply ?? '';
  }

  List<FeedbackMessage> get timeline {
    if (messages.isNotEmpty) {
      return messages;
    }
    final List<FeedbackMessage> out = <FeedbackMessage>[
      FeedbackMessage(
        id: '$id-user',
        sender: 'USER',
        content: content,
        createdAt: createdAt,
      ),
    ];
    if (reply != null && reply!.trim().isNotEmpty) {
      out.add(
        FeedbackMessage(
          id: '$id-staff',
          sender: 'STAFF',
          content: reply!.trim(),
          createdAt: repliedAt ?? updatedAt ?? createdAt,
        ),
      );
    }
    return out;
  }

  factory FeedbackItem.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw =
        json['messages'] as List<dynamic>? ?? const <dynamic>[];
    return FeedbackItem(
      id: json['id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      status: json['status']?.toString() ?? 'OPEN',
      reply: json['reply']?.toString(),
      repliedAt: parseTime(json['repliedAt']),
      createdAt: parseTime(json['createdAt']) ?? DateTime.now(),
      updatedAt: parseTime(json['updatedAt']),
      messages: raw
          .whereType<Map>()
          .map((Map<dynamic, dynamic> e) =>
              FeedbackMessage.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      hasUnreadStaffReply: json['hasUnreadStaffReply'] as bool? ?? false,
    );
  }

  static DateTime? parseTime(Object? raw) {
    if (raw == null) {
      return null;
    }
    return DateTime.tryParse(raw.toString())?.toLocal();
  }
}

class FeedbackException implements Exception {
  FeedbackException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// 意见反馈 API。
class FeedbackApi {
  FeedbackApi._();

  static final FeedbackApi instance = FeedbackApi._();

  final ApiClient _api = ApiClient.instance;

  Future<List<FeedbackItem>> listMine() async {
    try {
      final List<Map<String, dynamic>> rows =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.getList('/v1/feedback', accessToken: token),
      );
      return rows.map(FeedbackItem.fromJson).toList();
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<FeedbackItem> getMine(String id) async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.get('/v1/feedback/$id', accessToken: token),
      );
      return FeedbackItem.fromJson(json);
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<FeedbackItem> create(String content) async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/feedback',
          body: <String, dynamic>{'content': content},
          accessToken: token,
        ),
      );
      return FeedbackItem.fromJson(json);
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<FeedbackItem> append(String id, String content) async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/feedback/$id/messages',
          body: <String, dynamic>{'content': content},
          accessToken: token,
        ),
      );
      return FeedbackItem.fromJson(json);
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<int> unreadCount() async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) =>
            _api.get('/v1/feedback/unread-count', accessToken: token),
      );
      final Object? raw = json['count'];
      if (raw is num) {
        return raw.toInt();
      }
      return 0;
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<FeedbackItem> markRead(String id) async {
    try {
      final Map<String, dynamic> json =
          await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/feedback/$id/read',
          body: <String, dynamic>{},
          accessToken: token,
        ),
      );
      return FeedbackItem.fromJson(json);
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }

  Future<void> markAllRead() async {
    try {
      await AuthService.instance.withFreshToken(
        (String? token) => _api.post(
          '/v1/feedback/read-all',
          body: <String, dynamic>{},
          accessToken: token,
        ),
      );
    } on ApiException catch (e) {
      throw FeedbackException(e.message, code: e.code);
    } on AuthException catch (e) {
      throw FeedbackException(e.message);
    }
  }
}
