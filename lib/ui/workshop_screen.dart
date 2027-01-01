import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../game/config.dart';
import '../game/level.dart';
import '../game/school_art.dart';
import '../game/stock_pictures.dart';
import '../game/workshop.dart';
import '../main.dart';
import 'game_screen.dart';
import 'theme.dart';
import 'title_screen.dart' show SchoolPicture;
import 'widgets.dart';

Future<Uint8List?> _pickFromDevice() async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery);
  return file?.readAsBytes();
}

/// 내 그림을 골라서 부수는 화면.
class WorkshopScreen extends StatefulWidget {
  const WorkshopScreen({
    super.key,
    required this.assets,
    this.pick = _pickFromDevice,
  });
  final GameAssets assets;
  final Future<Uint8List?> Function() pick; // 테스트에서 바꿔 끼운다

  @override
  State<WorkshopScreen> createState() => _WorkshopScreenState();
}

class _WorkshopScreenState extends State<WorkshopScreen> {
  WorkshopPicture? _picture;
  SchoolArt? _preview;
  Build _build = Build.wood;
  SkyTheme _theme = SkyTheme.day;
  bool _busy = false;
  String _error = '';

  @override
  void dispose() {
    _picture?.dispose();
    _preview?.dispose();
    super.dispose();
  }

  Future<void> _choose() => _load(() async {
    final bytes = await widget.pick();
    return bytes == null ? null : Workshop.load(bytes);
  });

  Future<void> _chooseStock(StockPicture p) => _load(() async {
    final rec = ui.PictureRecorder();
    p.paint(Canvas(rec));
    final drawn = rec.endRecording(), size = StockPicture.size.round();
    final image = await drawn.toImage(size, size);
    drawn.dispose();
    return Workshop.fromImage(image, stock: true);
  });

  Future<void> _load(Future<WorkshopPicture?> Function() read) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    WorkshopPicture? picture;
    SchoolArt? preview;
    var error = '';
    try {
      picture = await read();
      if (picture != null) {
        preview = await SchoolArt.paint(
          Workshop.toStage(picture.mask, _build, _theme),
          scale: 1,
          picture: picture,
        );
      }
    } on WorkshopException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('그림을 고르지 못했어요: $e');
      error = '그림을 가져오지 못했어요. 다시 시도해주세요.';
    }
    if (!mounted) {
      picture?.dispose();
      preview?.dispose();
      return;
    }
    final oldPicture = _picture, oldPreview = _preview;
    setState(() {
      _busy = false;
      _error = error;
      if (preview != null) {
        _picture = picture;
        _preview = preview;
      }
    });
    if (preview == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldPicture?.dispose();
      oldPreview?.dispose();
    });
  }

  Future<void> _start() async {
    final picture = _picture;
    if (picture == null || _busy) return;
    _busy = true;
    final level = Level.workshop(
      Workshop.toStage(picture.mask, _build, _theme),
    );
    final art = await SchoolArt.paint(level.stage, picture: picture);
    _busy = false;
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
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.board,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
            children: [
              Row(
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
                      child: Text('워크샵', style: display(30)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _frame(),
              if (_picture case final p? when !p.sharp || p.faces > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    p.sharp
                        ? '얼굴처럼 보이는 곳은 블록으로 가렸어요.'
                        : '얼굴 찾기를 쓸 수 없어서 전체를 블록으로 바꿨어요.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Palette.yellow, fontSize: 14),
                  ),
                ),
              const SizedBox(height: 10),
              if (_error.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Palette.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              BoardButton(
                _busy
                    ? '불러오는 중...'
                    : (_picture == null ? '그림 고르기' : '다른 그림 고르기'),
                primary: _picture == null,
                onPressed: _choose,
              ),
              const SizedBox(height: 8),
              const Text(
                '그림은 이 기기 안에서만 쓰고 인터넷에 올리지 않아요.\n다른 사람 사진은 꼭 허락받고 쓰세요.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Palette.chalk, fontSize: 13),
              ),
              _title('기본 그림'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [for (final p in StockPicture.values) _stock(p)],
              ),
              if (_picture != null) ...[
                _title('소재'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in Build.values)
                      BoardButton(
                        b.label,
                        primary: _build == b,
                        onPressed: () => setState(() => _build = b),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  '뒤로 갈수록 단단하고, 잘 먹히는 도구도 달라져요.',
                  style: TextStyle(color: Palette.chalk, fontSize: 13),
                ),
                _title('시간대'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (t, label) in const [
                      (SkyTheme.day, '낮'),
                      (SkyTheme.dusk, '노을'),
                      (SkyTheme.night, '밤'),
                    ])
                      BoardButton(
                        label,
                        primary: _theme == t,
                        onPressed: () => setState(() => _theme = t),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                BoardButton('부수기 시작', primary: true, onPressed: _start),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _frame() {
    final preview = _preview;
    return Container(
      height: 280,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFBFE8EA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: preview != null
          ? SchoolPicture(preview)
          : const Center(
              child: Text(
                '내 그림을 고르거나\n아래 기본 그림을 눌러보세요.\n\n사진과 그림은 원래 모양 그대로,\n얼굴만 굵은 블록으로 가려져요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Palette.ink,
                  fontSize: 16,
                  height: 1.4,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    );
  }

  Widget _stock(StockPicture p) => Semantics(
    button: true,
    label: '${p.label} 고르기',
    excludeSemantics: true,
    child: Material(
      key: ValueKey('stock_${p.name}'),
      color: Palette.boardDark,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _chooseStock(p),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              CustomPaint(
                size: const Size.square(82),
                painter: _StockPainter(p),
              ),
              const SizedBox(height: 5),
              Text(
                p.label,
                style: const TextStyle(
                  color: Palette.chalk,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _title(String s) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(s, style: display(20, Palette.yellow)),
  );
}

class _StockPainter extends CustomPainter {
  const _StockPainter(this.picture);
  final StockPicture picture;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / StockPicture.size);
    picture.paint(canvas);
  }

  @override
  bool shouldRepaint(_StockPainter old) => old.picture != picture;
}
