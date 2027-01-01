/// 게임에서 자주 조절하는 값들. 화면(dart:ui)에 의존하지 않는다.
library;

const double cell = 12; // 한 칸의 크기(월드 px)
const int cols = 100, rows = 68;
const double worldW = cols * cell, ground = rows * cell;
const int floorH = 6; // 한 층 = 6칸
const int overhang = 9; // 받침 없이 옆으로 버틸 수 있는 칸 수
const double gravity = 1150;
const double crushSpeed = 200; // 이보다 느리게 떨어지면 부서지지 않고 얹힌다
const double freeCooldown = .12; // 자유 모드의 대기시간 배율
const double clearRatio = .985; // 이만큼 부수면 완전 철거

enum Mat {
  glass(1, 15),
  wall(3, 10),
  conc(5, 20),
  roof(3, 12);

  const Mat(this.hp, this.points);
  final double hp;
  final int points;
}

enum RoomKind {
  science('과학실'),
  staff('교무실');

  const RoomKind(this.label);
  final String label;
}

enum SkyTheme { day, dusk, night }

/// 건물 소재. 뒤로 갈수록 단단하다.
enum Build {
  wood('나무', 1.2),
  brick('벽돌', 1.9),
  stone('돌', 2.4),
  concrete('콘크리트', 2.9),
  rebar('철근 콘크리트', 3.5),
  steel('철골', 4.2),
  titanium('티타늄', 4.7),
  alloy('특수 합금', 5.2),
  diamond('다이아몬드', 6),
  dark('암흑물질', 7);

  const Build(this.label, this.tough);
  final String label;
  final double tough;
}

/// 학교를 이루는 건물 한 동. x, w는 칸 단위.
class Block {
  const Block(
    this.x,
    this.w,
    this.floors,
    this.wall,
    this.trim, {
    this.main = false,
    this.gym = false,
  });
  final int x, w, floors, wall, trim;
  final bool main, gym;
}

class RoomDef {
  const RoomDef(this.block, this.floor, this.bay, this.kind);
  final int block, floor, bay;
  final RoomKind kind;
}

/// 보스 학교가 쓰는 능력.
class Boss {
  const Boss({this.shield = false, this.seize = false});
  final bool shield; // 부술 때까지 피해를 막는 방어막
  final bool seize; // 쓰던 도구를 잠깐 압수
}

/// 학교 대신 부술 그림. 칸마다 색이 있고, 0이면 빈칸이다.
class PictureMask {
  const PictureMask(
    this.w,
    this.h,
    this.dot,
    this.colors, [
    this.planks = const {},
  ]);
  final int w, h, dot; // dot: 점 하나가 차지하는 칸 수
  final List<int> colors;
  final Set<int> planks; // 선명한 그림에서 아래를 받치는 나무판 칸
  int get count => colors.where((c) => c != 0).length;

  static const int maxW = 90, maxH = 56; // 칸 수
  static const int plankColor = 0xFFB98A55;

  /// 도트 그림에 쓰는 색. 가장 가까운 색으로 바꾼다.
  static const palette = [
    0xFF1B1420, 0xFF4A4A55, 0xFF8A8F98, 0xFFC9CED4, 0xFFFFFFFF, //
    0xFFB3261A, 0xFFE0402B, 0xFFFF8FA3, 0xFFFF9D2E, 0xFFFFD84D,
    0xFF2F7D3B, 0xFF6DB85F, 0xFFB5E08A, 0xFF1F4FA3, 0xFF4DA3E0,
    0xFF9BE9FF, 0xFF5B2F8A, 0xFFB86BFF, 0xFF6B4226, 0xFFE8B98A,
  ];

  /// 점 dw x dh개의 RGBA로 만든다. 투명한 점은 비우되, 공중에 뜨는 곳이 없도록
  /// 그림 아래의 빈 점은 나무판으로 받친다.
  factory PictureMask.fromDots(int dw, int dh, List<int> px) {
    final a = maxW ~/ dw, b = maxH ~/ dh, dot = a < b ? a : b;
    final w = dw * dot, h = dh * dot, colors = List.filled(w * h, 0);
    for (var x = 0; x < dw; x++) {
      var started = false;
      for (var y = 0; y < dh; y++) {
        final p = (y * dw + x) * 4, solid = px[p + 3] >= 110;
        started |= solid;
        if (!started) continue;
        final color = solid
            ? _nearest(px[p], px[p + 1], px[p + 2])
            : plankColor;
        for (var i = 0; i < dot * dot; i++) {
          colors[(y * dot + i ~/ dot) * w + x * dot + i % dot] = color;
        }
      }
    }
    return PictureMask(w, h, dot, colors);
  }

  /// 선명한 그림용: 칸마다 원래 색을 그대로 쓴다.
  factory PictureMask.sharp(int w, int h, List<int> px) {
    final colors = List.filled(w * h, 0), planks = <int>{};
    for (var x = 0; x < w; x++) {
      var started = false;
      for (var y = 0; y < h; y++) {
        final i = y * w + x, p = i * 4;
        if (px[p + 3] >= 110) {
          started = true;
          colors[i] = 0xFF000000 | px[p] << 16 | px[p + 1] << 8 | px[p + 2];
        } else if (started) {
          colors[i] = plankColor;
          planks.add(i);
        }
      }
    }
    return PictureMask(w, h, 1, colors, planks);
  }

  static int _nearest(int r, int g, int b) {
    var best = palette.first, near = 1 << 30;
    for (final c in palette) {
      final dr = (c >> 16 & 255) - r, dg = (c >> 8 & 255) - g;
      final db = (c & 255) - b;
      final d = dr * dr * 3 + dg * dg * 6 + db * db;
      if (d < near) {
        near = d;
        best = c;
      }
    }
    return best;
  }
}

/// 챌린지에서 부수면 안 되는 건물.
enum Guard {
  gym('체육관'),
  tower('시계탑');

  const Guard(this.label);
  final String label;
}

/// 챌린지의 조건. 없는 조건은 null.
class Trial {
  const Trial({
    required this.tools,
    this.uses,
    this.guard,
    this.streak,
    this.kills,
  });
  static const int guardLimit = 15; // 지킬 건물이 이만큼(%) 부서지면 실패
  final Set<Tool> tools; // 쓸 수 있는 도구
  final int? uses; // 도구를 쓸 수 있는 횟수
  final Guard? guard; // 지켜야 하는 건물
  final int? streak; // 만들어야 하는 연쇄
  final int? kills; // 떨어뜨려야 하는 수리 로봇
}

class Stage {
  const Stage({
    required this.name,
    required this.desc,
    required this.time,
    required this.tough,
    required this.theme,
    required this.blocks,
    required this.rooms,
    this.build = Build.brick,
    this.bots = 0,
    this.boss,
    this.picture,
    String? sign,
  }) : sign = sign ?? name;
  final String name, desc;
  final String sign; // 건물 간판에 쓰는 이름
  final double time; // 제한 시간(초). 0이면 제한이 없다
  final double tough; // 내구도 배율
  final SkyTheme theme;
  final List<Block> blocks;
  final List<RoomDef> rooms;
  final Build build;
  final int bots; // 돌아다니는 수리 로봇 수
  final Boss? boss;
  final PictureMask? picture; // 있으면 학교 대신 이 그림을 부순다

  int get left => picture != null ? (cols - picture!.w) ~/ 2 : blocks.first.x;
  int get right => picture != null
      ? left + picture!.w
      : blocks.map((b) => b.x + b.w).reduce((a, b) => a > b ? a : b);
  int get top => picture != null
      ? rows - picture!.h - 3
      : blocks
            .map((b) => rows - b.floors * floorH - 6)
            .reduce((a, b) => a < b ? a : b);
}

const stages = [
  Stage(
    name: '쉬움',
    sign: '쉬운학교',
    desc: '알록달록 5층',
    time: 50,
    tough: 4.4,
    theme: SkyTheme.day,
    blocks: [
      Block(27, 17, 5, 0xFFF3C65F, 0xFFE07A4A),
      Block(44, 13, 6, 0xFFF7EAD0, 0xFFE07A4A, main: true),
      Block(57, 17, 5, 0xFF7CC3B4, 0xFFE07A4A),
    ],
    rooms: [
      RoomDef(0, 1, 0, RoomKind.science),
      RoomDef(2, 3, 1, RoomKind.staff),
      RoomDef(2, 0, 0, RoomKind.science),
    ],
  ),
  Stage(
    name: '보통',
    sign: '보통학교',
    desc: '6층에 체육관까지',
    time: 65,
    tough: 8.5,
    theme: SkyTheme.dusk,
    blocks: [
      Block(14, 25, 6, 0xFFC9694C, 0xFFF0E2C8),
      Block(39, 13, 8, 0xFFF0E2C8, 0xFFA94C35, main: true),
      Block(52, 17, 6, 0xFFC9694C, 0xFFF0E2C8),
      Block(71, 18, 3, 0xFF8FA9BD, 0xFF3F6F91, gym: true),
    ],
    rooms: [
      RoomDef(0, 0, 1, RoomKind.science),
      RoomDef(0, 4, 0, RoomKind.staff),
      RoomDef(2, 2, 1, RoomKind.science),
      RoomDef(2, 5, 0, RoomKind.staff),
    ],
  ),
  Stage(
    name: '어려움',
    sign: '어려운학교',
    desc: '8층짜리 대형 학교',
    time: 80,
    tough: 15,
    theme: SkyTheme.night,
    blocks: [
      Block(8, 33, 8, 0xFFD9D3C4, 0xFF5F7F9C),
      Block(41, 15, 10, 0xFFA4553F, 0xFFE8DFCD, main: true),
      Block(56, 25, 8, 0xFFD9D3C4, 0xFF5F7F9C),
      Block(81, 9, 5, 0xFFA4553F, 0xFFE8DFCD),
    ],
    rooms: [
      RoomDef(0, 0, 2, RoomKind.science),
      RoomDef(0, 3, 1, RoomKind.staff),
      RoomDef(2, 1, 1, RoomKind.science),
      RoomDef(2, 4, 0, RoomKind.staff),
      RoomDef(0, 6, 3, RoomKind.science),
      RoomDef(2, 6, 2, RoomKind.science),
    ],
  ),
];

const int maxToolLevel = 5;

/// 레벨에 따른 세기, 범위, 대기시간 배율. 1레벨이 기준(1.0)이다.
double powerAt(int level) => 1 + .25 * (level - 1);
double reachAt(int level) => 1 + .06 * (level - 1);
double cooldownAt(int level) => 1 - .08 * (level - 1);

/// 한 판이 끝나고 받는 코인.
/// 도구를 천천히 모으도록 짜게 준다. 직접 만든 학교는 쉽게도 만들 수 있어서 절반이다.
int coinsFor(int score, {bool reduced = false}) =>
    score ~/ (reduced ? 800 : 400);

enum Tool {
  hammer('망치', 0, 28, '누르고 있으면 계속 내려쳐요', 0, 150),
  ball('철거공', 1, 62, '누른 곳을 크레인 공이 쿵! 하고 쳐요', 0, 200),
  bomb('폭탄', 1.3, 88, '아래층에 붙이면 위층이 통째로 무너져요', 0, 200),
  chalk('분필탄', 4, 62, '누른 곳으로 분필 미사일 10발이 날아가요', 300, 200),
  laser('레이저', 7, 0, '누른 채로 그으면 건물이 잘려요', 1500, 400),
  paw('냥펀치', 6, 92, '하늘에서 거대한 고양이 발이 내려와요', 800, 300),
  tornado('회오리', 11, 40, '누른 곳에서 시작해 학교를 훑고 지나가요', 2200, 450),
  quake('지진', 13, 0, '아무 데나 누르면 1층부터 금이 가요', 3000, 500),
  meteor('운석', 15, 158, '하늘에서 떨어지는 큰 폭발. 떨어질 곳을 누르세요', 4500, 700),
  fist('로봇 주먹', 9, 80, '누른 곳까지 건물을 뚫고 날아가요', 2600, 450),
  dino('공룡', 17, 0, '누른 쪽에서 나타나 학교를 밟고 지나가요', 7500, 900),
  hole('블랙홀', 19, 105, '주변을 빨아들였다가 크게 터져요', 5500, 750),
  bowling('볼링공', 8, 0, '누른 쪽에서 굴러와 1층을 쓸어버려요', 1800, 350),
  acid('산성비', 14, 0, '구름을 띄워 지붕부터 녹여요', 3600, 500),
  lunch('급식 폭탄', 5, 75, '오늘의 급식이 날아가 여기저기 터져요', 1200, 300);

  const Tool(
    this.label,
    this.cooldown,
    this.aimRadius,
    this.tip,
    this.unlockCost,
    this.upgradeCost,
  );
  final String label, tip;
  final double cooldown, aimRadius;
  final int unlockCost; // 0이면 처음부터 가지고 있다
  final int upgradeCost; // 레벨이 오를 때마다 이 값의 배수로 비싸진다

  /// [level]에서 다음 단계로 가는 값. 0은 잠긴 상태, 최고 레벨이면 null.
  int? costFrom(int level) => switch (level) {
    0 => unlockCost,
    >= maxToolLevel => null,
    _ => upgradeCost * level,
  };
}

/// 소재마다 잘 먹히는 도구와 안 먹히는 도구.
const Map<Build, ({Set<Tool> weak, Set<Tool> strong})> affinities = {
  Build.wood: (
    weak: {Tool.bomb, Tool.laser, Tool.meteor},
    strong: {Tool.chalk, Tool.paw},
  ),
  Build.brick: (
    weak: {Tool.ball, Tool.hammer, Tool.bowling},
    strong: {Tool.laser, Tool.acid},
  ),
  Build.stone: (
    weak: {Tool.hammer, Tool.lunch, Tool.quake},
    strong: {Tool.chalk, Tool.tornado},
  ),
  Build.concrete: (
    weak: {Tool.quake, Tool.paw, Tool.bowling},
    strong: {Tool.hammer, Tool.tornado},
  ),
  Build.rebar: (
    weak: {Tool.acid, Tool.laser, Tool.fist},
    strong: {Tool.ball, Tool.bomb},
  ),
  Build.steel: (
    weak: {Tool.laser, Tool.acid, Tool.meteor},
    strong: {Tool.paw, Tool.bowling},
  ),
  Build.titanium: (
    weak: {Tool.fist, Tool.hole, Tool.lunch},
    strong: {Tool.laser, Tool.acid},
  ),
  Build.alloy: (
    weak: {Tool.acid, Tool.quake, Tool.dino},
    strong: {Tool.bomb, Tool.meteor},
  ),
  Build.diamond: (
    weak: {Tool.hammer, Tool.chalk, Tool.fist},
    strong: {Tool.laser, Tool.acid},
  ),
  Build.dark: (
    weak: {Tool.hole, Tool.tornado, Tool.lunch},
    strong: {Tool.quake, Tool.dino},
  ),
};

const double weakPower = 1.6, strongPower = .6;

/// 약점이면 1, 잘 안 먹히면 -1, 보통이면 0.
int affinity(Build b, Tool t) {
  final a = affinities[b]!;
  return a.weak.contains(t) ? 1 : (a.strong.contains(t) ? -1 : 0);
}

enum Sfx {
  crack,
  glass,
  boom,
  bigBoom,
  rumble,
  laser,
  whoosh,
  meow,
  roar,
  bell,
  click,
}

/// 파괴율에 따른 성적.
({String grade, String note}) gradeFor(int pct, {bool picture = false}) {
  final grade = _schoolGrade(pct);
  if (!picture) return grade;
  return (
    grade: grade.grade,
    note: switch (pct) {
      >= 95 => '흔적도 없이 사라졌어요!',
      >= 80 => '거의 알아볼 수 없어요.',
      >= 60 => '절반은 넘게 부쉈어요.',
      >= 40 => '아직 뭔지 알아보겠어요.',
      _ => '그림이 너무 멀쩡해요.',
    },
  );
}

({String grade, String note}) _schoolGrade(int pct) => switch (pct) {
  >= 95 => (grade: '수', note: '남은 게 없네요. 완벽합니다.'),
  >= 80 => (grade: '우', note: '거의 다 부쉈어요. 조금만 더!'),
  >= 60 => (grade: '미', note: '절반은 넘겼어요. 1층부터 노려보세요.'),
  >= 40 => (grade: '양', note: '아직 수업이 가능한 상태입니다.'),
  _ => (grade: '가', note: '학교가 너무 멀쩡해요.'),
};
