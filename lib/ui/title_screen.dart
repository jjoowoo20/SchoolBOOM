import 'package:flutter/material.dart';

import '../game/challenge.dart';
import '../game/config.dart';
import '../game/custom_school.dart';
import '../game/level.dart';
import '../game/school_art.dart';
import '../game/story.dart';
import '../main.dart';
import 'builder_screen.dart';
import 'challenge_screen.dart';
import 'game_screen.dart';
import 'shop_screen.dart';
import 'story_screen.dart';
import 'theme.dart';
import 'widgets.dart';
import 'workshop_screen.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key, required this.assets});
  final GameAssets assets;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  bool _free = false;

  bool _loading = false;

  Future<void> _start(Level level) async {
    if (_loading) return;
    _loading = true;
    final art = await SchoolArt.paint(level.stage);
    _loading = false;
    if (!mounted) return art.dispose();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GameScreen(
          assets: widget.assets,
          art: art,
          level: level,
          free: _free,
        ),
      ),
    );
    if (mounted) setState(() {}); // 최고 점수와 코인 갱신
  }

  Future<void> _openBuilder([CustomSchool? school]) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BuilderScreen(assets: widget.assets, school: school),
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

  Future<void> _openStory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StoryScreen(assets: widget.assets),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _storyButton() {
    final records = widget.assets.records;
    final done = chapters.where((c) => records.chapterStars(c.number) > 0);
    return FilledButton(
      key: const ValueKey('story'),
      onPressed: _openStory,
      style: FilledButton.styleFrom(
        backgroundColor: Palette.yellow,
        foregroundColor: Palette.ink,
        minimumSize: const Size(double.infinity, 76),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('스토리 모드', style: display(28, Palette.ink)),
          const SizedBox(height: 3),
          Text(
            '${done.length} / ${chapters.length} 챕터 통과',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Future<void> _openWorkshop() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkshopScreen(assets: widget.assets),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openChallenges() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChallengeScreen(assets: widget.assets),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _challengeButton() => FilledButton(
    key: const ValueKey('challenge'),
    onPressed: _openChallenges,
    style: FilledButton.styleFrom(
      backgroundColor: Palette.red,
      foregroundColor: Colors.white,
      minimumSize: const Size(double.infinity, 66),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('챌린지 모드', style: display(24, Colors.white)),
        const SizedBox(height: 2),
        Text(
          '${widget.assets.records.challengesDone} / ${challenges.length} 통과',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _wallet() {
    final records = widget.assets.records;
    final canBuy = Tool.values.any(records.canBuy);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 18,
      runSpacing: 8,
      children: [
        CoinLabel(records.coins, size: 24),
        BoardButton('도구 창고', primary: canBuy, onPressed: _openShop),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF4DB4DC), Color(0xFFBFE8EA)],
        ),
      ),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Chalkboard(
              child: LayoutBuilder(
                builder: (context, box) {
                  final wide = box.maxWidth > 560;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Transform.rotate(
                        angle: -.035,
                        child: FittedBox(
                          child: Text('학교 부수기', style: display(wide ? 88 : 58)),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        '방학이라 학교는 텅 비었어요.\n마음껏 부수세요.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Palette.chalk, fontSize: 16),
                      ),
                      const SizedBox(height: 20),
                      _storyButton(),
                      const SizedBox(height: 10),
                      _challengeButton(),
                      const SizedBox(height: 20),
                      Text('자유롭게 부수기', style: display(24)),
                      const SizedBox(height: 10),
                      _stageList(wide),
                      _customList(wide),
                      const SizedBox(height: 10),
                      BoardButton('워크샵: 내 그림 부수기', onPressed: _openWorkshop),
                      const SizedBox(height: 16),
                      _wallet(),
                      const SizedBox(height: 6),
                      _freeToggle(),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _stageList(bool wide) {
    final records = widget.assets.records;
    return _grid(wide, [
      for (final (i, art) in widget.assets.thumbs.indexed)
        _StageCard(
          art: art,
          best: records.best('$i'),
          vertical: wide,
          onTap: () => _start(Level.basic(i)),
        ),
    ]);
  }

  Widget _customList(bool wide) {
    final records = widget.assets.records, customs = records.customs;
    final full = customs.length >= CustomSchool.maxSaved;
    return Column(
      children: [
        if (customs.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('나만의 학교', style: display(24)),
          const SizedBox(height: 10),
          _grid(wide, [
            for (final c in customs)
              _StageCard(
                art: widget.assets.customThumbs[c.id]!,
                best: records.best('c${c.id}'),
                vertical: wide,
                onTap: () => _start(Level.custom(c)),
                onEdit: () => _openBuilder(c),
              ),
          ]),
        ],
        const SizedBox(height: 12),
        if (full)
          const Text(
            '학교는 ${CustomSchool.maxSaved}개까지 만들 수 있어요',
            style: TextStyle(color: Palette.chalk),
          )
        else
          BoardButton('나만의 학교 만들기', onPressed: _openBuilder),
      ],
    );
  }

  Widget _grid(bool wide, List<Widget> cards) {
    if (!wide) return Column(spacing: 10, children: cards);
    return Column(
      spacing: 12,
      children: [
        for (var i = 0; i < cards.length; i += 3)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                for (var k = i; k < i + 3; k++)
                  Expanded(
                    child: k < cards.length ? cards[k] : const SizedBox(),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _freeToggle() => Material(
    type: MaterialType.transparency,
    child: CheckboxListTile(
      value: _free,
      onChanged: (v) => setState(() => _free = v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: Palette.yellow,
      checkColor: Palette.ink,
      side: const BorderSide(color: Palette.chalk, width: 2),
      title: const Text(
        '자유 모드',
        style: TextStyle(color: Palette.chalk, fontWeight: FontWeight.w700),
      ),
      subtitle: const Text(
        '시간제한 없이, 도구 대기시간 거의 없이. 코인은 안 나와요',
        style: TextStyle(color: Palette.chalk),
      ),
    ),
  );
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.art,
    required this.best,
    required this.vertical,
    required this.onTap,
    this.onEdit,
  });
  final SchoolArt art;
  final int best;
  final bool vertical;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final st = art.stage;
    final align = vertical ? TextAlign.center : TextAlign.start;
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: vertical
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(st.name, style: display(21)),
        ),
        const SizedBox(height: 4),
        Text(
          '${st.desc}, ${st.time.round()}초'
          '${best > 0 ? '\n최고 ${comma(best)}점' : ''}',
          textAlign: align,
          style: const TextStyle(color: Palette.chalk, fontSize: 13),
        ),
      ],
    );
    final picture = SchoolPicture(art);
    final card = Material(
      color: Palette.boardDark,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: Palette.chalk.withValues(alpha: .45),
          width: 1.5,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: vertical
              ? Column(
                  children: [
                    SizedBox(
                      height: 110,
                      width: double.infinity,
                      child: picture,
                    ),
                    const SizedBox(height: 10),
                    info,
                  ],
                )
              : Row(
                  children: [
                    SizedBox(width: 108, height: 72, child: picture),
                    const SizedBox(width: 14),
                    Expanded(child: info),
                    if (onEdit != null) const SizedBox(width: 36),
                  ],
                ),
        ),
      ),
    );
    if (onEdit == null) return card;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        card,
        Positioned(
          top: 2,
          right: 2,
          child: IconButton(
            onPressed: onEdit,
            tooltip: '${st.name} 고치기',
            icon: const Icon(Icons.edit_rounded, color: Palette.yellow),
          ),
        ),
      ],
    );
  }
}

/// 학교의 작은 그림. 주어진 자리에 맞춰 바닥에 붙여 그린다.
class SchoolPicture extends StatelessWidget {
  const SchoolPicture(this.art, {super.key});
  final SchoolArt art;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.infinite, painter: _ThumbPainter(art));
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.art);
  final SchoolArt art;

  @override
  void paint(Canvas canvas, Size size) {
    final st = art.stage;
    final px = art.image.width / cols; // 그림에서 한 칸의 크기
    final src = Rect.fromLTRB(
      st.left * px,
      st.top * px,
      st.right * px,
      rows * px,
    );
    final fit = applyBoxFit(BoxFit.contain, src.size, size).destination;
    canvas.drawImageRect(
      art.image,
      src,
      Alignment.bottomCenter.inscribe(fit, Offset.zero & size),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(_ThumbPainter old) => old.art != art;
}
