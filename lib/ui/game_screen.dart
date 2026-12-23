import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Viewport;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/config.dart';
import '../game/engine.dart';
import '../game/renderer.dart';
import '../main.dart';
import 'result_card.dart';
import 'shop_screen.dart';
import 'theme.dart';
import 'tool_bar.dart';
import 'widgets.dart';

class _Frame extends ChangeNotifier {
  void tick() => notifyListeners();
}

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.assets,
    required this.stage,
    this.free = false,
  });
  final GameAssets assets;
  final int stage;
  final bool free;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const _dt = 1 / 60;

  late int _stage = widget.stage;
  late Engine _g;
  late WorldRenderer _renderer;
  late final Ticker _ticker;
  final _frame = _Frame();
  Viewport? _view;
  Duration _last = Duration.zero;
  double _acc = 0;
  bool _paused = false, _newRecord = false, _showResult = false;
  bool _calm = false;
  int? _pointer;
  Timer? _tipTimer;
  bool _tip = true;
  String _tipText = '';
  int _coins = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _renderer = WorldRenderer(widget.assets.arts[_stage]);
    _newEngine();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _renderer.calm = _calm = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tipTimer?.cancel();
    _ticker.dispose();
    _frame.dispose();
    _renderer.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _newEngine() {
    _g = Engine(
      stages[_stage],
      free: widget.free,
      levels: widget.assets.records.levels,
      onSound: widget.assets.sound.play,
    );
    _g.sound(Sfx.bell);
    _acc = 0;
    _pointer = null;
    _paused = _newRecord = _showResult = false;
    _showTip();
  }

  void _restart([int? stage]) => setState(() {
    if (stage != null && stage != _stage) {
      _stage = stage;
      _renderer.dispose();
      _renderer = WorldRenderer(widget.assets.arts[stage])..calm = _calm;
      _view = null;
    }
    _newEngine();
  });

  void _onTick(Duration now) {
    final real = min(.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (!_paused) {
      final g = _g;
      g.slow = max(0, g.slow - real);
      g.shake *= exp(-real * 7);
      g.flash *= exp(-real * 6);
      _acc += real * (g.slow > 0 && !_calm ? .4 : 1);
      while (_acc >= _dt) {
        g.step(_dt);
        _acc -= _dt;
      }
      if (g.phase == Phase.result && !_showResult) {
        setState(() {
          _showResult = true;
          _newRecord =
              !widget.free &&
              widget.assets.records.submit(_stage, g.finalScore);
          _coins = widget.free ? 0 : coinsFor(g.finalScore);
          widget.assets.records.addCoins(_coins);
        });
      }
    }
    _frame.tick();
  }

  void _pause() {
    if (_paused || _g.phase != Phase.play) return;
    _g.pointerUp();
    _pointer = null;
    setState(() => _paused = true);
  }

  void _resume() => setState(() => _paused = false);

  void _finish() {
    _resume();
    _g.finish();
  }

  void _home() => Navigator.of(context).pop();

  void _openShop() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ShopScreen(assets: widget.assets)),
  );

  void _toggleMute() => setState(() {
    final s = widget.assets.sound;
    widget.assets.records.muted = s.muted = !s.muted;
  });

  void _showTip([String? message]) {
    _tip = true;
    _tipText = message ?? _g.tool.tip;
    _tipTimer?.cancel();
    _tipTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _tip = false);
    });
  }

  void _select(Tool t) {
    if (_g.phase != Phase.play || _paused) return;
    _g.sound(Sfx.click);
    if (!_g.unlocked(t)) {
      setState(
        () =>
            _showTip('${t.label}: 도구 창고에서 ${comma(t.unlockCost)}코인에 해금할 수 있어요'),
      );
      return;
    }
    setState(() {
      _g.select(t);
      _showTip();
    });
  }

  // ───────── 입력 ─────────
  void _onDown(PointerDownEvent e) {
    if (_pointer != null || _paused || e.buttons & kPrimaryButton == 0) return;
    _pointer = e.pointer;
    _renderer.showAim = e.kind == PointerDeviceKind.mouse;
    final p = _view!.toWorld(e.localPosition);
    _g.pointerDown(p.dx, p.dy);
  }

  void _onMove(PointerEvent e) {
    if (_paused || (_pointer != null && e.pointer != _pointer)) return;
    if (e is PointerHoverEvent) _renderer.showAim = true;
    final p = _view!.toWorld(e.localPosition);
    _g.pointerMove(p.dx, p.dy);
  }

  void _onUp(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _g.pointerUp();
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
      _paused ? _resume() : _pause();
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.keyM) {
      _toggleMute();
      return KeyEventResult.handled;
    }
    final n = int.tryParse(e.character ?? '');
    if (n == null || n < 1 || n > Tool.values.length) {
      return KeyEventResult.ignored;
    }
    _select(Tool.values[n - 1]);
    return KeyEventResult.handled;
  }

  // ───────── 화면 ─────────
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _paused || _showResult,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _pause(); // 게임 중 뒤로가기는 일시정지
    },
    child: Scaffold(
      body: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Expanded(child: _world()),
                ToolShelf(
                  engine: _g,
                  frame: _frame,
                  selected: _g.tool,
                  onSelect: _select,
                ),
              ],
            ),
            if (_paused) _overlay(_pauseMenu()),
            if (_showResult)
              _overlay(
                ResultCard(
                  engine: _g,
                  newRecord: _newRecord,
                  coins: _coins,
                  onShop: _openShop,
                  onHome: _home,
                  onRetry: _restart,
                  onNext: _stage + 1 < stages.length
                      ? () => _restart(_stage + 1)
                      : null,
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget _world() => LayoutBuilder(
    builder: (context, box) {
      final media = MediaQuery.of(context);
      if (_view?.size != box.biggest) {
        _view = Viewport(box.biggest, stages[_stage], media.padding.top);
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _onDown,
            onPointerMove: _onMove,
            onPointerHover: _onMove,
            onPointerUp: _onUp,
            onPointerCancel: _onUp,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _WorldPainter(
                  _g,
                  _renderer,
                  _view!,
                  min(2, media.devicePixelRatio),
                  _frame,
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.topCenter,
              child: _Hud(
                engine: _g,
                frame: _frame,
                muted: widget.assets.sound.muted,
                onMute: _toggleMute,
                onPause: _pause,
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _tip ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC141E1B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _tipText,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _overlay(Widget child) => ColoredBox(
    color: const Color(0x800C1815),
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: child,
        ),
      ),
    ),
  );

  Widget _pauseMenu() => Chalkboard(
    maxWidth: 320,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Text('쉬는 시간', textAlign: TextAlign.center, style: display(32)),
        BoardButton('계속하기', primary: true, onPressed: _resume),
        BoardButton('처음부터', onPressed: _restart),
        BoardButton('여기서 끝내기', onPressed: _finish),
        BoardButton('학교 고르기', onPressed: _home),
      ],
    ),
  );
}

class _WorldPainter extends CustomPainter {
  _WorldPainter(
    this.engine,
    this.renderer,
    this.view,
    this.dpr,
    Listenable frame,
  ) : super(repaint: frame);
  final Engine engine;
  final WorldRenderer renderer;
  final Viewport view;
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) =>
      renderer.paint(canvas, engine, view, dpr);

  @override
  bool shouldRepaint(_WorldPainter old) =>
      old.engine != engine || old.view != view || old.renderer != renderer;
}

class _Hud extends StatelessWidget {
  const _Hud({
    required this.engine,
    required this.frame,
    required this.muted,
    required this.onMute,
    required this.onPause,
  });
  final Engine engine;
  final Listenable frame;
  final bool muted;
  final VoidCallback onMute, onPause;

  static const _shadow = [
    Shadow(offset: Offset(0, 2), color: Color(0x73000000)),
  ];

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.sizeOf(context).width, small = screenW < 620;
    final buttons = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      spacing: small ? 4 : 8,
      children: [
        _iconButton(
          muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          muted ? '소리 켜기' : '소리 끄기',
          onMute,
        ),
        _iconButton(Icons.pause_rounded, '일시정지', onPause),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: ListenableBuilder(
        listenable: frame,
        child: buttons,
        builder: (context, buttons) {
          final g = engine, hurry = !g.free && g.time < 10;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: IgnorePointer(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(comma(g.score), small ? 24 : 34, Colors.white),
                      _line(
                        g.streak > 9
                            ? '${g.streak} 연쇄${g.multiplier > 1 ? ' ×${g.multiplier}' : ''}'
                            : ' ',
                        small ? 15 : 20,
                        Palette.yellow,
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(
                // 양옆에 버튼 두 개(100)가 들어갈 자리는 남긴다
                width: small ? min(140, screenW - 24 - 2 * 101) : 340,
                child: IgnorePointer(
                  child: Column(
                    children: [
                      _line(
                        g.free ? '자유' : '${max(0, g.time).ceil()}',
                        small ? 30 : 38,
                        hurry ? const Color(0xFFFF7A63) : Colors.white,
                      ),
                      const SizedBox(height: 4),
                      CustomPaint(
                        size: const Size(double.infinity, 13),
                        painter: _BarPainter(g.percent / 100),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '파괴율 ${g.percent}%',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          shadows: _shadow,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(child: buttons!),
            ],
          );
        },
      ),
    );
  }

  Widget _line(String s, double size, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(s, style: display(size, color).copyWith(shadows: _shadow)),
  );

  Widget _iconButton(IconData icon, String tip, VoidCallback onTap) =>
      IconButton(
        onPressed: onTap,
        tooltip: tip,
        icon: Icon(icon, color: Colors.white, size: 26),
        style: IconButton.styleFrom(
          backgroundColor: const Color(0x6B000000),
          minimumSize: const Size.square(44),
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
}

/// 파괴율 막대. 눈금은 미(60), 우(80), 수(95) 기준선.
class _BarPainter extends CustomPainter {
  _BarPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)),
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0x73000000),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width * value, size.height),
      Paint()..color = Palette.yellow,
    );
    for (final m in const [.6, .8, .95]) {
      canvas.drawRect(
        Rect.fromLTWH(size.width * m, 0, 2, size.height),
        Paint()..color = const Color(0xBFFFFFFF),
      );
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.value != value;
}
