import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/level.dart';
import '../game/school_art.dart';
import '../game/story.dart';
import '../main.dart';
import 'game_screen.dart';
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
    final start = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: SingleChildScrollView(child: _Briefing(c)),
      ),
    );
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
                        const _BossTag(),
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

/// 챕터를 시작하기 전에 보여주는 작업 지시서.
class _Briefing extends StatelessWidget {
  const _Briefing(this.chapter);
  final Chapter chapter;

  @override
  Widget build(BuildContext context) {
    final c = chapter;
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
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
                  Text('작업 지시서 ${c.number}호', style: bold),
                  if (c.stage.boss != null) ...[
                    const SizedBox(width: 8),
                    const _BossTag(),
                  ],
                ],
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(c.stage.name, style: display(30, Palette.ink)),
              ),
              const SizedBox(height: 4),
              Text(c.title, style: bold),
              const SizedBox(height: 10),
              Text(c.story),
              const SizedBox(height: 14),
              Text(
                '소재: ${c.stage.build.label}\n'
                '목표 파괴율: ${c.goal}%\n'
                '제한 시간: ${c.stage.time.round()}초\n'
                '첫 통과 보너스: ${comma(chapterBonus(c.number))}코인',
                style: bold,
              ),
              if (_warnings(c.stage).isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  color: const Color(0x1FE0402B),
                  child: Text(
                    _warnings(c.stage).join('\n'),
                    style: const TextStyle(fontSize: 14, height: 1.45),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Text(
                '시간이 많이 남을수록 별을 더 받아요.',
                style: TextStyle(fontSize: 14),
              ),
              const SizedBox(height: 18),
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
}

List<String> _warnings(Stage s) => [
  if (s.boss?.shield ?? false) '방어막: 깨질 때까지 두들겨야 학교에 피해가 들어가요.',
  if (s.boss?.seize ?? false) '압수: 쓰던 도구를 잠깐 빼앗아요. 바로 다른 도구로 바꾸세요.',
  if (s.bots > 0) '수리 로봇 ${s.bots}대: 부순 곳을 고쳐요. 때려서 떨어뜨리세요.',
];

class _BossTag extends StatelessWidget {
  const _BossTag();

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
