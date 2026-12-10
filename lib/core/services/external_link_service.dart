import 'package:url_launcher/url_launcher.dart';

class ExternalLinkService {
  ExternalLinkService._();

  static Future<void> open(String value) async {
    final uri = Uri.tryParse(value.trim());

    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      throw Exception('Некорректная ссылка');
    }

    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );

    if (!opened) {
      throw Exception('Не удалось открыть ссылку');
    }
  }
}