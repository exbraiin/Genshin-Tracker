import 'dart:io';
import 'dart:math' as math;

import 'package:data_editor/db/external/external_importer.dart';
import 'package:data_editor/db_ext/data_validator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

typedef ImageSize = (int, int);

abstract final class GsImageService {
  static Future<void> downloadAndResizeFromClipboard(
    String path,
    ImageSize? size,
  ) async {
    final data = await Clipboard.getData('text/plain');
    var text = data?.text ?? '';
    if (text.isEmpty) return;

    final idx = text.indexOf('/revision/');
    if (idx != -1) {
      text = text.substring(0, idx);
    }
    var bytes = await ExternalImporter.i.importImage(text);
    if (bytes == null) return;

    if (size != null) {
      final list = await _cutImageBytesToSize(bytes, size);
      bytes = list != null ? Uint8List.fromList(list) : bytes;
    }

    await File(path).writeAsBytes(bytes);
  }

  static Future<void> resizeImage(File? file, ImageSize size) async {
    if (file == null) return;
    final (width, height) = size;
    if (width <= 0 || height <= 0) {
      if (kDebugMode) print('Expected Size must be positive');
      return;
    }
    final bytes = await file.readAsBytes();
    final output = await _cutImageBytesToSize(bytes, size);
    if (output == null) return;
    await file.writeAsBytes(output, flush: true);
  }
}

GsValidLevel validateImageFile(File? file, ImageSize? expectedSize) {
  if (file == null) return GsValidLevel.warn2;
  try {
    final stat = file.statSync();
    if (stat.type != FileSystemEntityType.file) return GsValidLevel.warn2;
    if (expectedSize == null) return GsValidLevel.good;

    final bytes = file.readAsBytesSync();
    final info = img.findDecoderForData(bytes)?.startDecode(bytes);
    final size = info == null ? null : (info.width, info.height);
    if (size == null) return GsValidLevel.error;
    return size == expectedSize ? GsValidLevel.good : GsValidLevel.warn3;
  } catch (_) {
    return GsValidLevel.error;
  }
}

Future<Uint8List?> _cutImageBytesToSize(
  Uint8List bytes,
  (int, int) expectedSize,
) {
  Uint8List? fitImageToSize((Uint8List, (int, int)) request) {
    final decoded = img.decodeImage(request.$1);
    if (decoded == null) {
      if (kDebugMode) print('Cannot decode image');
      return null;
    }
    final source = img.bakeOrientation(decoded);
    final (width, height) = request.$2;
    if (source.width == width && source.height == height) return null;
    final scale = math.min(width / source.width, height / source.height);
    final resized = img.copyResize(
      source,
      width: (source.width * scale).round().clamp(1, width),
      height: (source.height * scale).round().clamp(1, height),
      interpolation: img.Interpolation.linear,
    );
    final canvas = img.Image(width: width, height: height, numChannels: 4);
    img.compositeImage(
      canvas,
      resized,
      dstX: (width - resized.width) ~/ 2,
      dstY: (height - resized.height) ~/ 2,
    );
    return img.encodePng(canvas);
  }

  return compute(fitImageToSize, (bytes, expectedSize));
}
