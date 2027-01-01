import 'config.dart';
import 'custom_school.dart';

/// 정해진 도구로 조건을 지키며 깨는 스테이지.
class Challenge {
  Challenge._(
    this.number,
    this.title,
    this.story,
    this.ending,
    this.goal,
    this.trial,
    this.toolLevel,
    this.stage,
  );
  final int number, goal, toolLevel;
  final String title, story, ending;
  final Trial trial;
  final Stage stage;

  /// 빌려주는 도구의 레벨. 나머지 도구는 0(못 씀).
  Map<Tool, int> get levels => {
    for (final t in Tool.values) t: trial.tools.contains(t) ? toolLevel : 0,
  };
}

/// 처음 통과할 때 받는 코인.
int challengeBonus(int number) => 150 + number * 50;

final List<Challenge> challenges = [
  for (final (i, r) in _rows.indexed) _build(i + 1, r),
];

class _Row {
  const _Row(
    this.title,
    this.story,
    this.ending,
    this.trial, {
    required this.goal,
    required this.time,
    required this.tough,
    required this.school,
    this.build = Build.brick,
    this.level = 2,
    this.bots = 0,
    this.boss,
  });
  final String title, story, ending;
  final Trial trial;
  final int goal, level, bots;
  final double time, tough;
  final CustomSchool school;
  final Build build;
  final Boss? boss;
}

const _dusk = SkyTheme.dusk, _night = SkyTheme.night;

const _rows = [
  _Row(
    '폭탄 전문가',
    '도구 상자를 두고 왔어요. 남은 건 폭탄뿐!',
    '폭탄 하나면 충분했네요.',
    Trial(tools: {Tool.bomb}),
    goal: 70,
    time: 32,
    tough: 5,
    school: CustomSchool(id: 2001, science: 2),
  ),
  _Row(
    '딱 다섯 번',
    '도구를 다섯 번만 쓸 수 있어요. 한 번 한 번 신중하게!',
    '낭비가 하나도 없었어요.',
    Trial(tools: {Tool.bomb, Tool.paw, Tool.meteor}, uses: 5),
    goal: 60,
    time: 45,
    tough: 4.6,
    school: CustomSchool(id: 2002, leftFloors: 6, rightFloors: 4, theme: _dusk),
    build: Build.wood,
    level: 3,
  ),
  _Row(
    '체육관은 내 친구',
    '내일 체육관에서 배드민턴 대회가 있대요. 체육관은 지켜주세요!',
    '배드민턴 대회는 무사히 열립니다.',
    Trial(
      tools: {Tool.hammer, Tool.bomb, Tool.paw, Tool.lunch},
      guard: Guard.gym,
    ),
    goal: 75,
    time: 36,
    tough: 13,
    school: CustomSchool(id: 2003, gym: true, wall: 2, trim: 4),
  ),
  _Row(
    '번개 철거',
    '15초 안에 끝내야 해요. 고민할 시간이 없어요!',
    '눈 깜짝할 사이였어요.',
    Trial(tools: {Tool.paw, Tool.meteor, Tool.fist, Tool.lunch, Tool.bomb}),
    goal: 50,
    time: 15,
    tough: 12,
    school: CustomSchool(id: 2004, wall: 3, trim: 3),
    level: 3,
  ),
  _Row(
    '볼링 대회',
    '볼링공 여섯 개로 스트라이크를 노려보세요.',
    '터키! 아니, 완전 철거!',
    Trial(tools: {Tool.bowling}, uses: 6),
    goal: 65,
    time: 45,
    tough: 16,
    school: CustomSchool(id: 2005, leftRooms: 1, rightRooms: 1, wall: 6),
    build: Build.concrete,
    level: 3,
  ),
  _Row(
    '연쇄왕',
    '끊기지 않게 계속 부숴서 1,000연쇄를 만드세요.',
    '손이 안 보였어요!',
    Trial(tools: {Tool.ball, Tool.laser, Tool.bomb}, streak: 1000),
    goal: 60,
    time: 38,
    tough: 6,
    school: CustomSchool(id: 2006, leftRooms: 3, rightRooms: 3),
    level: 3,
  ),
  _Row(
    '맨손의 장인',
    '망치 하나로 끝까지. 장인은 도구를 탓하지 않아요.',
    '진정한 장인이에요.',
    Trial(tools: {Tool.hammer}),
    goal: 70,
    time: 40,
    tough: 10,
    school: CustomSchool(id: 2007, wall: 0, trim: 5, theme: _dusk),
    build: Build.stone,
    level: 5,
  ),
  _Row(
    '로봇 사냥꾼',
    '수리 로봇이 너무 많아졌어요. 다섯 대를 떨어뜨리세요.',
    '하늘이 조용해졌어요.',
    Trial(tools: {Tool.hammer, Tool.chalk, Tool.lunch}, kills: 5),
    goal: 60,
    time: 45,
    tough: 12,
    school: CustomSchool(id: 2008, wall: 5),
    build: Build.titanium,
    level: 3,
    bots: 3,
  ),
  _Row(
    '산성비 주의보',
    '오늘은 하루 종일 비가 와요. 산성비로만 녹이세요.',
    '우산은 챙기셨죠?',
    Trial(tools: {Tool.acid}),
    goal: 65,
    time: 50,
    tough: 18,
    school: CustomSchool(id: 2009, centerFloors: 6, theme: _night),
    build: Build.rebar,
    level: 4,
  ),
  _Row(
    '시계탑 지킴이',
    '마을 사람들이 시계탑만은 남겨달래요. 양쪽 건물만 부수세요.',
    '시계는 오늘도 잘 갑니다.',
    Trial(
      tools: {Tool.hammer, Tool.bomb, Tool.acid, Tool.lunch},
      guard: Guard.tower,
    ),
    goal: 70,
    time: 42,
    tough: 16,
    school: CustomSchool(
      id: 2010,
      leftRooms: 3,
      rightRooms: 3,
      centerFloors: 8,
    ),
    level: 3,
  ),
  _Row(
    '세 방이면 충분해',
    '제일 센 도구 셋을 빌려드릴게요. 대신 딱 세 번만!',
    '세 방에 역사가 바뀌었어요.',
    Trial(tools: {Tool.dino, Tool.hole, Tool.meteor}, uses: 3),
    goal: 60,
    time: 40,
    tough: 10.5,
    school: CustomSchool(id: 2011, theme: _dusk, wall: 7),
    build: Build.alloy,
    level: 4,
  ),
  _Row(
    '방어막과 급식',
    '방어막을 친 학교예요. 가진 건 급식과 분필뿐!',
    '방어막도 급식은 못 막네요.',
    Trial(tools: {Tool.lunch, Tool.chalk, Tool.hammer}),
    goal: 65,
    time: 48,
    tough: 18,
    school: CustomSchool(id: 2012, theme: _night, wall: 1, center: 5),
    build: Build.diamond,
    level: 4,
    boss: Boss(shield: true),
  ),
  _Row(
    '레이저 외과의사',
    '체육관은 건드리지 말고 레이저로 깔끔하게 잘라내세요.',
    '수술은 성공적입니다.',
    Trial(tools: {Tool.laser}, guard: Guard.gym),
    goal: 60,
    time: 55,
    tough: 9,
    school: CustomSchool(id: 2013, gym: true, wall: 4, trim: 2),
    build: Build.steel,
    level: 4,
  ),
  _Row(
    '압수의 달인',
    '선생님이 도구를 계속 압수해요. 바꿔가며 버티세요!',
    '결국 다 돌려받았어요.',
    Trial(tools: {Tool.hammer, Tool.ball, Tool.bowling}),
    goal: 70,
    time: 40,
    tough: 20,
    school: CustomSchool(id: 2014, leftRooms: 3, wall: 3),
    level: 3,
    boss: Boss(seize: true),
  ),
  _Row(
    '고양이 집사',
    '냥펀치만으로 깨보세요. 로봇은 고양이 장난감이에요.',
    '고양이가 만족스러워해요.',
    Trial(tools: {Tool.paw}, kills: 2),
    goal: 65,
    time: 50,
    tough: 19,
    school: CustomSchool(id: 2015, wall: 6, trim: 5, theme: _dusk),
    build: Build.concrete,
    level: 4,
    bots: 2,
  ),
  _Row(
    '도미노',
    '여덟 번만 써서 900연쇄! 한 번에 크게 무너뜨려야 해요.',
    '와르르르르!',
    Trial(tools: {Tool.bomb, Tool.bowling, Tool.laser}, uses: 8, streak: 900),
    goal: 50,
    time: 55,
    tough: 3.9,
    school: CustomSchool(
      id: 2016,
      leftFloors: 7,
      rightFloors: 7,
      leftRooms: 3,
      rightRooms: 3,
      centerFloors: 9,
    ),
    level: 4,
  ),
  _Row(
    '시간도 없고 체육관도 지키고',
    '22초 안에, 체육관은 빼고. 할 수 있겠어요?',
    '이걸 해내다니!',
    Trial(tools: {Tool.fist, Tool.paw, Tool.lunch}, guard: Guard.gym),
    goal: 50,
    time: 22,
    tough: 3,
    school: CustomSchool(id: 2017, gym: true, wall: 5, theme: _dusk),
    build: Build.titanium,
    level: 4,
  ),
  _Row(
    '공룡 조련사',
    '공룡 한 마리로 방어막 두른 보스를 잡으세요.',
    '공룡에게 간식을 주세요.',
    Trial(tools: {Tool.dino, Tool.hammer}),
    goal: 70,
    time: 50,
    tough: 19,
    school: CustomSchool(id: 2018, leftRooms: 3, theme: _night),
    build: Build.alloy,
    level: 4,
    bots: 1,
    boss: Boss(shield: true),
  ),
  _Row(
    '로봇 군단',
    '로봇 여덟 대를 떨어뜨리면서 1,200연쇄까지!',
    '고철값만 해도 어마어마해요.',
    Trial(
      tools: {Tool.hammer, Tool.lunch, Tool.acid, Tool.bomb},
      kills: 8,
      streak: 1200,
    ),
    goal: 70,
    time: 60,
    tough: 20,
    school: CustomSchool(id: 2019, leftRooms: 3, rightRooms: 3, theme: _dusk),
    build: Build.stone,
    level: 4,
    bots: 3,
  ),
  _Row(
    '전설의 철거왕',
    '열두 번만 써서, 체육관은 지키고, 방어막도 깨고, 로봇도 떨어뜨리세요.',
    '당신을 이길 학교는 없어요!',
    Trial(
      tools: {Tool.meteor, Tool.hole, Tool.paw, Tool.laser, Tool.lunch},
      uses: 12,
      guard: Guard.gym,
      kills: 1,
      streak: 800,
    ),
    goal: 65,
    time: 65,
    tough: 7,
    school: CustomSchool(
      id: 2020,
      gym: true,
      leftRooms: 3,
      centerFloors: 9,
      theme: _night,
    ),
    build: Build.dark,
    level: 5,
    bots: 2,
    boss: Boss(shield: true),
  ),
];

Challenge _build(int n, _Row r) {
  final base = r.school.toStage();
  final stage = Stage(
    name: r.title,
    sign: '챌린지학교',
    desc: '',
    time: r.time,
    tough: r.tough,
    theme: base.theme,
    blocks: base.blocks,
    rooms: base.rooms,
    build: r.build,
    bots: r.bots,
    boss: r.boss,
  );
  return Challenge._(
    n,
    r.title,
    r.story,
    r.ending,
    r.goal,
    r.trial,
    r.level,
    stage,
  );
}
