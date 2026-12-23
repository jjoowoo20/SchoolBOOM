import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/school_art.dart';
import 'package:schoolboom/game/sound.dart';
import 'package:schoolboom/main.dart';
import 'package:schoolboom/ui/title_screen.dart';

void main() {
  for (final (name, size) in const [
    ('세로 휴대폰', Size(375, 812)),
    ('작은 휴대폰', Size(320, 568)),
    ('가로 휴대폰', Size(812, 375)),
    ('데스크톱', Size(1280, 760)),
  ]) {
    testWidgets('$name: 메뉴 → 게임 → 일시정지 → 성적표', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final assets = await tester.runAsync(
        () async => GameAssets(
          [for (final s in stages) await SchoolArt.paint(s)],
          Records(null)..addCoins(1000000),
          SoundBoard(),
        ),
      );
      await tester.pumpWidget(MaterialApp(home: TitleScreen(assets: assets!)));
      expect(find.text('학교 부수기'), findsOneWidget);

      // 도구 창고에서 잠긴 도구를 모두 해금한다
      final shop = find.text('도구 창고');
      await tester.ensureVisible(shop);
      await tester.tap(shop);
      await tester.pumpAndSettle();
      for (final t in Tool.values.where((t) => t.unlockCost > 0)) {
        final buy = find.byKey(ValueKey('buy_${t.name}'));
        await tester.scrollUntilVisible(buy, 80);
        await tester.tap(buy);
        await tester.pump();
        expect(assets.records.level(t), 1);
      }
      await tester.tap(find.byTooltip('뒤로'));
      await tester.pumpAndSettle();
      final coins = assets.records.coins;

      final card = find.text(stages.first.name);
      await tester.ensureVisible(card);
      await tester.tap(card);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      for (final t in Tool.values) {
        await tester.tap(find.text(t.label));
        await tester.pump(const Duration(milliseconds: 16));
        final g = await tester.startGesture(
          Offset(size.width * .45, size.height * .55),
        );
        for (var i = 0; i < 25; i++) {
          await g.moveBy(const Offset(2, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await g.up();
      }
      expect(find.text('파괴율 0%'), findsNothing);

      await tester.tap(find.byTooltip('일시정지'));
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('쉬는 시간'), findsOneWidget);
      await tester.ensureVisible(find.text('여기서 끝내기'));
      await tester.tap(find.text('여기서 끝내기'));
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 48));
      }
      expect(find.text('철거 성적표'), findsOneWidget);
      expect(assets.records.coins, greaterThan(coins));

      final next = find.text('다음 학교');
      await tester.ensureVisible(next);
      await tester.tap(next);
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('철거 성적표'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
