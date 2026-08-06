import '../services/api_client.dart';

class HelpFaqItem {
  const HelpFaqItem({
    required this.id,
    required this.section,
    required this.question,
    required this.answer,
    this.sortOrder = 0,
  });

  final String id;
  final String section;
  final String question;
  final String answer;
  final int sortOrder;

  factory HelpFaqItem.fromJson(Map<String, dynamic> json) {
    return HelpFaqItem(
      id: json['id']?.toString() ?? '',
      section: json['section']?.toString() ?? '',
      question: json['question']?.toString() ?? '',
      answer: json['answer']?.toString() ?? '',
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}

class HelpFaqSection {
  const HelpFaqSection({
    required this.title,
    required this.items,
  });

  final String title;
  final List<HelpFaqItem> items;

  factory HelpFaqSection.fromJson(Map<String, dynamic> json) {
    final List<dynamic> raw = json['items'] as List<dynamic>? ?? const <dynamic>[];
    return HelpFaqSection(
      title: json['title']?.toString() ?? '',
      items: raw
          .whereType<Map<String, dynamic>>()
          .map(HelpFaqItem.fromJson)
          .toList(),
    );
  }
}

class HelpApi {
  HelpApi._();

  static final HelpApi instance = HelpApi._();

  final ApiClient _api = ApiClient.instance;

  Future<List<HelpFaqSection>> listFaqs() async {
    final Map<String, dynamic> json = await _api.get('/v1/help/faqs');
    final List<dynamic> raw =
        json['sections'] as List<dynamic>? ?? const <dynamic>[];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(HelpFaqSection.fromJson)
        .toList();
  }
}
