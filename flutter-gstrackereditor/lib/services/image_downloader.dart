import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

abstract final class ImageDownloader {
  static Future<Uint8List?> getImage(String url) async {
    var uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;

    if (uri.host == 'static.wikia.nocookie.net' &&
        !uri.path.contains('/revision/')) {
      uri = uri.replace(path: '${uri.path}/revision/latest');
    }

    try {
      final response = await http
          .get(
            uri,
            headers: const {
              'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
              'Referer': 'https://www.fandom.com/',
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
                  'AppleWebKit/537.36 (KHTML, like Gecko) '
                  'Chrome/131.0.0.0 Safari/537.36',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (kDebugMode) print(response.body);
        return null;
      }
      return response.bodyBytes;
    } catch (err) {
      if (kDebugMode) print(err);
      return null;
    }
  }
}
