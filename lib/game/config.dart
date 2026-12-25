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
    String? sign,
  }) : sign = sign ?? name;
  final String name, desc;
  final String sign; // 건물 간판에 쓰는 이름
  final double time; // 제한 시간(초)
  final double tough; // 내구도 배율
  final SkyTheme theme;
  final List<Block> blocks;
  final List<RoomDef> rooms;
  final Build build;
  final int bots; // 돌아다니는 수리 로봇 수
  final Boss? boss;

  int get left => blocks.first.x;
  int get right => blocks.map((b) => b.x + b.w).reduce((a, b) => a > b ? a : b);
  int get top => blocks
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
  ball('철거공', 0, 0, '좌우로 크게 흔들어서 휘두르세요', 0, 200),
  bomb('폭탄', 1.3, 88, '아래층에 붙이면 위층이 통째로 무너져요', 0, 200),
  chalk('분필탄', 4, 62, '누른 곳으로 분필 미사일 10발이 날아가요', 300, 200),
  laser('레이저', 7, 0, '누른 채로 그으면 건물이 잘려요', 1500, 400),
  paw('냥펀치', 6, 92, '하늘에서 거대한 고양이 발이 내려와요', 800, 300),
  tornado('회오리', 11, 40, '누른 곳에서 시작해 학교를 훑고 지나가요', 2200, 450),
  quake('지진', 13, 0, '아무 데나 누르면 1층부터 금이 가요', 3000, 500),
  meteor('운석', 15, 158, '하늘에서 떨어지는 큰 폭발. 떨어질 곳을 누르세요', 4500, 700),
  fist('로봇 주먹', 9, 80, '누른 곳까지 건물을 뚫고 날아가요', 2600, 450),
  dino('공룡', 17, 0, '누른 쪽에서 나타나 학교를 밟고 지나가요', 7500, 900),
  hole('블랙홀', 19, 105, '주변을 빨아들였다가 크게 터져요', 5500, 750);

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
({String grade, String note}) gradeFor(int pct) => switch (pct) {
  >= 95 => (grade: '수', note: '남은 게 없네요. 완벽합니다.'),
  >= 80 => (grade: '우', note: '거의 다 부쉈어요. 조금만 더!'),
  >= 60 => (grade: '미', note: '절반은 넘겼어요. 1층부터 노려보세요.'),
  >= 40 => (grade: '양', note: '아직 수업이 가능한 상태입니다.'),
  _ => (grade: '가', note: '학교가 너무 멀쩡해요.'),
};
