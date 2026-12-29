import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/school_art.dart';
import 'package:schoolboom/game/sound.dart';
import 'package:schoolboom/game/story.dart';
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
          [for (final s in stages) await SchoolArt.thumbnail(s)],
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
      // 학교 그림은 진짜 시간으로 그려진다
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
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
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.text('철거 성적표'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('$name: 스토리 챕터를 고르고, 학교를 만들고 고친다', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> settle() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }

      final assets = (await tester.runAsync(
        () async => GameAssets(
          [for (final s in stages) await SchoolArt.thumbnail(s)],
          Records(null),
          SoundBoard(),
        ),
      ))!;
      await tester.pumpWidget(MaterialApp(home: TitleScreen(assets: assets)));

      // 직접 만들기
      Future<void> tapText(String s) async {
        await tester.ensureVisible(find.text(s));
        await tester.tap(find.text(s));
        await settle();
      }

      await tapText('나만의 학교 만들기');
      await tester.enterText(find.byType(TextField), '내맘대로고');
      await tester.tap(find.byTooltip('가운데 층수 늘리기'));
      await settle();
      await tapText('저장');
      expect(assets.records.customs.single.name, '내맘대로고');
      expect(assets.records.customs.single.centerFloors, 8);

      // 고치고 지우기
      final edit = find.byTooltip('내맘대로고 고치기');
      await tester.ensureVisible(edit);
      await tester.tap(edit);
      await settle();
      final remove = find.text('이 학교 지우기');
      await tester.scrollUntilVisible(
        remove,
        200,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(remove);
      await tester.pump();
      await tester.tap(remove);
      await settle();
      await tester.tap(find.text('지우기'));
      await settle();
      expect(assets.records.customs, isEmpty);

      // 스토리: 1챕터만 열려 있다
      final story = find.byKey(const ValueKey('story'));
      await tester.ensureVisible(story);
      await tester.tap(story);
      await settle();
      await tester.tap(find.byKey(const ValueKey('chapter_2')));
      await settle();
      expect(find.text('철거 시작'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('chapter_1')));
      await settle();
      await tapText('철거 시작');
      expect(find.textContaining('목표 ${chapters.first.goal}%'), findsWidgets);
      await tester.tap(find.byTooltip('일시정지'));
      await settle();
      await tapText('여기서 끝내기');
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 48));
      }
      expect(find.text('챕터 1 실패'), findsOneWidget);
      expect(find.text('다음 챕터'), findsNothing);

      // 챌린지: 빌려준 도구만 보이고 조건이 표시된다
      await tapText('챕터 고르기');
      await tester.tap(find.byTooltip('뒤로'));
      await settle();
      final challenge = find.byKey(const ValueKey('challenge'));
      await tester.ensureVisible(challenge);
      await tester.tap(challenge);
      await settle();
      await tester.tap(find.byKey(const ValueKey('challenge_2')));
      await settle();
      await tapText('철거 시작');
      expect(find.text('폭탄'), findsOneWidget);
      expect(find.text('망치'), findsNothing);
      expect(find.text('남은 횟수 5'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }
}
