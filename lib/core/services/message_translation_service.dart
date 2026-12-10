import 'dart:convert';
import 'package:http/http.dart' as http;

class MessageTranslationService {
  MessageTranslationService._();
  static final MessageTranslationService instance = MessageTranslationService._();
  final http.Client _client = http.Client();

  Future<String> translate(String text, {required String targetLanguage}) async {
    final value = text.trim();
    if (value.isEmpty) throw Exception('Пустое сообщение');
    final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
      'client': 'gtx',
      'sl': 'auto',
      'tl': targetLanguage,
      'dt': 't',
      'q': value,
    });
    final response = await _client.get(uri, headers: {'User-Agent': 'BearCord/1.1'}).timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw Exception('Сервис перевода недоступен (${response.statusCode})');
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List || decoded.isEmpty || decoded[0] is! List) {
      throw Exception('Не удалось разобрать перевод');
    }
    final translated = (decoded[0] as List)
        .whereType<List>()
        .map((part) => part.isNotEmpty ? part[0]?.toString() ?? '' : '')
        .join();
    if (translated.trim().isEmpty) throw Exception('Пустой ответ перевода');
    return translated;
  }
}
