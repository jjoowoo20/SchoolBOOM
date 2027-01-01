import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// 사진에서 얼굴이 있는 곳을 찾는다. 전부 기기 안에서 한다.
///
/// pico(https://github.com/nenadmarkus/pico, MIT)의 방식과 학습 데이터를 쓴다.
/// 밝기를 두 점씩 비교하는 작은 나무 수백 개를 차례로 통과한 곳만 얼굴로 본다.
class FaceFinder {
  FaceFinder(ByteData d) {
    _depth = d.getInt32(8, Endian.little);
    final trees = d.getInt32(12, Endian.little), leaves = 1 << _depth;
    var p = 16;
    if (d.lengthInBytes != p + trees * (leaves * 8)) {
      throw const FormatException('얼굴 찾기 데이터가 잘못됐어요');
    }
    _codes = Int8List(trees * leaves * 4);
    _preds = Float32List(trees * leaves);
    _limits = Float32List(trees);
    for (var t = 0; t < trees; t++) {
      for (var i = 4; i < leaves * 4; i++) {
        _codes[t * leaves * 4 + i] = d.getInt8(p++);
      }
      for (var i = 0; i < leaves; i++, p += 4) {
        _preds[t * leaves + i] = d.getFloat32(p, Endian.little);
      }
      _limits[t] = d.getFloat32(p, Endian.little);
      p += 4;
    }
  }

  static Future<FaceFinder>? _loading;
  static Future<FaceFinder> load() => _loading ??= rootBundle
      .load('assets/face/facefinder')
      .then(FaceFinder.new)
      .onError<Object>((e, _) {
        _loading = null; // 다음에 다시 시도한다
        throw e;
      });

  late final int _depth;
  late final Int8List _codes;
  late final Float32List _preds, _limits;

  static const int _long = 400, _smallest = 22;

  /// 기울어진 얼굴도 찾으려고 돌려가며 본다. 바로 선 얼굴은 더 쉽게 인정한다.
  static const int _turns = 24;
  static const double _upright = 4, _turned = 12;

  /// 단체 사진의 작은 얼굴은 크게 한 번 더 본다.
  static const int _longFine = 1300, _largestFine = 76;
  static const double _fine = 7;

  /// [image]에서 찾은 얼굴들. 머리카락과 턱까지 넉넉하게 잡는다.
  Future<List<ui.Rect>> find(ui.Image image) async {
    final faces = <ui.Rect>[];
    final long = max(image.width, image.height);
    // 매번 큰 그림을 돌리면 느려서 한 번만 줄여둔다
    final k = min(1.0, _long / long), small = await _shrink(image, k);
    try {
      for (var t = 0; t < _turns; t++) {
        final straight = t <= 1 || t == _turns - 1;
        await _look(
          small,
          t * 2 * pi / _turns,
          k,
          straight ? _upright : _turned,
          1 << 20,
          faces,
        );
      }
    } finally {
      small.dispose();
    }
    if (long > _long) {
      final k = min(1.0, _longFine / long), big = await _shrink(image, k);
      try {
        await _look(big, 0, k, _fine, _largestFine, faces);
      } finally {
        big.dispose();
      }
    }
    return faces;
  }

  /// 줄인 그림을 [a]만큼 돌려서 보고, 찾은 얼굴을 원래 그림의 자리로 넣는다.
  Future<void> _look(
    ui.Image image,
    double a,
    double k,
    double enough,
    int largest,
    List<ui.Rect> faces,
  ) async {
    final w = image.width, h = image.height;
    final tw = (w * cos(a).abs() + h * sin(a).abs()).ceil();
    final th = (w * sin(a).abs() + h * cos(a).abs()).ceil();
    final gray = await _gray(image, a, tw, th);
    for (final (x, y, s, q) in _cluster(_scan(gray, tw, th, largest))) {
      if (q < enough) continue;
      final dx = x - tw / 2, dy = y - th / 2;
      faces.add(
        ui.Rect.fromCenter(
          center: ui.Offset(
            (dx * cos(a) + dy * sin(a) + w / 2) / k,
            (-dx * sin(a) + dy * cos(a) + h / 2) / k,
          ),
          width: s * 1.5 / k,
          height: s * 1.5 / k,
        ),
      );
    }
    await Future<void>.delayed(Duration.zero); // 화면이 멈추지 않게
  }

  static Future<ui.Image> _shrink(ui.Image image, double k) async {
    final w = max(1, (image.width * k).round());
    final h = max(1, (image.height * k).round());
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width * 1.0, image.height * 1.0),
      ui.Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final pic = rec.endRecording(), out = await pic.toImage(w, h);
    pic.dispose();
    return out;
  }

  /// 돌린 흑백 그림. 빈 곳은 회색으로 채운다.
  static Future<Uint8List> _gray(
    ui.Image image,
    double angle,
    int w,
    int h,
  ) async {
    final rec = ui.PictureRecorder();
    ui.Canvas(rec)
      ..drawColor(const ui.Color(0xFF808080), ui.BlendMode.src)
      ..translate(w / 2, h / 2)
      ..rotate(angle)
      ..drawImage(
        image,
        ui.Offset(-image.width / 2, -image.height / 2),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
    final pic = rec.endRecording(), small = await pic.toImage(w, h);
    final data = await small.toByteData();
    pic.dispose();
    small.dispose();
    final px = data!.buffer.asUint8List(), out = Uint8List(w * h);
    for (var i = 0; i < out.length; i++) {
      final p = i * 4;
      out[i] = (px[p] * 2 + px[p + 1] * 7 + px[p + 2]) ~/ 10;
    }
    return out;
  }

  List<(double, double, double, double)> _scan(
    Uint8List px,
    int w,
    int h,
    int largest,
  ) {
    final found = <(double, double, double, double)>[];
    for (
      var size = _smallest * 1.0;
      size <= min(largest, min(w, h));
      size *= 1.1
    ) {
      final s = size.floor(), step = max(1, s ~/ 10), edge = s ~/ 2 + 1;
      final at = _offsets(s, w);
      for (var y = edge; y <= h - edge; y += step) {
        for (var x = edge; x <= w - edge; x += step) {
          final q = _score(px, at, y * w + x);
          if (q > 0) found.add((x * 1.0, y * 1.0, s * 1.0, q));
        }
      }
    }
    return found;
  }

  /// 비교할 점이 창 가운데에서 얼마나 떨어졌는지 크기마다 미리 계산한다.
  /// 창마다 곱셈을 다시 하지 않아서 훨씬 빠르다.
  Int32List _offsets(int s, int w) {
    final out = Int32List(_codes.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] =
          (_codes[i * 2] * s / 256).floor() * w +
          (_codes[i * 2 + 1] * s / 256).floor();
    }
    return out;
  }

  double _score(Uint8List px, Int32List at, int p) {
    final limits = _limits, preds = _preds, depth = _depth;
    final leaves = 1 << depth, trees = limits.length;
    var root = 0, sum = 0.0;
    for (var t = 0; t < trees; t++) {
      var i = 1;
      for (var d = 0; d < depth; d++) {
        final c = root + i * 2;
        i = i * 2 + (px[p + at[c]] <= px[p + at[c + 1]] ? 1 : 0);
      }
      sum += preds[leaves * t + i - leaves];
      if (sum <= limits[t]) return -1;
      root += leaves * 2;
    }
    return sum - limits.last;
  }

  /// 겹친 결과를 하나로 묶고 점수를 더한다.
  static List<(double, double, double, double)> _cluster(
    List<(double, double, double, double)> all,
  ) {
    all.sort((a, b) => b.$4.compareTo(a.$4));
    final used = List.filled(all.length, false);
    final out = <(double, double, double, double)>[];
    for (var i = 0; i < all.length; i++) {
      if (used[i]) continue;
      var x = 0.0, y = 0.0, s = 0.0, q = 0.0, n = 0;
      for (var j = i; j < all.length; j++) {
        if (_overlap(all[i], all[j]) <= .2) continue;
        used[j] = true;
        x += all[j].$1;
        y += all[j].$2;
        s += all[j].$3;
        q += all[j].$4;
        n++;
      }
      out.add((x / n, y / n, s / n, q));
    }
    return out;
  }

  static double _overlap(
    (double, double, double, double) a,
    (double, double, double, double) b,
  ) {
    double side(double p, double q) => max(
      0,
      min(p + a.$3 / 2, q + b.$3 / 2) - max(p - a.$3 / 2, q - b.$3 / 2),
    );
    final both = side(a.$1, b.$1) * side(a.$2, b.$2);
    return both / (a.$3 * a.$3 + b.$3 * b.$3 - both);
  }
}
