import 'package:flutter/material.dart';

import '../game/challenge.dart';
import '../game/config.dart';
import '../game/level.dart';
import '../game/story.dart';
import 'theme.dart';
import 'tool_bar.dart' show ToolIcon;
import 'widgets.dart';

/// 시작하기 전에 보여주는 작업 지시서. 시작하면 true.
Future<bool?> showJobSheet(BuildContext context, Level level) =>
    showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: SingleChildScrollView(child: _JobSheet(level)),
      ),
    );

class _JobSheet extends StatelessWidget {
  const _JobSheet(this.level);
  final Level level;

  @override
  Widget build(BuildContext context) {
    final chapter = level.chapter, challenge = level.challenge;
    final stage = level.stage, trial = challenge?.trial;
    const bold = TextStyle(fontWeight: FontWeight.w700);
    final bonus = chapter != null
        ? chapterBonus(chapter.number)
        : challengeBonus(challenge!.number);
    final rules = _rules(trial), warnings = _warnings(stage);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: Palette.paper,
          borderRadius: BorderRadius.circular(4),
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Palette.ink, fontSize: 16, height: 1.4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    chapter != null
                        ? '작업 지시서 ${chapter.number}호'
                        : '챌린지 ${challenge!.number}',
                    style: bold,
                  ),
                  if (stage.boss != null) ...[
                    const SizedBox(width: 8),
                    const BossTag(),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(stage.name, style: display(30, Palette.ink)),
              ),
              if (chapter != null) ...[
                const SizedBox(height: 4),
                Text(chapter.title, style: bold),
              ],
              const SizedBox(height: 10),
              Text(chapter?.story ?? challenge!.story),
              const SizedBox(height: 14),
              Text(
                '소재: ${stage.build.label}\n'
                '목표 파괴율: ${level.goal}%\n'
                '제한 시간: ${stage.time.round()}초\n'
                '첫 통과 보너스: ${comma(bonus)}코인',
                style: bold,
              ),
              if (rules.isNotEmpty)
                _note(rules.join('\n'), const Color(0x334DA3E0)),
              if (trial != null) ...[
                const SizedBox(height: 12),
                Text('빌려주는 도구 (${challenge!.toolLevel}레벨)', style: bold),
                const SizedBox(height: 6),
                _tools(trial.tools),
              ] else ...[
                const SizedBox(height: 12),
                const Text('잘 먹히는 도구', style: bold),
                const SizedBox(height: 6),
                _tools(affinities[stage.build]!.weak),
                const SizedBox(height: 10),
                const Text('잘 안 먹히는 도구', style: bold),
                const SizedBox(height: 6),
                _tools(affinities[stage.build]!.strong),
              ],
              if (warnings.isNotEmpty)
                _note(warnings.join('\n'), const Color(0x1FE0402B)),
              const SizedBox(height: 8),
              const Text(
                '시간이 많이 남을수록 별을 더 받아요.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 16),
              BoardButton(
                '철거 시작',
                primary: true,
                onPressed: () => Navigator.of(context).pop(true),
              ),
              const SizedBox(height: 8),
              BoardButton(
                '돌아가기',
                color: Palette.ink,
                onPressed: () => Navigator.of(context).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _note(String text, Color color) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(10),
    color: color,
    child: Text(text, style: const TextStyle(fontSize: 14, height: 1.45)),
  );

  Widget _tools(Set<Tool> tools) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final t in tools)
        Container(
          padding: const EdgeInsets.fromLTRB(6, 4, 9, 4),
          decoration: BoxDecoration(
            color: Palette.board,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ToolIcon(t, size: 24),
              const SizedBox(width: 5),
              Text(
                t.label,
                style: const TextStyle(
                  color: Palette.chalk,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

List<String> _rules(Trial? t) => [
  if (t?.uses case final n?) '도구는 모두 합쳐 $n번만 쓸 수 있어요.',
  if (t?.guard case final g?)
    '${g.label}을 지키세요. ${Trial.guardLimit}% 부서지면 실패예요.',
  if (t?.streak case final n?) '$n연쇄를 만들어야 해요.',
  if (t?.kills case final n?) '수리 로봇을 $n대 떨어뜨려야 해요.',
];

List<String> _warnings(Stage s) => [
  if (s.boss?.shield ?? false) '방어막: 깨질 때까지 두들겨야 학교에 피해가 들어가요.',
  if (s.boss?.seize ?? false) '압수: 쓰던 도구를 잠깐 빼앗아요. 바로 다른 도구로 바꾸세요.',
  if (s.bots > 0) '수리 로봇 ${s.bots}대: 부순 곳을 고쳐요. 때려서 떨어뜨리세요.',
];

class BossTag extends StatelessWidget {
  const BossTag({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: Palette.red,
      borderRadius: BorderRadius.circular(5),
    ),
    child: const Text(
      '보스',
      style: TextStyle(
        color: Colors.white,
        fontSize: 12,
        height: 1.3,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}
