import 'package:flutter/material.dart';

import '../game/config.dart';
import '../game/school_art.dart';
import '../main.dart';
import 'game_screen.dart';
import 'shop_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key, required this.assets});
  final GameAssets assets;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  bool _free = false;

  Future<void> _start(int stage) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            GameScreen(assets: widget.assets, stage: stage, free: _free),
      ),
    );
    if (mounted) setState(() {}); // 최고 점수와 코인 갱신
  }

  Future<void> _openShop() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ShopScreen(assets: widget.assets),
      ),
    );
    if (mounted) setState(() {});
  }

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
                      _stageList(wide),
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
    final cards = [
      for (final (i, art) in widget.assets.arts.indexed)
        _StageCard(
          art: art,
          best: widget.assets.records.best(i),
          vertical: wide,
          onTap: () => _start(i),
        ),
    ];
    if (wide) {
      return IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [for (final c in cards) Expanded(child: c)],
        ),
      );
    }
    return Column(spacing: 10, children: cards);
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
  });
  final SchoolArt art;
  final int best;
  final bool vertical;
  final VoidCallback onTap;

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
    final picture = CustomPaint(painter: _ThumbPainter(art));
    return Material(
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
                  ],
                ),
        ),
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.art);
  final SchoolArt art;

  @override
  void paint(Canvas canvas, Size size) {
    final st = art.stage;
    final src = Rect.fromLTRB(
      st.left * tile,
      st.top * tile,
      st.right * tile,
      rows * tile,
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
