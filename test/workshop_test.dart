import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/sound.dart';
import 'package:schoolboom/game/stock_pictures.dart';
import 'package:schoolboom/game/workshop.dart';
import 'package:schoolboom/main.dart';
import 'package:schoolboom/ui/workshop_screen.dart';

Future<ui.Image> draw(int w, int h, void Function(Canvas c) paint) {
  final rec = ui.PictureRecorder();
  paint(Canvas(rec));
  return rec.endRecording().toImage(w, h);
}

Future<Uint8List> png(ui.Image i) async =>
    (await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

void main() {
  /// 배경이 하얀 인물 사진처럼 색이 조금씩 계속 변하는 그림.
  void portrait(Canvas c) {
    c.drawColor(Colors.white, BlendMode.src);
    c.drawOval(
      const Rect.fromLTWH(200, 80, 400, 480),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(340, 250),
          330,
          const [Color(0xFFF6D3B5), Color(0xFFD9A27C), Color(0xFF7A4A33)],
          const [0, .5, 1],
        ),
    );
  }

  void logo(Canvas c) {
    c.drawCircle(const Offset(300, 300), 250, Paint()..color = Colors.red);
    c.drawRect(
      const Rect.fromLTWH(180, 240, 240, 120),
      Paint()..color = Colors.white,
    );
    c.drawCircle(const Offset(300, 300), 40, Paint()..color = Colors.blue);
  }

  /// 밝은 얼굴에 눈, 눈썹, 코, 입이 있는 단순한 얼굴.
  void face(Canvas c, Offset o, double s) {
    void oval(double x, double y, double w, double h, Color color) =>
        c.drawOval(
          Rect.fromCenter(
            center: o + Offset(x, y) * s,
            width: w * s,
            height: h * s,
          ),
          Paint()
            ..color = color
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * .015),
        );
    oval(0, -.12, 1.16, 1.4, const Color(0xFF3A2A22));
    oval(0, .05, .96, 1.24, const Color(0xFFE3B593));
    for (final e in [-.21, .21]) {
      oval(e, -.17, .27, .06, const Color(0xFF4A3026));
      oval(e, -.06, .25, .13, const Color(0xFF9A6B52));
      oval(e, -.06, .12, .1, const Color(0xFF1E1410));
    }
    oval(0, .1, .1, .2, const Color(0xFFF0C8A8));
    oval(0, .2, .2, .05, const Color(0xFF9A6B52));
    oval(0, .36, .36, .09, const Color(0xFF8C3F38));
  }

  testWidgets('얼굴 없는 사진은 원본 그대로 쓴다', (tester) async {
    await tester.runAsync(() async {
      final p = await Workshop.load(await png(await draw(800, 600, portrait)));
      expect(p.sharp, isTrue);
      expect(p.faces, 0);
      expect(p.mask.dot, 1);
    });
  });

  testWidgets('얼굴은 기울어져 있어도 그 자리만 블록으로 덮는다', (tester) async {
    await tester.runAsync(() async {
      for (final turn in [0.0, .5, pi / 2, pi]) {
        final image = await draw(800, 600, (c) {
          c.drawColor(const Color(0xFF9FB6C4), BlendMode.src);
          c.drawRect(
            const Rect.fromLTWH(20, 20, 30, 30),
            Paint()..color = Colors.red,
          );
          c.translate(450, 300);
          c.rotate(turn);
          face(c, Offset.zero, 240);
        });
        final p = await Workshop.fromImage(image);
        expect(p.faces, greaterThan(0), reason: '$turn');
        final px = (await p.image!.toByteData())!;
        int at(int x, int y) => px.getUint32((y * 800 + x) * 4);
        expect(at(35, 35), isNot(at(100, 35)), reason: '얼굴 밖은 그대로');
        // 얼굴 가운데에는 몇 가지 색만 남는다
        final seen = <int>{
          for (var y = 240; y < 360; y += 4)
            for (var x = 390; x < 510; x += 4) at(x, y),
        };
        expect(seen.length, lessThan(40), reason: '$turn');
        p.dispose();
      }
    });
  });

  testWidgets('얼굴 찾기를 못 쓰면 사진 전체를 블록으로 바꾼다', (tester) async {
    final before = Workshop.finder;
    Workshop.finder = () async => throw StateError('없음');
    addTearDown(() => Workshop.finder = before);
    await tester.runAsync(() async {
      final p = await Workshop.load(await png(await draw(800, 600, portrait)));
      final m = p.mask;
      expect(p.sharp, isFalse);
      expect(m.w ~/ m.dot, Workshop.maxDots);
      expect(m.colors.toSet().difference(PictureMask.palette.toSet()), isEmpty);
    });
  });

  testWidgets('색이 단순한 그림은 선명하게, 모양대로 만든다', (tester) async {
    await tester.runAsync(() async {
      final p = await Workshop.load(await png(await draw(600, 600, logo)));
      final m = p.mask;
      expect(p.sharp, isTrue);
      expect(m.dot, 1);
      expect(m.h, PictureMask.maxH);
      expect(m.colors.first, 0);
      expect(m.planks, isNotEmpty);

      final g = Engine(Workshop.toStage(m, Build.wood, SkyTheme.day), seed: 1);
      expect(g.total, m.count);
      g.blast(worldW / 2, g.sky + 90, 20, 999);
      final once = g.dead;
      for (var i = 0; i < 120; i++) {
        g.step(1 / 60);
      }
      expect(once, greaterThan(0));
      expect(g.dead - once, lessThan(40), reason: '한 번 쳤다고 다 무너지면 안 된다');
    });
  });

  test('그림은 시간 제한 없이 부수고, 다 부수면 끝난다', () {
    final mask = PictureMask(8, 8, 1, List.filled(64, 0xFF3366CC));
    final g = Engine(Workshop.toStage(mask, Build.wood, SkyTheme.day), seed: 1);
    for (var i = 0; i < 60 * 200; i++) {
      g.step(1 / 60);
    }
    expect(g.phase, Phase.play, reason: '200초가 지나도 계속할 수 있다');
    for (var i = 0; i < 20 && g.phase == Phase.play; i++) {
      g.blast(worldW / 2, ground - 48, 200, 99999);
      for (var k = 0; k < 60; k++) {
        g.step(1 / 60);
      }
    }
    expect(g.passed, isTrue);
    expect(g.bonus, 0);
  });

  testWidgets('기본 그림은 모두 선명하게 만들 수 있다', (tester) async {
    await tester.runAsync(() async {
      for (final s in StockPicture.values) {
        final p = await Workshop.fromImage(
          await draw(600, 600, s.paint),
          stock: true,
        );
        expect(p.sharp, isTrue, reason: s.label);
        expect(p.mask.count, greaterThan(800), reason: s.label);
      }
    });
  });

  testWidgets('열 수 없는 파일과 빈 그림은 이유를 알려준다', (tester) async {
    await tester.runAsync(() async {
      await expectLater(
        Workshop.load(Uint8List.fromList([1, 2, 3])),
        throwsA(isA<WorkshopException>()),
      );
      final empty = await draw(50, 50, (_) {});
      await expectLater(
        Workshop.fromImage(empty),
        throwsA(isA<WorkshopException>()),
      );
      final thin = await draw(
        1000,
        10,
        (c) => c.drawColor(Colors.blue, BlendMode.src),
      );
      await expectLater(
        Workshop.fromImage(thin),
        throwsA(isA<WorkshopException>()),
      );
    });
  });

  testWidgets('그림을 골라 부수기까지 이어지고, 잘못된 파일은 알려준다', (tester) async {
    tester.view
      ..physicalSize = const Size(375, 812)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> settle() async {
      // 그림 처리는 진짜 시간으로, 화면은 가짜 시간으로 흘러서 번갈아 기다린다
      for (var k = 0; k < 30; k++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
    }

    final good = (await tester.runAsync(
      () async => png(
        await draw(200, 200, (c) => c.drawColor(Colors.orange, BlendMode.src)),
      ),
    ))!;
    var next = Uint8List.fromList([0, 1, 2]);
    await tester.pumpWidget(
      MaterialApp(
        home: WorkshopScreen(
          assets: GameAssets(const [], Records(null), SoundBoard()),
          pick: () async => next,
        ),
      ),
    );
    await tester.tap(find.text('그림 고르기'));
    await settle();
    expect(find.textContaining('열 수 없어요'), findsOneWidget);

    next = good;
    await tester.tap(find.text('그림 고르기'));
    await settle();
    expect(find.textContaining('열 수 없어요'), findsNothing);
    // 기본 그림으로도 바꿀 수 있다
    final stock = find.byKey(const ValueKey('stock_clock'));
    await tester.ensureVisible(stock);
    await tester.tap(stock);
    await settle();
    final start = find.text('부수기 시작');
    await tester.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(start);
    await tester.pump();
    await tester.tap(start);
    await settle();
    final hit = await tester.startGesture(const Offset(180, 480));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await hit.up();
    expect(find.text('파괴율 0%'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
