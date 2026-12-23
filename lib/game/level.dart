import 'config.dart';
import 'custom_school.dart';
import 'story.dart';

/// 지금 하는 판: 기본 학교, 직접 만든 학교, 스토리 챕터 중 하나.
class Level {
  Level.basic(int i)
    : stage = stages[i],
      recordId = '$i',
      custom = false,
      chapter = null,
      _index = i;

  Level.custom(CustomSchool c)
    : stage = c.toStage(),
      recordId = 'c${c.id}',
      custom = true,
      chapter = null,
      _index = -1;

  Level.story(Chapter this.chapter)
    : stage = chapter.stage,
      recordId = 's${chapter.number}',
      custom = false,
      _index = chapter.number - 1;

  final Stage stage;
  final String recordId; // 최고 점수를 저장하는 이름
  final bool custom;
  final Chapter? chapter;
  final int _index;

  /// 이어서 할 다음 판. 없으면 null.
  Level? get next {
    if (custom) return null;
    final i = _index + 1;
    if (chapter != null) {
      return i < chapters.length ? Level.story(chapters[i]) : null;
    }
    return i < stages.length ? Level.basic(i) : null;
  }
}
