import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/level.dart';
import 'package:schoolboom/game/story.dart';

void main() {
  test('챕터는 50개이고 소재는 다섯 챕터마다 단단해진다', () {
    expect(chapters.length, 50);
    for (final (i, c) in chapters.indexed) {
      expect(c.number, i + 1);
      expect(c.stage.build, Build.values[i ~/ chaptersPerBuild]);
      if (i > 0) {
        expect(c.stage.tough, greaterThan(chapters[i - 1].stage.tough));
      }
    }
  });

  test('학교 이름은 모두 다르다', () {
    expect(chapters.map((c) => c.stage.name).toSet().length, 50);
  });

  test('모든 챕터의 학교가 가만히 두면 서 있다', () {
    for (final c in chapters) {
      final g = Engine(c.stage, goal: c.goal, seed: 1);
      for (var i = 0; i < 60; i++) {
        g.step(1 / 60);
      }
      expect(g.dead, 0, reason: c.title);
    }
  });

  test('목표를 넘기면 바로 통과하고 남은 시간만큼 별을 받는다', () {
    final c = chapters.first;
    final g = Engine(c.stage, goal: c.goal, seed: 1);
    for (var x = 0.0; x < worldW; x += 30) {
      for (var y = g.sky; y < ground; y += 30) {
        g.blast(x, y, 40, 999);
      }
    }
    g.step(1 / 60);
    expect(g.passed, isTrue);
    expect(g.phase, Phase.ending);
    expect(g.stars, 3);
  });

  test('시간이 끝나면 실패하고 별이 없다', () {
    final g = Engine(chapters.first.stage, goal: 60)..time = .01;
    g.step(1 / 60);
    expect(g.passed, isFalse);
    expect(g.stars, 0);
  });

  test('앞 챕터를 통과해야 다음이 열리고, 보너스는 한 번만 준다', () {
    final r = Records(null);
    expect(r.chapterOpen(1), isTrue);
    expect(r.chapterOpen(2), isFalse);
    expect(r.clearChapter(1, 1), chapterBonus(1));
    expect(r.chapterOpen(2), isTrue);
    expect(r.clearChapter(1, 3), 0);
    expect(r.chapterStars(1), 3);
    r.clearChapter(1, 2);
    expect(r.chapterStars(1), 3, reason: '별이 줄어들면 안 된다');
  });

  test('다음 판으로 이어지고 마지막에서 멈춘다', () {
    expect(Level.story(chapters[0]).next!().chapter, chapters[1]);
    expect(Level.story(chapters.last).next, isNull);
    expect(Level.basic(0).next!().recordId, '1');
    expect(Level.basic(stages.length - 1).next, isNull);
  });
}
