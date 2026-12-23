import 'package:flutter/material.dart';

import '../game/config.dart';
import '../main.dart';
import 'theme.dart';
import 'tool_bar.dart' show ToolIcon;
import 'widgets.dart';

/// 코인으로 도구를 해금하고 강화하는 곳.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.assets});
  final GameAssets assets;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  void _buy(Tool t) {
    final unlocking = widget.assets.records.level(t) == 0;
    if (!widget.assets.records.buy(t)) return;
    widget.assets.sound.play(unlocking ? Sfx.bell : Sfx.whoosh);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.board,
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 10, 18, 6),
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
                    const SizedBox(width: 4),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text('도구 창고', style: display(30)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: CoinLabel(widget.assets.records.coins, size: 24),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final perRow = box.maxWidth > 640 ? 2 : 1;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(12, 6, 12, 16),
                      children: [
                        for (var i = 0; i < Tool.values.length; i += perRow)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              spacing: 10,
                              children: [
                                for (var k = i; k < i + perRow; k++)
                                  Expanded(
                                    child: k < Tool.values.length
                                        ? _card(Tool.values[k])
                                        : const SizedBox(),
                                  ),
                              ],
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

  Widget _card(Tool t) {
    final records = widget.assets.records;
    final level = records.level(t), cost = t.costFrom(level);
    final locked = level == 0;
    const small = TextStyle(color: Palette.chalk, fontSize: 13, height: 1.35);
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Palette.boardDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Opacity(opacity: locked ? .4 : 1, child: ToolIcon(t, size: 46)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t.label, style: display(20)),
                const SizedBox(height: 4),
                if (locked)
                  Text(t.tip, style: small)
                else ...[
                  _LevelMarks(level),
                  const SizedBox(height: 4),
                  Text(_effect(t, level), style: small),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (cost == null)
            Text('최고 레벨', style: display(16, Palette.yellow))
          else
            _BuyButton(
              label: locked ? '해금' : '강화',
              tool: t,
              cost: cost,
              onPressed: records.canBuy(t) ? () => _buy(t) : null,
            ),
        ],
      ),
    );
  }

  /// 지금 효과와 다음 레벨 효과.
  static String _effect(Tool t, int level) {
    String pct(double v) => '${(v * 100).round()}%';
    final last = level >= maxToolLevel;
    String change(double Function(int) f) =>
        last ? pct(f(level)) : '${pct(f(level))} → ${pct(f(level + 1))}';
    return [
      '위력 ${change(powerAt)}',
      if (t.cooldown > 0) '대기시간 ${change(cooldownAt)}',
    ].join('\n');
  }
}

class _LevelMarks extends StatelessWidget {
  const _LevelMarks(this.level);
  final int level;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$level레벨',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (var i = 0; i < maxToolLevel; i++)
          Flexible(
            child: Container(
              width: 16,
              height: 7,
              decoration: BoxDecoration(
                color: i < level
                    ? Palette.yellow
                    : Palette.chalk.withValues(alpha: .22),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
      ],
    ),
  );
}

class _BuyButton extends StatelessWidget {
  const _BuyButton({
    required this.label,
    required this.tool,
    required this.cost,
    required this.onPressed,
  });
  final String label;
  final Tool tool;
  final int cost;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    key: ValueKey('buy_${tool.name}'),
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: Palette.yellow,
      foregroundColor: Palette.ink,
      disabledBackgroundColor: Palette.chalk.withValues(alpha: .14),
      disabledForegroundColor: Palette.chalk.withValues(alpha: .75),
      minimumSize: const Size(82, 54),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
        Text('${comma(cost)}코인', style: const TextStyle(fontSize: 13)),
      ],
    ),
  );
}
