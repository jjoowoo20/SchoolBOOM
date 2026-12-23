import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/config.dart';
import '../game/custom_school.dart';
import '../game/school_art.dart';
import '../main.dart';
import 'theme.dart';
import 'title_screen.dart' show SchoolPicture;
import 'widgets.dart';

/// 층수, 교실 수, 색을 골라 나만의 학교를 만드는 화면.
class BuilderScreen extends StatefulWidget {
  const BuilderScreen({super.key, required this.assets, this.school});
  final GameAssets assets;
  final CustomSchool? school; // null이면 새로 만든다

  @override
  State<BuilderScreen> createState() => _BuilderScreenState();
}

class _BuilderScreenState extends State<BuilderScreen> {
  late CustomSchool _school =
      widget.school ?? CustomSchool(id: widget.assets.records.nextCustomId);
  late final _name = TextEditingController(text: widget.school?.name ?? '');
  SchoolArt? _preview;
  bool _painting = false, _stale = false, _saving = false;

  @override
  void initState() {
    super.initState();
    _repaint();
  }

  @override
  void dispose() {
    _name.dispose();
    _preview?.dispose();
    super.dispose();
  }

  void _change(CustomSchool next) {
    setState(() => _school = next);
    _repaint();
  }

  /// 빠르게 바꿔도 한 번에 하나씩만 그리고, 마지막 모습을 꼭 보여준다.
  Future<void> _repaint() async {
    if (_painting) {
      _stale = true;
      return;
    }
    _painting = true;
    do {
      _stale = false;
      final art = await SchoolArt.thumbnail(_school.toStage());
      if (!mounted) return art.dispose();
      final old = _preview;
      setState(() => _preview = art);
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
    } while (_stale);
    _painting = false;
  }

  Future<void> _save() async {
    if (_saving) return;
    _saving = true;
    await widget.assets.saveCustom(_school);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${_school.name}을(를) 지울까요?'),
        content: const Text('지운 학교는 되돌릴 수 없어요.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('그만두기'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('지우기', style: TextStyle(color: Palette.red)),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    Navigator.of(context).pop();
    widget.assets.deleteCustom(_school.id);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.board,
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > 720;
          final picture = _picture();
          return Column(
            children: [
              _header(),
              Expanded(
                child: wide
                    ? Row(
                        children: [
                          Expanded(flex: 5, child: picture),
                          Expanded(flex: 4, child: _controls()),
                        ],
                      )
                    : Column(
                        children: [
                          SizedBox(
                            height: (box.maxHeight * .3).clamp(110, 260),
                            child: picture,
                          ),
                          Expanded(child: _controls()),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(6, 8, 12, 6),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).pop(),
          tooltip: '뒤로',
          icon: const Icon(Icons.arrow_back_rounded, color: Palette.chalk),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              widget.school == null ? '나만의 학교 만들기' : '학교 고치기',
              style: display(26),
            ),
          ),
        ),
        const SizedBox(width: 8),
        BoardButton('저장', primary: true, onPressed: _save),
      ],
    ),
  );

  Widget _picture() {
    final stage = _school.toStage(), art = _preview;
    final sky = switch (_school.theme) {
      SkyTheme.day => const [Color(0xFF4DB4DC), Color(0xFFBFE8EA)],
      SkyTheme.dusk => const [Color(0xFF5A4A86), Color(0xFFFF9E6B)],
      SkyTheme.night => const [Color(0xFF101B3C), Color(0xFF3D5785)],
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky,
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: art == null ? null : SchoolPicture(art),
            ),
          ),
          Container(
            width: double.infinity,
            color: const Color(0xFFBD9558),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              '제한 시간 ${stage.time.round()}초',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Palette.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls() {
    final s = _school;
    const rooms = CustomSchool.maxSpecialRooms;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
      children: [
        TextField(
          controller: _name,
          inputFormatters: [
            LengthLimitingTextInputFormatter(CustomSchool.maxNameLength),
          ],
          style: const TextStyle(color: Palette.chalk, fontSize: 18),
          cursorColor: Palette.yellow,
          decoration: const InputDecoration(
            labelText: '학교 이름',
            hintText: '우리학교',
            helperText: '실제 학교 이름 대신 재미있는 이름을 지어보세요',
            helperMaxLines: 2,
            labelStyle: TextStyle(color: Palette.chalk),
            helperStyle: TextStyle(color: Palette.chalk),
            hintStyle: TextStyle(color: Color(0x99F5F1E3)),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Palette.chalk),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Palette.yellow, width: 2),
            ),
          ),
          onChanged: (v) =>
              _change(_school.copyWith(name: CustomSchool.cleanName(v))),
        ),
        _title('건물'),
        _Stepper(
          '가운데 층수',
          s.centerFloors,
          CustomSchool.minCenterFloors,
          CustomSchool.maxCenterFloors,
          (v) => _change(_school.copyWith(centerFloors: v)),
        ),
        _Stepper(
          '왼쪽 교실 수',
          s.leftRooms,
          0,
          CustomSchool.maxWingRooms,
          (v) => _change(_school.copyWith(leftRooms: v)),
        ),
        if (s.leftRooms > 0)
          _Stepper(
            '왼쪽 층수',
            s.leftFloors,
            1,
            CustomSchool.maxWingFloors,
            (v) => _change(_school.copyWith(leftFloors: v)),
          ),
        _Stepper(
          '오른쪽 교실 수',
          s.rightRooms,
          0,
          CustomSchool.maxWingRooms,
          (v) => _change(_school.copyWith(rightRooms: v)),
        ),
        if (s.rightRooms > 0)
          _Stepper(
            '오른쪽 층수',
            s.rightFloors,
            1,
            CustomSchool.maxWingFloors,
            (v) => _change(_school.copyWith(rightFloors: v)),
          ),
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile(
            value: s.gym,
            onChanged: (v) => _change(_school.copyWith(gym: v)),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: Palette.yellow,
            title: const Text('체육관', style: _labelStyle),
          ),
        ),
        _title('소재'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in Build.values)
              BoardButton(
                b.label,
                primary: s.build == b,
                onPressed: () => _change(_school.copyWith(build: b)),
              ),
          ],
        ),
        _title('특별한 교실'),
        _Stepper(
          '과학실 (연쇄 폭발)',
          s.science,
          0,
          rooms,
          (v) => _change(_school.copyWith(science: v)),
        ),
        _Stepper(
          '교무실 (시험지 방출)',
          s.staff,
          0,
          rooms,
          (v) => _change(_school.copyWith(staff: v)),
        ),
        _title('색'),
        _Swatches(
          '양옆 벽',
          CustomSchool.walls,
          s.wall,
          (v) => _change(_school.copyWith(wall: v)),
        ),
        _Swatches(
          '가운데 벽',
          CustomSchool.walls,
          s.center,
          (v) => _change(_school.copyWith(center: v)),
        ),
        _Swatches(
          '지붕과 기둥',
          CustomSchool.trims,
          s.trim,
          (v) => _change(_school.copyWith(trim: v)),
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
                primary: s.theme == t,
                onPressed: () => _change(_school.copyWith(theme: t)),
              ),
          ],
        ),
        if (widget.school != null) ...[
          const SizedBox(height: 28),
          BoardButton(
            '이 학교 지우기',
            color: const Color(0xFFFF9C8A),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }

  Widget _title(String s) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 4),
    child: Text(s, style: display(20, Palette.yellow)),
  );
}

const _labelStyle = TextStyle(color: Palette.chalk, fontSize: 16);

class _Stepper extends StatelessWidget {
  const _Stepper(this.label, this.value, this.min, this.max, this.onChanged);
  final String label;
  final int value, min, max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: _labelStyle)),
      _button(Icons.remove_rounded, '$label 줄이기', value > min, -1),
      SizedBox(
        width: 30,
        child: Text('$value', textAlign: TextAlign.center, style: display(20)),
      ),
      _button(Icons.add_rounded, '$label 늘리기', value < max, 1),
    ],
  );

  Widget _button(IconData icon, String tip, bool on, int step) => IconButton(
    onPressed: on ? () => onChanged(value + step) : null,
    tooltip: tip,
    icon: Icon(icon),
    color: Palette.yellow,
    disabledColor: Palette.chalk.withValues(alpha: .3),
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches(this.label, this.colors, this.selected, this.onChanged);
  final String label;
  final List<int> colors;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _labelStyle),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (i, c) in colors.indexed)
              Semantics(
                button: true,
                selected: i == selected,
                label: '$label 색 ${i + 1}',
                child: GestureDetector(
                  onTap: () => onChanged(i),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Color(c),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: i == selected
                            ? Palette.yellow
                            : const Color(0x40000000),
                        width: i == selected ? 4 : 1,
                      ),
                    ),
                    child: i == selected
                        ? const Icon(Icons.check_rounded, color: Palette.ink)
                        : null,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
