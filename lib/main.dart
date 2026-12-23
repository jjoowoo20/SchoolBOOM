import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'data/records.dart';
import 'game/config.dart';
import 'game/custom_school.dart';
import 'game/school_art.dart';
import 'game/sound.dart';
import 'ui/theme.dart';
import 'ui/title_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks([
      'Black Han Sans',
    ], 'Black Han Sans, SIL Open Font License 1.1');
  });
  runApp(const SchoolBoomApp());
}

/// 게임 전체에서 함께 쓰는 것들.
class GameAssets {
  GameAssets(this.thumbs, this.records, this.sound);
  final List<SchoolArt> thumbs; // 기본 학교들의 작은 그림
  final Map<int, SchoolArt> customThumbs = {}; // 직접 만든 학교 번호 → 작은 그림
  final Records records;
  final SoundBoard sound;

  static Future<GameAssets> load() async {
    // 간판 글씨가 그림에 구워지므로 글꼴을 잠깐 기다린다(오프라인이면 기본 글꼴)
    try {
      await GoogleFonts.pendingFonts([
        GoogleFonts.blackHanSans(),
      ]).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint('글꼴을 못 받아 기본 글꼴을 씁니다: $e');
    }
    final records = await Records.load();
    final thumbs = [for (final s in stages) await SchoolArt.thumbnail(s)];
    final sound = SoundBoard(muted: records.muted)..load(); // 소리는 기다리지 않는다
    final assets = GameAssets(thumbs, records, sound);
    for (final c in records.customs) {
      assets.customThumbs[c.id] = await SchoolArt.thumbnail(c.toStage());
    }
    return assets;
  }

  Future<void> saveCustom(CustomSchool c) async {
    final art = await SchoolArt.thumbnail(c.toStage());
    records.saveCustom(c);
    customThumbs.remove(c.id)?.dispose();
    customThumbs[c.id] = art;
  }

  void deleteCustom(int id) {
    records.deleteCustom(id);
    customThumbs.remove(id)?.dispose();
  }
}

class SchoolBoomApp extends StatefulWidget {
  const SchoolBoomApp({super.key});

  @override
  State<SchoolBoomApp> createState() => _SchoolBoomAppState();
}

class _SchoolBoomAppState extends State<SchoolBoomApp> {
  final _assets = GameAssets.load();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '학교 부수기',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    home: FutureBuilder(
      future: _assets,
      builder: (context, snap) => switch (snap) {
        AsyncSnapshot(:final data?) => TitleScreen(assets: data),
        AsyncSnapshot(hasError: true) => Scaffold(
          body: Center(
            child: Text(
              '게임을 불러오지 못했어요.\n${snap.error}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Palette.chalk),
            ),
          ),
        ),
        _ => Scaffold(
          body: Center(child: Text('등교하는 중...', style: display(26))),
        ),
      },
    ),
  );
}
