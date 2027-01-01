import 'challenge.dart';
import 'config.dart';
import 'custom_school.dart';
import 'story.dart';

/// 지금 하는 판: 기본 학교, 직접 만든 학교, 스토리 챕터, 챌린지 중 하나.
class Level {
  Level._(
    this.stage,
    this.recordId, {
    this.custom = false,
    this.chapter,
    this.challenge,
    this.next,
  });

  factory Level.basic(int i) => Level._(
    stages[i],
    '$i',
    next: i + 1 < stages.length ? () => Level.basic(i + 1) : null,
  );

  factory Level.custom(CustomSchool c) =>
      Level._(c.toStage(), 'c${c.id}', custom: true);

  /// 내 그림을 부수는 판.
  factory Level.workshop(Stage stage) =>
      Level._(stage, 'workshop', custom: true);

  bool get workshop => stage.picture != null;

  factory Level.story(Chapter c) => Level._(
    c.stage,
    's${c.number}',
    chapter: c,
    next: c.number < chapters.length
        ? () => Level.story(chapters[c.number])
        : null,
  );

  factory Level.challenge(Challenge c) => Level._(
    c.stage,
    'h${c.number}',
    challenge: c,
    next: c.number < challenges.length
        ? () => Level.challenge(challenges[c.number])
        : null,
  );

  final Stage stage;
  final String recordId; // 최고 점수를 저장하는 이름
  final bool custom; // 직접 만든 학교나 내 그림. 코인을 절반만 준다
  final Chapter? chapter;
  final Challenge? challenge;

  /// 이어서 할 다음 판을 만든다. 없으면 null.
  final Level Function()? next;

  int? get goal => chapter?.goal ?? challenge?.goal;

  /// 통과해야 하는 판의 이름. 자유롭게 부수는 판이면 null.
  String? get mission => chapter != null
      ? '챕터 ${chapter!.number}'
      : challenge != null
      ? '챌린지 ${challenge!.number}'
      : null;

  String get ending => chapter?.ending ?? challenge?.ending ?? '';
}
