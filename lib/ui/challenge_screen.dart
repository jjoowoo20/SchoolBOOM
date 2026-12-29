import 'package:flutter/material.dart';

import '../game/challenge.dart';
import '../game/level.dart';
import '../game/school_art.dart';
import '../main.dart';
import 'game_screen.dart';
import 'job_sheet.dart';
import 'theme.dart';
import 'tool_bar.dart' show ToolIcon;
import 'widgets.dart';

/// 챌린지를 고르는 화면.
class ChallengeScreen extends StatefulWidget {
  const ChallengeScreen({super.key, required this.assets});
  final GameAssets assets;

  @override
  State<ChallengeScreen> createState() => _ChallengeScreenState();
}

class _ChallengeScreenState extends State<ChallengeScreen> {
  bool _loading = false;

  Future<void> _open(Challenge c) async {
    final level = Level.challenge(c);
    if (await showJobSheet(context, level) != true || _loading) return;
    _loading = true;
    final art = await SchoolArt.paint(level.stage);
    _loading = false;
    if (!mounted) return art.dispose();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            GameScreen(assets: widget.assets, art: art, level: level),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final records = widget.assets.records;
    return Scaffold(
      backgroundColor: Palette.board,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 10, 16, 4),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        tooltip: '뒤로',
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Palette.chalk,
                        ),
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('챌린지 모드', style: display(28)),
                        ),
                      ),
                      Text(
                        '${records.challengesDone}/${challenges.length}',
                        style: display(22, Palette.yellow),
                      ),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Text(
                    '도구는 빌려드려요. 조건을 지키면서 깨보세요!',
                    style: TextStyle(color: Palette.chalk),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final perRow = box.maxWidth > 640 ? 2 : 1;
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                        children: [
                          for (var i = 0; i < challenges.length; i += perRow)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 10,
                                  children: [
                                    for (var k = i; k < i + perRow; k++)
                                      Expanded(child: _card(challenges[k])),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Challenge c) {
    final records = widget.assets.records;
    final open = records.challengeOpen(c.number);
    final stars = records.challengeStars(c.number);
    return Material(
      key: ValueKey('challenge_${c.number}'),
      color: Palette.boardDark,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: open ? () => _open(c) : null,
        child: Opacity(
          opacity: open ? 1 : .5,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                SizedBox(
                  width: 40,
                  child: Text('${c.number}', style: display(28)),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(c.title, style: display(19)),
                      const SizedBox(height: 4),
                      Text(
                        _summary(c),
                        style: const TextStyle(
                          color: Palette.chalk,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        children: [
                          for (final t in c.trial.tools) ToolIcon(t, size: 24),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (open)
                  StarRow(stars)
                else
                  const Icon(Icons.lock_rounded, color: Palette.chalk),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _summary(Challenge c) => [
    '목표 ${c.goal}%',
    '${c.stage.time.round()}초',
    if (c.trial.uses case final n?) '$n번만',
    if (c.trial.guard case final g?) '${g.label} 지키기',
    if (c.trial.streak case final n?) '$n연쇄',
    if (c.trial.kills case final n?) '로봇 $n대 격추',
    if (c.stage.boss?.shield ?? false) '방어막',
    if (c.stage.boss?.seize ?? false) '압수',
  ].join(', ');
}
