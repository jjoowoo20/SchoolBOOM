part of 'engine.dart';

/// 부서진 칸을 다시 붙이는 로봇. 때려서 떨어뜨릴 수 있다.
class RepairBot {
  RepairBot(this.x, this.y, this.maxHp) : hp = maxHp;
  double x, y, hp, t = 0, flash = 0;
  final double maxHp;
  int? target; // 고치러 가는 칸
  double _work = 0, _rest = 0;
  bool welding = false;
  double workX = 0, workY = 0;
}

/// 플레이어를 방해하는 것들: 수리 로봇과 보스의 방어막, 도구 압수.
class Hazards {
  Hazards(this.g)
    : shieldMax = (g.stage.boss?.shield ?? false) ? 22 * g.stage.tough : 0 {
    shield = shieldMax;
    if (g.stage.bots > 0) _plan = School.build(g.stage).grid;
    _spawns = [for (var i = 0; i < g.stage.bots; i++) 4.0 + i * 3];
  }

  static const double repairTime = .3; // 한 칸 고치는 데 걸리는 시간
  static const double respawn = 9, shieldDown = 9;
  static const double seizeEvery = 11, seizeTime = 4.5;

  final Engine g;
  List<Cell?> _plan = const [];
  late List<double> _spawns; // 다음 로봇이 올 때까지 남은 시간
  final List<RepairBot> bots = [];
  int kills = 0;

  final double shieldMax;
  double shield = 0, shieldFlash = 0, _shieldT = 0;
  bool get shieldUp => shield > 0;

  Tool? _seized;
  double _seizeLeft = 0, _nextSeize = 6;
  bool seized(Tool t) => _seized == t;
  double get seizeRatio => (_seizeLeft / seizeTime).clamp(0, 1);
  bool get angry => _seized != null || shieldFlash > .3;

  /// 방어막이 감싸는 범위(왼쪽, 위, 오른쪽, 아래).
  late final (double, double, double, double) dome = () {
    final l = g.stage.left * cell - 70, r = g.stage.right * cell + 70;
    final top = g.sky - 60;
    return (l, top, r, ground + (ground - top) * .75);
  }();

  bool _announced = false;

  void step(double dt) {
    if (g.stage.boss != null && !_announced) {
      _announced = true;
      g.addText('보스 등장!', worldW / 2, g.sky + 170, 76, 0xFFFF7A63);
      g.sound(Sfx.roar);
    }
    shieldFlash = max(0, shieldFlash - dt * 4);
    if (shieldMax > 0 && !shieldUp && (_shieldT -= dt) <= 0) {
      shield = shieldMax;
      g.addText('방어막 재가동!', worldW / 2, g.sky + 60, 46, 0xFF9BE9FF);
      g.sound(Sfx.whoosh);
    }
    if (g.stage.boss?.seize ?? false) _stepSeize(dt);
    _spawns = [for (final s in _spawns) s - dt];
    while (_spawns.any((s) => s <= 0)) {
      _spawns.remove(_spawns.firstWhere((s) => s <= 0));
      final left = g.chance(.5);
      bots.add(
        RepairBot(
          left ? g.stage.left * cell - 160 : g.stage.right * cell + 160,
          g.sky - 40,
          3 * g.stage.tough,
        ),
      );
    }
    for (final b in bots) {
      _stepBot(b, dt);
    }
  }

  // ───────── 도구 압수 ─────────
  void _stepSeize(double dt) {
    if (_seized != null) {
      if ((_seizeLeft -= dt) <= 0) _seized = null;
      return;
    }
    if ((_nextSeize -= dt) > 0) return;
    _nextSeize = seizeEvery - seizeTime;
    _seized = g.tool;
    _seizeLeft = seizeTime;
    g.addText('${g.tool.label} 압수!', worldW / 2, g.sky + 110, 58, 0xFFFF7A63);
    g.addShake(6);
    g.sound(Sfx.roar, .7);
  }

  // ───────── 방어막 ─────────
  /// 방어막이 대신 맞았으면 true. 이때 서 있는 건물은 피해를 입지 않는다.
  bool absorb(double x, double y, double r, double dmg) {
    if (!shieldUp || g.phase != Phase.play) return false;
    final (l, t, rr, b) = dome;
    final dx = (x - (l + rr) / 2) / ((rr - l) / 2 + r);
    final dy = (y - (t + b) / 2) / ((b - t) / 2 + r);
    if (dx * dx + dy * dy > 1) return false;
    shield -= dmg * (r / 30).clamp(.5, 4);
    if (shieldFlash < .5) g.sound(Sfx.glass, .6);
    shieldFlash = 1;
    if (!shieldUp) {
      shield = 0;
      _shieldT = shieldDown;
      g.addText('방어막 파괴!', worldW / 2, g.sky + 60, 56, 0xFFFFD84D);
      g.addShake(12);
      g.sound(Sfx.bigBoom, .8);
      for (var i = 0; i < 40 * g.detail; i++) {
        final a = pi + g.rnd(0, pi);
        g.addSpark(
          (l + rr) / 2 + cos(a) * (rr - l) / 2,
          (t + b) / 2 + sin(a) * (b - t) / 2,
          cos(a) * -g.rnd(40, 200),
          g.rnd(-60, 200),
          0xFF9BE9FF,
          g.rnd(.4, 1),
        );
      }
    }
    return true;
  }

  // ───────── 수리 로봇 ─────────
  void hitBots(double x, double y, double r, double dmg) {
    if (bots.isEmpty) return;
    for (final b in bots.toList()) {
      final dx = b.x - x, dy = b.y - y;
      final reach = r + 24;
      if (dx * dx + dy * dy > reach * reach) continue;
      b.hp -= dmg;
      b.flash = .1;
      if (b.hp > 0) continue;
      bots.remove(b);
      kills++;
      _spawns.add(respawn);
      if (g._scoring) g.score += 300;
      g.addText('로봇 격추! +300', b.x, b.y - 40, 32, 0xFF9BE9FF);
      g.sound(Sfx.boom, .8);
      g.entities.add(Boom(b.x, b.y, 44, 0xFFFFB52E));
      for (var i = 0; i < 10; i++) {
        g.addSpark(
          b.x,
          b.y,
          g.rnd(-260, 260),
          g.rnd(-320, 60),
          i.isEven ? 0xFFFFD84D : 0xFFDDE6EB,
          g.rnd(.4, .9),
        );
      }
    }
  }

  /// 고칠 수 있는 빈칸: 원래 칸이 있었고, 아래나 옆이 버티고 있는 곳.
  bool _fixable(int i) {
    if (_plan[i] == null || g.grid[i] != null) return false;
    final x = i % cols, below = i + cols;
    return below >= g.grid.length ||
        g.grid[below] != null ||
        (x > 0 && g.grid[i - 1] != null) ||
        (x < cols - 1 && g.grid[i + 1] != null);
  }

  int? _findWork(RepairBot b) {
    int? best;
    var near = double.infinity;
    for (var i = 0; i < _plan.length; i++) {
      if (!_fixable(i)) continue;
      final dx = (i % cols + .5) * cell - b.x;
      final dy = (i ~/ cols + .5) * cell - (b.y + 60);
      var d = (dx * dx + dy * dy) * g.rnd(.8, 1.2);
      // 다른 로봇이 일하는 곳 근처는 피해서 흩어진다
      for (final o in bots) {
        final t = o.target;
        if (o == b || t == null) continue;
        if (t == i) d = double.infinity;
        if ((t % cols - i % cols).abs() < 9) d += 400000;
      }
      if (d < near) {
        near = d;
        best = i;
      }
    }
    return best;
  }

  void _stepBot(RepairBot b, double dt) {
    b.t += dt;
    b.flash = max(0, b.flash - dt);
    b.welding = false;
    var goal = b.target;
    if (goal != null && !_fixable(goal)) goal = b.target = null;
    // 온 건물을 훑는 일이라 가끔씩만 찾는다
    if (goal == null && (b._rest -= dt) <= 0) {
      goal = b.target = _findWork(b);
      b
        .._work = 0
        .._rest = .25;
    }
    // 일이 없으면 지붕 위를 맴돈다
    final tx = goal == null
        ? worldW / 2 + sin(b.t * .8) * 220
        : (goal % cols + .5) * cell;
    final ty = goal == null
        ? g.sky - 30
        : (goal ~/ cols + .5) * cell - 60 + sin(b.t * 5) * 4;
    final dx = tx - b.x, dy = ty - b.y, d = sqrt(dx * dx + dy * dy);
    if (d > 6) {
      final s = min(d, 230 * dt);
      b.x += dx / d * s;
      b.y += dy / d * s;
    }
    if (goal == null || d > 40) return;
    b
      ..welding = true
      ..workX = tx
      ..workY = (goal ~/ cols + .5) * cell;
    if (g.chance(.25 * g.detail)) {
      g.addSpark(
        b.workX,
        b.workY,
        g.rnd(-120, 120),
        g.rnd(-160, 0),
        0xFFB9F4FF,
        .3,
      );
    }
    if ((b._work += dt) < repairTime) return;
    b._work = 0;
    final old = _plan[goal]!;
    g.grid[goal] = Cell(old.mat, old.color, old.sx, old.sy, g.stage.tough)
      ..hp *= .6
      ..block = old.block
      ..repaired = true;
    g.dead--;
    if (g.guarded(old)) g.guardDead--;
    b
      ..target = null
      .._rest = 0;
  }
}
