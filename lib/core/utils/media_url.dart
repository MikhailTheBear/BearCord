class MediaUrl {
  MediaUrl._();

  static const String origin = 'https://hub.tailsbear.ru';

  static String? resolve(String? value) {
    final path = value?.trim();

    if (path == null || path.isEmpty) {
      return null;
    }

    if (path.startsWith('//')) {
      return 'https:$path';
    }

    final uri = Uri.tryParse(path);

    if (uri == null) {
      return null;
    }

    if (uri.hasScheme) {
      return path;
    }

    final normalizedPath =
        path.startsWith('/') ? path : '/$path';

    return Uri.parse(origin)
        .resolve(normalizedPath)
        .toString();
  }
}
