import 'package:flutter_test/flutter_test.dart';
import 'package:schoolboom/data/records.dart';
import 'package:schoolboom/game/challenge.dart';
import 'package:schoolboom/game/config.dart';
import 'package:schoolboom/game/custom_school.dart';
import 'package:schoolboom/game/engine.dart';
import 'package:schoolboom/game/level.dart';

Engine trial(Trial t, {int goal = 50, int bots = 0}) {
  final base = const CustomSchool(id: 1, gym: true).toStage();
  return Engine(
    Stage(
      name: '시험용',
      desc: '',
      time: 60,
      tough: 2,
      theme: SkyTheme.day,
      blocks: base.blocks,
      rooms: const [],
      bots: bots,
    ),
    seed: 1,
    goal: goal,
    trial: t,
    levels: {for (final k in Tool.values) k: t.tools.contains(k) ? 3 : 0},
  );
}

void run(Engine g, double seconds) {
  for (var i = 0; i < seconds * 60; i++) {
    g.step(1 / 60);
  }
}

void main() {
  test('빌려준 도구만 쓸 수 있고, 처음부터 쓸 수 있는 도구가 골라져 있다', () {
    final g = trial(const Trial(tools: {Tool.paw}));
    expect(g.tool, Tool.paw);
    g.select(Tool.hammer);
    expect(g.tool, Tool.paw);
  });

  test('횟수를 다 쓰면 여파가 끝난 뒤 실패한다', () {
    final g = trial(const Trial(tools: {Tool.bomb}, uses: 2), goal: 90);
    for (var i = 0; i < 4; i++) {
      g
        ..pointerDown(450, ground - 60)
        ..pointerUp();
      run(g, 1.6);
    }
    expect(g.usesLeft, 0);
    run(g, 6);
    expect(g.passed, isFalse);
    expect(g.phase, isNot(Phase.play));
    expect(g.failReason, contains('다 썼어요'));
  });

  test('지켜야 하는 건물은 파괴율에서 빠지고, 많이 부서지면 실패한다', () {
    final g = trial(
      const Trial(tools: {Tool.hammer}, guard: Guard.gym),
      goal: 90,
    );
    final gym = g.stage.blocks.firstWhere((b) => b.gym);
    expect(g.guardTotal, greaterThan(100));
    g.blast((gym.x + gym.w / 2) * cell, ground - 100, 20, 999);
    expect(g.percent, 0);
    expect(g.guardDead, greaterThan(0));
    g.blast((gym.x + gym.w / 2) * cell, ground - 60, 160, 999);
    g.step(1 / 60);
    expect(g.phase, Phase.ending);
    expect(g.passed, isFalse);
    expect(g.failReason, contains('체육관'));
  });

  test('파괴율을 넘겨도 다른 조건이 남으면 통과가 아니다', () {
    final g = trial(
      const Trial(tools: {Tool.hammer}, kills: 1),
      goal: 5,
      bots: 1,
    );
    g.blast(400, ground - 60, 150, 999);
    run(g, 5);
    expect(g.percent, greaterThan(5));
    expect(g.phase, Phase.play);
    final b = g.hazards.bots.single;
    g.blast(b.x, b.y, 10, 999);
    g.step(1 / 60);
    expect(g.passed, isTrue);
  });

  test('약점은 더 세고 저항은 더 약하다', () {
    double power(Build b, Tool t) {
      final s = stages.first;
      return Engine(
        Stage(
          name: '',
          desc: '',
          time: 1,
          tough: 1,
          theme: s.theme,
          blocks: s.blocks,
          rooms: const [],
          build: b,
        ),
      ).power(t);
    }

    expect(power(Build.brick, Tool.ball), weakPower);
    expect(power(Build.brick, Tool.laser), strongPower);
    expect(power(Build.brick, Tool.bomb), 1);
    for (final b in Build.values) {
      final a = affinities[b]!;
      expect(a.weak.intersection(a.strong), isEmpty, reason: b.label);
    }
  });

  test('챌린지 20개의 조건이 스테이지와 맞는다', () {
    expect(challenges.length, 20);
    for (final c in challenges) {
      final t = c.trial, why = '${c.number} ${c.title}';
      expect(t.tools, isNotEmpty, reason: why);
      if (t.guard == Guard.gym) {
        expect(c.stage.blocks.any((b) => b.gym), isTrue, reason: why);
      }
      if (t.kills != null) {
        expect(c.stage.bots, greaterThan(0), reason: why);
      }
      if (t.uses != null) {
        // 횟수를 셀 수 없는 도구가 섞이면 안 된다
        expect(t.tools.contains(Tool.hammer), isFalse, reason: why);
        expect(t.tools.contains(Tool.ball), isFalse, reason: why);
      }
      if (c.stage.boss?.seize ?? false) {
        expect(t.tools.length, greaterThan(1), reason: why);
      }
      final g = Engine(c.stage, goal: c.goal, trial: t, levels: c.levels);
      run(g, 2);
      expect(g.dead, 0, reason: why);
    }
  });

  test('처음 세 개가 열려 있고, 통과할 때마다 하나씩 더 열린다', () {
    final r = Records(null);
    expect(r.challengeOpen(3), isTrue);
    expect(r.challengeOpen(4), isFalse);
    expect(r.clearChallenge(2, 1), challengeBonus(2));
    expect(r.clearChallenge(2, 3), 0);
    expect(r.challengeStars(2), 3);
    expect(r.challengeOpen(4), isTrue);
    expect(Level.challenge(challenges.last).next, isNull);
    expect(Level.challenge(challenges.first).next!().challenge!.number, 2);
  });
}
