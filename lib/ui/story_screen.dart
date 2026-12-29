import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/level.dart';
import '../game/school_art.dart';
import '../game/story.dart';
import '../main.dart';
import 'game_screen.dart';
import 'job_sheet.dart';
import 'shop_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// 스토리 모드의 챕터를 고르는 화면.
class StoryScreen extends StatefulWidget {
  const StoryScreen({super.key, required this.assets});
  final GameAssets assets;

  @override
  State<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends State<StoryScreen> {
  bool _loading = false;

  Future<void> _open(Chapter c) async {
    final start = await showJobSheet(context, Level.story(c));
    if (start != true || _loading) return;
    _loading = true;
    final level = Level.story(c), art = await SchoolArt.paint(level.stage);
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

  Future<void> _openShop() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScreen(assets: widget.assets),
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
                  padding: const EdgeInsets.fromLTRB(6, 10, 12, 4),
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
                          child: Text('스토리 모드', style: display(28)),
                        ),
                      ),
                      const Icon(
                        Icons.star_rounded,
                        color: Palette.yellow,
                        size: 24,
                      ),
                      Text(
                        ' ${records.totalStars}/${chapters.length * 3}',
                        style: display(20, Palette.yellow),
                      ),
                      const SizedBox(width: 10),
                      BoardButton('창고', onPressed: _openShop),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final perRow = box.maxWidth > 720 ? chaptersPerBuild : 2;
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                        children: [
                          for (final b in Build.values)
                            ..._section(
                              b,
                              chapters
                                  .where((c) => c.stage.build == b)
                                  .toList(),
                              perRow,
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

  List<Widget> _section(Build b, List<Chapter> list, int perRow) => [
    Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 8),
      child: Text('${b.label} 학교', style: display(20, Palette.yellow)),
    ),
    for (var i = 0; i < list.length; i += perRow)
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              for (var k = i; k < i + perRow; k++)
                Expanded(
                  child: k < list.length ? _card(list[k]) : const SizedBox(),
                ),
            ],
          ),
        ),
      ),
  ];

  Widget _card(Chapter c) {
    final records = widget.assets.records;
    final open = records.chapterOpen(c.number);
    final stars = records.chapterStars(c.number);
    final next = open && stars == 0;
    return Semantics(
      button: true,
      enabled: open,
      child: Material(
        key: ValueKey('chapter_${c.number}'),
        color: Palette.boardDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: next
              ? const BorderSide(color: Palette.yellow, width: 3)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: open ? () => _open(c) : null,
          child: Opacity(
            opacity: open ? 1 : .5,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${c.number}', style: display(30)),
                      if (c.stage.boss != null) ...[
                        const SizedBox(width: 6),
                        const BossTag(),
                      ],
                      const Spacer(),
                      if (open)
                        StarRow(stars)
                      else
                        const Icon(
                          Icons.lock_rounded,
                          color: Palette.chalk,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    c.stage.name,
                    style: const TextStyle(
                      color: Palette.chalk,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.title}\n목표 ${c.goal}%, ${c.stage.time.round()}초',
                    style: const TextStyle(color: Palette.chalk, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
