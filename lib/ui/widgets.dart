import 'package:flutter/material.dart';

import 'theme.dart';

/// 나무 테두리를 두른 칠판.
class Chalkboard extends StatelessWidget {
  const Chalkboard({super.key, required this.child, this.maxWidth = 820});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: maxWidth),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Palette.woodDark,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Container(
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        decoration: BoxDecoration(
          color: Palette.board,
          border: Border.all(color: Palette.wood, width: 11),
          borderRadius: BorderRadius.circular(8),
        ),
        child: child,
      ),
    ),
  );
}

class BoardButton extends StatelessWidget {
  const BoardButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.primary = false,
    this.color = Palette.chalk,
  });
  final String label;
  final VoidCallback onPressed;
  final bool primary;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(9),
    );
    final text = Theme.of(
      context,
    ).textTheme.labelLarge!.copyWith(fontSize: 16, fontWeight: FontWeight.w700);
    const size = Size(48, 48);
    final child = Text(label, textAlign: TextAlign.center);
    return primary
        ? FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: Palette.yellow,
              foregroundColor: Palette.ink,
              shape: shape,
              textStyle: text,
              minimumSize: size,
            ),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color, width: 2),
              shape: shape,
              textStyle: text,
              minimumSize: size,
            ),
            child: child,
          );
  }
}

/// 노란 동전과 개수.
class CoinLabel extends StatelessWidget {
  const CoinLabel(this.coins, {super.key, this.size = 20});
  final int coins;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '코인 $coins개',
    excludeSemantics: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Palette.yellow,
            border: Border.all(
              color: const Color(0xFFC98F1B),
              width: size * .13,
            ),
          ),
        ),
        SizedBox(width: size * .3),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(comma(coins), style: display(size, Palette.yellow)),
          ),
        ),
      ],
    ),
  );
}

/// 1234567 → 1,234,567
String comma(int n) => n.toString().replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+$)'),
  (m) => '${m[1]},',
);

/// 별 세 개 중 받은 만큼 노랗게.
class StarRow extends StatelessWidget {
  const StarRow(this.stars, {super.key, this.size = 20});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '별 $stars개',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++)
          Icon(
            Icons.star_rounded,
            size: size,
            color: i < stars
                ? const Color(0xFFF2B01E)
                : const Color(0xFF8A8F86).withValues(alpha: .45),
          ),
      ],
    ),
  );
}
