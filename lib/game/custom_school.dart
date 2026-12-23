import 'dart:math';

import 'config.dart';

/// 직접 만든 학교의 설계도. [toStage]로 게임에서 부술 수 있는 학교가 된다.
class CustomSchool {
  const CustomSchool({
    required this.id,
    this.name = '우리학교',
    this.leftFloors = 5,
    this.leftRooms = 2,
    this.centerFloors = 7,
    this.rightFloors = 5,
    this.rightRooms = 2,
    this.gym = false,
    this.wall = 0,
    this.center = 1,
    this.trim = 0,
    this.theme = SkyTheme.day,
    this.science = 1,
    this.staff = 1,
    this.build = Build.brick,
  });

  static const maxNameLength = 10, maxSaved = 6;
  static const maxWingFloors = 8, maxWingRooms = 4;
  static const minCenterFloors = 2, maxCenterFloors = 10;
  static const maxSpecialRooms = 3;

  static const walls = [
    0xFFF3C65F,
    0xFFF7EAD0,
    0xFF7CC3B4,
    0xFFC9694C,
    0xFFD9D3C4,
    0xFF8FA9BD,
    0xFFE9A6A1,
    0xFFA3C37A,
  ];
  static const trims = [
    0xFFE07A4A,
    0xFFF0E2C8,
    0xFF5F7F9C,
    0xFFA94C35,
    0xFF4F8069,
    0xFF6B5A8E,
  ];

  final int id;
  final String name;
  final int leftFloors, leftRooms; // 왼쪽 건물의 층수, 한 층의 교실 수(0이면 없음)
  final int centerFloors;
  final int rightFloors, rightRooms;
  final bool gym;
  final int wall, center, trim; // 색 번호
  final SkyTheme theme;
  final int science, staff; // 특별한 교실 수
  final Build build;

  CustomSchool copyWith({
    String? name,
    int? leftFloors,
    int? leftRooms,
    int? centerFloors,
    int? rightFloors,
    int? rightRooms,
    bool? gym,
    int? wall,
    int? center,
    int? trim,
    SkyTheme? theme,
    int? science,
    int? staff,
    Build? build,
  }) => CustomSchool(
    id: id,
    name: name ?? this.name,
    leftFloors: leftFloors ?? this.leftFloors,
    leftRooms: leftRooms ?? this.leftRooms,
    centerFloors: centerFloors ?? this.centerFloors,
    rightFloors: rightFloors ?? this.rightFloors,
    rightRooms: rightRooms ?? this.rightRooms,
    gym: gym ?? this.gym,
    wall: wall ?? this.wall,
    center: center ?? this.center,
    trim: trim ?? this.trim,
    theme: theme ?? this.theme,
    science: science ?? this.science,
    staff: staff ?? this.staff,
    build: build ?? this.build,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'left': [leftFloors, leftRooms],
    'center': centerFloors,
    'right': [rightFloors, rightRooms],
    'gym': gym,
    'colors': [wall, center, trim],
    'theme': theme.name,
    'build': build.name,
    'special': [science, staff],
  };

  /// 저장된 값이 이상해도 게임이 깨지지 않게 범위 안으로 맞춘다.
  factory CustomSchool.fromJson(Map<String, dynamic> j) {
    int at(String key, int i, int lo, int hi) =>
        ((j[key] as List)[i] as int).clamp(lo, hi);
    return CustomSchool(
      id: j['id'] as int,
      name: cleanName(j['name'] as String),
      leftFloors: at('left', 0, 1, maxWingFloors),
      leftRooms: at('left', 1, 0, maxWingRooms),
      centerFloors: (j['center'] as int).clamp(
        minCenterFloors,
        maxCenterFloors,
      ),
      rightFloors: at('right', 0, 1, maxWingFloors),
      rightRooms: at('right', 1, 0, maxWingRooms),
      gym: j['gym'] as bool,
      wall: at('colors', 0, 0, walls.length - 1),
      center: at('colors', 1, 0, walls.length - 1),
      trim: at('colors', 2, 0, trims.length - 1),
      theme: SkyTheme.values.asNameMap()[j['theme']] ?? SkyTheme.day,
      build: Build.values.asNameMap()[j['build']] ?? Build.brick,
      science: at('special', 0, 0, maxSpecialRooms),
      staff: at('special', 1, 0, maxSpecialRooms),
    );
  }

  static String cleanName(String s) {
    final t = String.fromCharCodes(
      s.replaceAll(RegExp(r'\s+'), ' ').trim().runes.take(maxNameLength),
    );
    return t.isEmpty ? '우리학교' : t;
  }

  Stage toStage() {
    const centerW = 13, gymW = 18, gymGap = 2;
    int wingW(int rooms) => rooms == 0 ? 0 : rooms * 8 + 1;
    final width =
        wingW(leftRooms) +
        centerW +
        wingW(rightRooms) +
        (gym ? gymGap + gymW : 0);
    var x = (cols - width) ~/ 2;
    final edge = trims[trim], blocks = <Block>[];
    void wing(int floors, int rooms) {
      if (rooms == 0) return;
      blocks.add(Block(x, wingW(rooms), floors, walls[wall], edge));
      x += wingW(rooms);
    }

    wing(leftFloors, leftRooms);
    blocks.add(
      Block(x, centerW, centerFloors, walls[center], edge, main: true),
    );
    x += centerW;
    wing(rightFloors, rightRooms);
    if (gym) {
      blocks.add(Block(x + gymGap, gymW, 3, 0xFF8FA9BD, edge, gym: true));
    }

    // 특별한 교실은 1층 현관과 체육관을 뺀 창문 자리에 흩어 놓는다
    final spots = [
      for (final (i, b) in blocks.indexed)
        if (!b.gym)
          for (var f = b.main ? 1 : 0; f < b.floors; f++)
            for (var k = 0; k < (b.w - 1) ~/ 8; k++) (i, f, k),
    ]..shuffle(Random(id));
    final rooms = [
      for (final (n, (b, f, k)) in spots.take(science + staff).indexed)
        RoomDef(b, f, k, n < science ? RoomKind.science : RoomKind.staff),
    ];

    // 기본 학교 세 곳의 크기와 난이도에 맞춘 직선
    final size = blocks.fold(0, (n, b) => n + b.w * (b.floors * floorH + 1));
    final time = (60 + (size - 1550) * .012).clamp(30, 90) / 5;
    return Stage(
      name: name,
      desc: '${build.label} ${blocks.map((b) => b.floors).reduce(max)}층',
      time: time.round() * 5.0,
      tough: (2.4 + (size - 1550) * .00064).clamp(1.6, 4) * build.tough,
      build: build,
      theme: theme,
      blocks: blocks,
      rooms: rooms,
    );
  }
}
