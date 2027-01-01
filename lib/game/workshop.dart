import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'config.dart';
import 'face_finder.dart';

/// 그림을 읽지 못했을 때. [message]는 화면에 그대로 보여준다.
class WorkshopException implements Exception {
  const WorkshopException(this.message);
  final String message;
}

/// 부술 준비가 된 그림.
class WorkshopPicture {
  WorkshopPicture(
    this.mask, [
    this.image,
    this.crop = ui.Rect.zero,
    this.faces = 0,
  ]);
  final PictureMask mask;
  final ui.Image? image; // 선명하게 보여줄 때만 있다
  final ui.Rect crop; // 투명한 여백을 뺀 부분
  final int faces; // 블록으로 가린 얼굴 수
  bool get sharp => image != null;
  void dispose() => image?.dispose();
}

/// 고른 그림을 부술 수 있게 바꾼다. 기기 밖으로는 보내지 않는다.
///
/// 사진도 그림도 원래 모양 그대로 쓴다. 다만 얼굴이 있으면 알아보기 어렵도록
/// 그 자리만 굵은 블록으로 덮고, 얼굴이 보이는 원본은 버린다.
abstract final class Workshop {
  static const int maxDots = 20; // 전체를 블록으로 바꿀 때 긴 쪽의 점 수
  static const int faceDots = 6; // 얼굴 하나를 덮는 블록 수 (가로, 세로)

  @visibleForTesting
  static Future<FaceFinder> Function() finder = FaceFinder.load;

  static const int maxBytes = 30 * 1024 * 1024;

  static Future<WorkshopPicture> load(Uint8List bytes) async {
    if (bytes.length > maxBytes) {
      throw const WorkshopException('파일이 너무 커요. 30MB보다 작은 그림을 골라주세요.');
    }
    final ui.Image image;
    try {
      // 큰 그림은 메모리를 아끼려고 줄여서 연다
      final codec = await ui.instantiateImageCodecWithSize(
        await ui.ImmutableBuffer.fromUint8List(bytes),
        getTargetSize: (w, h) {
          final k = min(1.0, 1400 / max(w, h));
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
    } catch (_) {
      image.dispose();
      rethrow;
    }
  }

  /// [image]의 정리는 결과가 맡는다. [stock]은 얼굴을 찾을 필요가 없는 기본 그림.
  static Future<WorkshopPicture> fromImage(
    ui.Image image, {
    bool stock = false,
  }) async {
    final crop = await _trim(image);
    if (min(crop.width, crop.height) / max(crop.width, crop.height) < .2) {
      throw const WorkshopException('그림이 너무 길쭉해요. 다른 그림을 골라주세요.');
    }
    final List<ui.Rect> faces;
    try {
      faces = stock ? const [] : await (await finder()).find(image);
    } catch (e) {
      // 얼굴이 있는지 알 수 없으면 사진 전체를 굵은 블록으로 바꾼다
      debugPrint('얼굴 찾기를 쓸 수 없어요: $e');
      if (!await isDrawing(image, crop)) {
        final k = maxDots / max(crop.width, crop.height);
        final w = (crop.width * k).round(), h = (crop.height * k).round();
        final mask = PictureMask.fromDots(
          w,
          h,
          await _sample(image, crop, w, h),
        );
        image.dispose();
        return WorkshopPicture(mask);
      }
      return _sharp(image, crop, 0);
    }
    if (faces.isEmpty) return _sharp(image, crop, 0);
    final covered = await _cover(image, faces);
    image.dispose(); // 얼굴이 보이는 원본은 남기지 않는다
    return _sharp(covered, crop, faces.length);
  }

  static Future<WorkshopPicture> _sharp(
    ui.Image image,
    ui.Rect crop,
    int faces,
  ) async {
    final k = min(
      PictureMask.maxW / crop.width,
      PictureMask.maxH / crop.height,
    );
    final w = (crop.width * k).round(), h = (crop.height * k).round();
    final mask = PictureMask.sharp(w, h, await _sample(image, crop, w, h));
    return WorkshopPicture(mask, image, crop, faces);
  }

  /// 얼굴 자리를 굵은 블록으로 덮은 새 그림을 만든다.
  static Future<ui.Image> _cover(ui.Image image, List<ui.Rect> faces) async {
    final all = ui.Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final rec = ui.PictureRecorder(), c = ui.Canvas(rec);
    c.drawImage(image, ui.Offset.zero, ui.Paint());
    // 작은 블록이 큰 블록 위에 겹치면 더 자세히 보이니 큰 것을 나중에 덮는다
    final order = [...faces]..sort((a, b) => a.width.compareTo(b.width));
    for (final face in order) {
      final r = face.intersect(all);
      if (r.width < 1 || r.height < 1) continue;
      final px = await _sample(image, r, faceDots, faceDots);
      final w = r.width / faceDots, h = r.height / faceDots;
      for (var i = 0; i < faceDots * faceDots; i++) {
        final p = i * 4;
        if (px[p + 3] < 40) continue;
        c.drawRect(
          ui.Rect.fromLTWH(
            r.left + i % faceDots * w,
            r.top + i ~/ faceDots * h,
            w + .5,
            h + .5,
          ),
          ui.Paint()
            ..isAntiAlias = false
            ..color = ui.Color.fromARGB(255, px[p], px[p + 1], px[p + 2]),
        );
      }
    }
    final pic = rec.endRecording();
    final out = await pic.toImage(image.width, image.height);
    pic.dispose();
    return out;
  }

  /// 색이 단순한 그림이면 true, 사진이면 false.
  ///
  /// 그림은 같은 색이 넓게 이어지고 색의 가짓수가 적다. 사진은 배경이 깨끗해도
  /// 나머지 부분의 색이 조금씩 계속 변한다. 그래서 가장 넓은 색(배경)은 빼고
  /// 본다. 헷갈리면 사진으로 친다.
  static Future<bool> isDrawing(ui.Image image, ui.Rect crop) async {
    const n = 96;
    final px = await _sample(image, crop, n, n, smooth: false);
    int key(int i) => px[i] >> 2 << 12 | px[i + 1] >> 2 << 6 | px[i + 2] >> 2;
    final counts = <int, int>{};
    for (var i = 0; i < n * n * 4; i += 4) {
      if (px[i + 3] >= 200) {
        counts.update(key(i), (v) => v + 1, ifAbsent: () => 1);
      }
    }
    if (counts.isEmpty) return false;
    final order = counts.keys.toList()
      ..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    final common = order.take(24).toSet();
    // 배경색. 저장할 때 생긴 얼룩도 배경으로 본다
    final back = [
      (order.first >> 12 & 63) * 4 + 2,
      (order.first >> 6 & 63) * 4 + 2,
      (order.first & 63) * 4 + 2,
    ];
    var rest = 0, simple = 0, pairs = 0, flat = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n - 1; x++) {
        final i = (y * n + x) * 4, j = i + 4;
        if (px[i + 3] < 200 || _close(px, i, back)) continue;
        rest++;
        if (common.contains(key(i))) simple++;
        if (px[j + 3] < 200) continue;
        pairs++;
        var diff = 0;
        for (var k = 0; k < 3; k++) {
          diff = max(diff, (px[i + k] - px[j + k]).abs());
        }
        if (diff <= 3) flat++;
      }
    }
    // 한 가지 색뿐인 그림
    if (rest < n * n * .01) return true;
    return simple / rest > .72 && pairs > 0 && flat / pairs > .7;
  }

  static bool _close(List<int> px, int i, List<int> color) {
    for (var k = 0; k < 3; k++) {
      if ((px[i + k] - color[k]).abs() > 8) return false;
    }
    return true;
  }

  /// 그림을 w x h 점으로 줄여 색을 읽는다.
  static Future<Uint8List> _sample(
    ui.Image image,
    ui.Rect src,
    int w,
    int h, {
    bool smooth = true,
  }) async {
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawImageRect(
      image,
      src,
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()
        ..isAntiAlias = smooth
        ..filterQuality = smooth
            ? ui.FilterQuality.medium
            : ui.FilterQuality.none,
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
