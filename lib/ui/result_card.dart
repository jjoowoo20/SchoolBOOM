import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/engine.dart';
import '../game/level.dart';
import 'theme.dart';
import 'widgets.dart';

/// 게임이 끝나면 나오는 철거 성적표.
class ResultCard extends StatelessWidget {
  const ResultCard({
    super.key,
    required this.engine,
    required this.level,
    required this.newRecord,
    required this.coins,
    required this.onShop,
    required this.onHome,
    required this.onRetry,
    this.onNext,
  });
  final Engine engine;
  final Level level;
  final bool newRecord;
  final int coins; // 이번 판에서 받은 코인
  final VoidCallback onHome, onRetry, onShop;
  final VoidCallback? onNext;

  String _failNote(Engine g) {
    if (g.failReason.isNotEmpty) return '${g.failReason} 다른 방법을 써보세요.';
    final left = level.goal! - g.percent;
    if (left <= 0) return '파괴율은 넘겼는데 다른 조건이 남았어요.';
    return level.challenge == null
        ? '목표까지 $left% 남았어요. 약점인 도구를 키워서 다시 도전해보세요.'
        : '목표까지 $left% 남았어요. 아깝네요!';
  }

  @override
  Widget build(BuildContext context) {
    final g = engine, mission = level.mission;
    final result = mission == null
        ? gradeFor(g.percent, picture: level.workshop)
        : g.passed
        ? (grade: '합', note: level.ending)
        : (grade: '재', note: _failNote(g));
    TableRow row(String k, String v, [TextStyle? style]) => TableRow(
      children: [
        Container(
          color: const Color(0xFFF0E8D0),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(k, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Text(
            v,
            style: style ?? const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Palette.paper,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0xFFCDBF9C)),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Palette.ink, fontSize: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            mission == null
                                ? '철거 성적표'
                                : '$mission ${g.passed ? '통과' : '실패'}',
                            style: display(32, Palette.ink),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('${g.stage.name}${g.free ? ' (자유 모드)' : ''}'),
                        if (mission != null) ...[
                          const SizedBox(height: 6),
                          StarRow(g.stars, size: 28),
                        ],
                      ],
                    ),
                  ),
                  _Stamp(result.grade),
                ],
              ),
              const SizedBox(height: 14),
              Table(
                border: TableBorder.all(
                  color: const Color(0xFF6E675A),
                  width: 1.5,
                ),
                columnWidths: const {0: FractionColumnWidth(.42)},
                defaultVerticalAlignment:
                    TableCellVerticalAlignment.intrinsicHeight,
                children: [
                  row(
                    '파괴율',
                    mission == null
                        ? '${g.percent}%'
                        : '${g.percent}% (목표 ${level.goal}%)',
                  ),
                  row('최대 연쇄', '${comma(g.bestStreak)}칸'),
                  if (g.timed || g.free) row('시간 보너스', '+${comma(g.bonus)}'),
                  row(
                    '총점',
                    '${comma(g.finalScore)}점',
                    display(24, Palette.ink),
                  ),
                  if (!g.free) row('받은 코인', '+${comma(coins)}'),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '${result.note}${newRecord ? ' 최고 기록!' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              if (onNext != null) ...[
                BoardButton(
                  mission == null
                      ? '다음 학교'
                      : (level.challenge == null ? '다음 챕터' : '다음 챌린지'),
                  primary: true,
                  onPressed: onNext!,
                ),
                const SizedBox(height: 8),
              ],
              BoardButton('도구 창고', color: Palette.ink, onPressed: onShop),
              const SizedBox(height: 8),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: BoardButton(
                      mission == null
                          ? (level.workshop ? '그림 바꾸기' : '학교 고르기')
                          : (level.challenge == null ? '챕터 고르기' : '챌린지 고르기'),
                      color: Palette.ink,
                      onPressed: onHome,
                    ),
                  ),
                  Expanded(
                    child: BoardButton(
                      '다시 부수기',
                      color: Palette.ink,
                      onPressed: onRetry,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 빨간 도장처럼 찍히는 성적.
class _Stamp extends StatelessWidget {
  const _Stamp(this.grade);
  final String grade;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 2.6, end: 1.0),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 420),
    curve: Curves.easeInCubic,
    builder: (_, z, child) => Opacity(
      opacity: ((2.6 - z) / 1.6).clamp(0, 1),
      child: Transform.rotate(
        angle: -.2,
        child: Transform.scale(scale: z, child: child),
      ),
    ),
    child: Container(
      width: 84,
      height: 84,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Palette.red, width: 6),
      ),
      child: Text(grade, style: display(48, Palette.red)),
    ),
  );
}
