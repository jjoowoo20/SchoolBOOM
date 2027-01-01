import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'config.dart';

/// 그림을 읽지 못했을 때. [message]는 화면에 그대로 보여준다.
class WorkshopException implements Exception {
  const WorkshopException(this.message);
  final String message;
}

/// 고른 그림을 굵은 도트 그림으로 바꾼다.
///
/// 원본은 점의 색만 읽고 바로 버린다. 기기 밖으로 보내지 않고, 사진 속 얼굴을
/// 알아보기 어렵도록 일부러 점을 크게 하고 색 수도 줄인다.
abstract final class Workshop {
  static const int maxDots = 20; // 긴 쪽의 점 수
  static const int minDots = 4;
  static const int maxBytes = 30 * 1024 * 1024;

  static Future<PictureMask> load(Uint8List bytes) async {
    if (bytes.length > maxBytes) {
      throw const WorkshopException('파일이 너무 커요. 30MB보다 작은 그림을 골라주세요.');
    }
    final ui.Image image;
    try {
      // 큰 그림은 메모리를 아끼려고 줄여서 연다
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(bytes),
        getTargetSize: (w, h) {
          final k = min(1.0, 400 / max(w, h));
          return ui.TargetImageSize(
            width: max(1, (w * k).round()),
            height: max(1, (h * k).round()),
          );
        },
      );
      image = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (_) {
      throw const WorkshopException('이 파일은 열 수 없어요. JPG, PNG, WEBP 그림을 골라주세요.');
    }
    try {
      return await fromImage(image);
    } finally {
      image.dispose();
    }
  }

  static Future<PictureMask> fromImage(ui.Image image) async {
    final crop = await _trim(image);
    final k = maxDots / max(crop.width, crop.height);
    final w = (crop.width * k).round(), h = (crop.height * k).round();
    if (w < minDots || h < minDots) {
      throw const WorkshopException('그림이 너무 길쭉해요. 다른 그림을 골라주세요.');
    }
    return PictureMask.fromDots(w, h, await _sample(image, crop, w, h));
  }

  /// 그림을 w x h 점으로 줄여 색을 읽는다.
  static Future<Uint8List> _sample(
    ui.Image image,
    ui.Rect src,
    int w,
    int h,
  ) async {
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawImageRect(
      image,
      src,
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final pic = rec.endRecording(), small = await pic.toImage(w, h);
    final data = await small.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    pic.dispose();
    small.dispose();
    return data!.buffer.asUint8List();
  }

  /// 투명한 여백을 뺀 부분.
  static Future<ui.Rect> _trim(ui.Image image) async {
    const n = 100;
    final fw = image.width.toDouble(), fh = image.height.toDouble();
    final px = await _sample(image, ui.Rect.fromLTWH(0, 0, fw, fh), n, n);
    var x0 = n, x1 = -1, y0 = n, y1 = -1;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (px[(y * n + x) * 4 + 3] < 40) continue;
        x0 = min(x0, x);
        x1 = max(x1, x);
        y0 = min(y0, y);
        y1 = max(y1, y);
      }
    }
    if (x1 < 0) throw const WorkshopException('아무것도 그려지지 않은 그림이에요.');
    return ui.Rect.fromLTRB(
      fw * x0 / n,
      fh * y0 / n,
      fw * (x1 + 1) / n,
      fh * (y1 + 1) / n,
    );
  }

  /// 고른 소재와 시간대로 부술 준비를 한다.
  static Stage toStage(PictureMask mask, Build build, SkyTheme theme) => Stage(
    name: '내 그림',
    desc: '',
    time: ((30 + mask.count * .011) / 5).round() * 5.0,
    tough: 2.6 * build.tough,
    theme: theme,
    blocks: const [],
    rooms: const [],
    build: build,
    picture: mask,
  );
}
