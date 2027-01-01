import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/sound.dart';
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
  testWidgets('사진을 굵은 도트로 바꾸고 정해진 색만 쓴다', (tester) async {
    await tester.runAsync(() async {
      final image = await draw(800, 600, (c) {
        for (var i = 0; i < 800; i++) {
          c.drawRect(
            Rect.fromLTWH(i.toDouble(), 0, 1, 600),
            Paint()..color = Color.fromARGB(255, i % 256, i ~/ 4, 90),
          );
        }
      });
      final m = await Workshop.load(await png(image));
      expect(m.w ~/ m.dot, Workshop.maxDots);
      expect(m.h ~/ m.dot, 15);
      expect(m.w, lessThanOrEqualTo(PictureMask.maxW));
      expect(m.h, lessThanOrEqualTo(PictureMask.maxH));
      expect(m.colors.toSet().difference(PictureMask.palette.toSet()), isEmpty);
    });
  });

  testWidgets('투명한 그림은 모양대로 만들고, 가만히 두면 무너지지 않는다', (tester) async {
    await tester.runAsync(() async {
      final image = await draw(
        400,
        400,
        (c) => c.drawCircle(
          const Offset(200, 200),
          150,
          Paint()..color = Colors.red,
        ),
      );
      final m = await Workshop.fromImage(image);
      expect(m.colors.first, 0);
      expect(m.colors, contains(PictureMask.plankColor));
      final g = Engine(Workshop.toStage(m, Build.wood, SkyTheme.day), seed: 1);
      expect(g.total, m.count);
      g.blast(worldW / 2, g.sky + 60, 20, 999);
      final once = g.dead;
      for (var i = 0; i < 120; i++) {
        g.step(1 / 60);
      }
      expect(once, greaterThan(0));
      expect(g.dead - once, lessThan(40), reason: '한 번 쳤다고 다 무너지면 안 된다');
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
      for (var k = 0; k < 8; k++) {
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
