import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract final class Palette {
  static const board = Color(0xFF23483D);
  static const boardDark = Color(0xFF193630);
  static const chalk = Color(0xFFF5F1E3);
  static const yellow = Color(0xFFFFD84D);
  static const red = Color(0xFFE0402B);
  static const wood = Color(0xFFB9793F);
  static const woodDark = Color(0xFF8A5427);
  static const ink = Color(0xFF2B2A28);
  static const paper = Color(0xFFFBF7EA);
}

/// 제목·점수·간판에 쓰는 굵은 글꼴. 못 받아오면 기본 글꼴의 굵은 글씨로 보인다.
TextStyle display(double size, [Color color = Palette.chalk]) =>
    _display.copyWith(fontSize: size, color: color);

final _display = GoogleFonts.blackHanSans(height: 1.1); // 매번 찾으면 느리다

ThemeData appTheme() => ThemeData(
  colorScheme: ColorScheme.fromSeed(
    seedColor: Palette.board,
    primary: Palette.board,
    secondary: Palette.yellow,
  ),
  scaffoldBackgroundColor: Palette.boardDark,
);
