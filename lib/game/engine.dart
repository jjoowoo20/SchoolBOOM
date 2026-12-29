import 'dart:math';
import 'dart:typed_data';

import 'config.dart';
import 'school.dart';

part 'entities.dart';
part 'hazards.dart';

enum Phase { play, ending, result }

/// 건물에서 떨어져 나와 낙하 중인 덩어리.
class Chunk {
  Chunk(this.cells, this.x0, this.x1, this.y0, this.y1);
  final Map<int, Cell> cells; // 키 = y * cols + x (떼어질 때 자리)
  final int x0, x1, y0, y1;
  double off = 0, vy = 20;
  List<int>? _bottoms;

  List<int> get bottoms => _bottoms ??= [
    for (final k in cells.keys)
      if (!cells.containsKey(k + cols)) k,
  ];
}

enum Bit { shard, paper, desk, spark }

class Particle {
  Particle(
    this.kind,
    this.x,
    this.y,
    this.vx,
    this.vy,
    this.life, {
    this.rot = 0,
    this.vr = 0,
    this.w = 0,
    this.h = 0,
    this.color = 0xFFFFFFFF,
    this.phase = 0,
    this.zero = false,
  });
  final Bit kind;
  double x, y, vx, vy, life, rot, vr, phase;
  final double w, h;
  final int color;
  final bool zero;
}

class Dust {
  Dust(this.x, this.y, this.r, this.vx, this.vy, this.alpha, [this.life = 1]);
  double x, y, r, life;
  final double vx, vy, alpha;
}

class FloatText {
  FloatText(this.text, this.x, this.y, this.size, this.color);
  final String text;
  final double x, y, size;
  final int color;
  double t = 0;
}

class WreckingBall {
  WreckingBall(this.ax, this.ay) : x = ax, y = ay + cable;
  static const double cable = 170, radius = 27;
  double ax, ay, x, y, vx = 0, vy = 0;
}

/// 게임 규칙과 물리. 그리기와 분리돼 있어 테스트에서 화면 없이 돌릴 수 있다.
class Engine {
  Engine(
    this.stage, {
    this.free = false,
    this.levels = const {},
    this.goal,
    this.trial,
    this.onSound,
    int? seed,
  }) : school = School.build(stage),
       _rng = Random(seed),
       time = stage.time {
    grid = school.grid;
    total = school.total;
    jitter = List.generate(cols + 1, (_) => rnd(.6, 1.4));
    usesLeft = trial?.uses;
    if (!unlocked(tool)) tool = Tool.values.firstWhere(unlocked);
    if (trial?.guard case final guard?) {
      _guardBlock = stage.blocks.indexWhere(
        (b) => guard == Guard.gym ? b.gym : b.main,
      );
      guardTotal = grid.where((c) => c?.block == _guardBlock).length;
    }
  }

  final Stage stage;
  final bool free;
  final Trial? trial; // 챌린지 조건
  final int? goal; // 스토리의 목표 파괴율(%). 넘기면 바로 통과
  final Map<Tool, int> levels; // 없는 도구는 1레벨, 0이면 잠김
  final void Function(Sfx sound, double volume)? onSound;
  final School school;
  final Random _rng;

  late final List<Cell?> grid;
  late final int total;
  late final List<double> jitter;
  final Float64List heap = Float64List(cols);

  List<Chunk> chunks = [];
  List<Particle> parts = [];
  List<Dust> dusts = [];
  List<Entity> entities = [];
  late final Hazards hazards = Hazards(this);
  List<FloatText> texts = [];

  Phase phase = Phase.play;
  int dead = 0, score = 0, streak = 0, bestStreak = 0, bonus = 0;
  double time, clock = 0;
  double shake = 0, slow = 0, flash = 0;
  double _streakT = 0, _endT = 0;
  int _shardBudget = 0;

  /// 파편과 먼지의 양(0.25~1). 기기가 버거워하면 화면이 낮춘다. 점수와는 상관없다.
  double detail = 1;
  int get _maxParts => (480 * detail).round();
  int get _maxDust => (60 * detail).round();
  int get _shardsPerStep => (80 * detail).round();

  /// 학교 꼭대기의 높이. 하늘에서 오는 것들의 기준이 된다.
  double get sky => stage.top * cell;
  bool _dirty = false;

  Tool tool = Tool.hammer;
  final List<double> cooldowns = List.filled(Tool.values.length, 0);
  double px = worldW / 2, py = ground - 200; // 손가락 위치
  bool down = false;
  double _hold = 0;
  double? hammerT;
  double hammerX = 0, hammerY = 0;
  WreckingBall? ball;
  bool laserOn = false;
  double laserEnergy = 1;
  double? _laserX, _laserY;

  int get multiplier => min(8, 1 + streak ~/ 80);
  int _guardBlock = -1, guardTotal = 0, guardDead = 0;
  int? usesLeft;
  double _idle = 0;
  String failReason = '';

  bool guarded(Cell c) => c.block == _guardBlock;
  int get guardPercent =>
      guardTotal == 0 ? 0 : (guardDead / guardTotal * 100).floor();

  /// 파괴율. 지켜야 하는 건물은 빼고 센다.
  int get percent => min(
    100,
    ((dead - guardDead) / ((total - guardTotal) * clearRatio) * 100).floor(),
  );

  /// 챌린지에서 화면에 보여줄 조건들과 지금 상태.
  List<({String text, bool? ok})> get objectives {
    final t = trial;
    if (t == null) return const [];
    return [
      if (usesLeft case final n?) (text: '남은 횟수 $n', ok: n > 0 ? null : false),
      if (t.guard case final g?)
        (
          text: '${g.label} 피해 $guardPercent/${Trial.guardLimit}%',
          ok: guardPercent < 8 ? null : false,
        ),
      if (t.streak case final n?)
        (
          text: '연쇄 ${min(bestStreak, n)}/$n',
          ok: bestStreak >= n ? true : null,
        ),
      if (t.kills case final n?)
        (
          text: '격추 ${min(hazards.kills, n)}/$n',
          ok: hazards.kills >= n ? true : null,
        ),
    ];
  }

  bool get _achieved =>
      percent >= (goal ?? 100) &&
      bestStreak >= (trial?.streak ?? 0) &&
      hazards.kills >= (trial?.kills ?? 0);

  /// 챌린지에서 더 할 수 없게 됐는지 살핀다.
  void _checkTrial(double dt) {
    if (guardTotal > 0 && guardPercent >= Trial.guardLimit) {
      failReason = '${trial!.guard!.label}이 너무 많이 부서졌어요.';
      return finish();
    }
    if (usesLeft != 0) return;
    // 마지막 도구의 여파가 다 끝날 때까지 기다린다
    final busy = entities.isNotEmpty || chunks.isNotEmpty || laserOn;
    _idle = busy ? 0 : _idle + dt;
    if (_idle > 1.5) {
      failReason = '도구를 다 썼어요.';
      finish();
    }
  }

  int get finalScore => score + bonus;
  bool get _scoring => phase != Phase.result;

  double rnd(double a, double b) => a + _rng.nextDouble() * (b - a);
  bool chance(double p) => _rng.nextDouble() < p;
  void sound(Sfx s, [double volume = 1]) => onSound?.call(s, volume);

  int level(Tool t) => levels[t] ?? 1;
  bool unlocked(Tool t) => level(t) > 0;

  /// 레벨과 소재의 상성을 모두 넣은 세기.
  double power(Tool t) =>
      powerAt(level(t)) *
      switch (affinity(stage.build, t)) {
        1 => weakPower,
        -1 => strongPower,
        _ => 1,
      };
  double reach(Tool t) => reachAt(level(t));

  double maxCooldown(Tool t) =>
      t.cooldown * cooldownAt(level(t)) * (free ? freeCooldown : 1);

  /// 도구함에 표시할 대기 비율(0이면 사용 가능).
  double cooldownRatio(Tool t) {
    if (hazards.seized(t)) return hazards.seizeRatio;
    if (t == Tool.laser && laserOn) return 1 - laserEnergy;
    final full = maxCooldown(t);
    return full == 0 ? 0 : (cooldowns[t.index] / full).clamp(0, 1);
  }

  bool solidAt(double x, double y) {
    final gx = (x / cell).floor(), gy = (y / cell).floor();
    return gx >= 0 &&
        gx < cols &&
        gy >= 0 &&
        gy < rows &&
        grid[gy * cols + gx] != null;
  }

  // ───────── 효과 ─────────
  void addDust(double x, double y, double r) {
    if (dusts.length < _maxDust) {
      dusts.add(Dust(x, y, r, rnd(-26, 26), rnd(-34, -4), rnd(.3, .6)));
    }
  }

  void addPaper(double x, double y, int n) {
    final many = n > 1;
    for (var i = 0; i < n; i++) {
      parts.add(
        Particle(
          Bit.paper,
          x,
          y,
          rnd(-170, 170) * (many ? 2 : 1),
          -rnd(120, many ? 760 : 300),
          rnd(3, 6),
          rot: rnd(0, 6.28),
          vr: rnd(-4, 4),
          phase: rnd(0, 6.28),
          zero: chance(.5),
        ),
      );
    }
  }

  void addText(String s, double x, double y, double size, int color) =>
      texts.add(FloatText(s, x, max(y, 30), size, color));

  void addShake(double v) => shake = max(shake, v);

  // ───────── 부수기 ─────────
  void _kill(Cell c, double wx, double wy, double ix, double iy) {
    dead++;
    if (guarded(c)) guardDead++;
    streak++;
    _streakT = 1.3;
    if (_scoring) {
      bestStreak = max(bestStreak, streak);
      if (!c.repaired) score += c.mat.points * multiplier;
    }
    final gx = (wx / cell).floor().clamp(0, cols - 1);
    heap[gx] = min(34, heap[gx] + .95);
    final cx = wx + cell / 2, cy = wy + cell / 2;
    // 한꺼번에 많이 부서져도 조각이 한 프레임에 몰리지 않게 한다
    final n = _shardBudget <= 0
        ? 0
        : (parts.length < _maxParts ~/ 2
              ? 2
              : (parts.length < _maxParts ? 1 : 0));
    _shardBudget -= n;
    for (var i = 0; i < n; i++) {
      parts.add(
        Particle(
          Bit.shard,
          cx,
          cy,
          ix * rnd(.4, 1.2) + rnd(-70, 70),
          iy * rnd(.4, 1.2) + rnd(-130, 30),
          rnd(1.6, 3.6),
          rot: rnd(0, 6.28),
          vr: rnd(-9, 9),
          w: rnd(4, 11),
          h: rnd(3, 9),
          color: shade(c.color, rnd(-.25, .12)),
        ),
      );
    }
    if (chance(.045 * detail)) addPaper(cx, cy, 1);
    if (chance(.014 * detail)) {
      parts.add(
        Particle(
          Bit.desk,
          cx,
          cy,
          ix * .6 + rnd(-120, 120),
          iy * .5 - rnd(80, 280),
          4,
          rot: rnd(0, 6.28),
          vr: rnd(-7, 7),
        ),
      );
    }
    if (chance(.2)) addDust(cx, cy, rnd(14, 34));
    sound(c.mat == Mat.glass ? Sfx.glass : Sfx.crack, .5);
    if (c.room >= 0) {
      final r = school.rooms[c.room];
      if (!r.done && ++r.hits >= 7) {
        r.done = true;
        _roomEvent(r.kind, cx, cy);
      }
    }
  }

  void _roomEvent(RoomKind kind, double x, double y) {
    switch (kind) {
      case RoomKind.science:
        if (_scoring) score += 1500;
        addText('과학실 폭발! +1500', x, y - 40, 34, 0xFFA6FF7D);
        for (var i = 0; i < 5; i++) {
          entities.add(
            Delayed(
              .12 + i * .13,
              (g) => g.explode(
                x + g.rnd(-75, 75),
                y + g.rnd(-55, 55),
                66,
                7,
                0xFF8CF06A,
              ),
            ),
          );
        }
      case RoomKind.staff:
        if (_scoring) score += 2000;
        addText('시험지 대방출! +2000', x, y - 40, 34, 0xFFFFD84D);
        addPaper(x, y, (45 * detail).round());
        sound(Sfx.whoosh);
    }
  }

  bool _hurtGrid(int x, int y, double dmg, double ix, double iy) {
    final i = y * cols + x, c = grid[i];
    if (c == null) return false;
    c.hp -= dmg;
    if (c.hp > 0) {
      c.cracked = true;
      return false;
    }
    grid[i] = null;
    _dirty = true;
    _kill(c, x * cell, y * cell, ix, iy);
    return true;
  }

  bool _hurtChunk(Chunk ch, int key, double dmg, double ix, double iy) {
    final c = ch.cells[key];
    if (c == null) return false;
    c.hp -= dmg;
    if (c.hp > 0) {
      c.cracked = true;
      return false;
    }
    ch.cells.remove(key);
    ch._bottoms = null;
    _kill(c, c.x * cell, c.y * cell + ch.off, ix, iy);
    return true;
  }

  /// 원 안의 모든 칸(서 있는 것과 떨어지는 것)에 피해를 주고, 부순 칸 수를 돌려준다.
  int blast(
    double x,
    double y,
    double r,
    double dmg, {
    double push = 200,
    double bx = 0,
    double by = 0,
  }) {
    hazards.hitBots(x, y, r, dmg);
    final blocked = hazards.absorb(x, y, r, dmg);
    var n = 0;
    void hit(double dx, double dy, bool Function(double, double, double) fn) {
      final d = sqrt(dx * dx + dy * dy);
      if (d > r + 4) return;
      final q = push / (d + 1);
      if (fn(dmg * (1 - .6 * d / r) * rnd(.8, 1.2), dx * q + bx, dy * q + by)) {
        n++;
      }
    }

    final x0 = max(0, ((x - r) / cell).floor());
    final x1 = min(cols - 1, ((x + r) / cell).floor());
    final y0 = max(0, ((y - r) / cell).floor());
    final y1 = min(rows - 1, ((y + r) / cell).floor());
    for (var gy = y0; gy <= y1 && !blocked; gy++) {
      for (var gx = x0; gx <= x1; gx++) {
        if (grid[gy * cols + gx] == null) continue;
        hit(
          (gx + .5) * cell - x,
          (gy + .5) * cell - y,
          (d, ix, iy) => _hurtGrid(gx, gy, d, ix, iy),
        );
      }
    }
    for (final ch in chunks) {
      if (x + r < ch.x0 * cell ||
          x - r > (ch.x1 + 1) * cell ||
          y + r < ch.y0 * cell + ch.off ||
          y - r > (ch.y1 + 1) * cell + ch.off) {
        continue;
      }
      // 덩어리 전체가 아니라 원에 걸치는 칸만 찾아본다
      final top = max(ch.y0, ((y - r - ch.off) / cell).floor());
      final bottom = min(ch.y1, ((y + r - ch.off) / cell).floor());
      for (var gy = top; gy <= bottom; gy++) {
        for (var gx = max(x0, ch.x0); gx <= min(x1, ch.x1); gx++) {
          final k = gy * cols + gx;
          if (!ch.cells.containsKey(k)) continue;
          hit(
            (gx + .5) * cell - x,
            (gy + .5) * cell + ch.off - y,
            (d, ix, iy) => _hurtChunk(ch, k, d, ix, iy),
          );
        }
      }
    }
    return n;
  }

  void explode(
    double x,
    double y,
    double r,
    double dmg, [
    int color = 0xFFFF9D2E,
  ]) {
    blast(x, y, r, dmg, push: 420);
    entities.add(Boom(x, y, r, color));
    for (var i = 0; i < r / 7 * detail; i++) {
      final a = rnd(0, 2 * pi), v = rnd(120, r * 5);
      addSpark(x, y, cos(a) * v, sin(a) * v - 80, color, rnd(.3, .8));
    }
    for (var i = 0; i < r / 12 * detail; i++) {
      addDust(x + rnd(-r, r) * .6, y + rnd(-r, r) * .6, rnd(.25, .55) * r);
    }
    for (final p in parts) {
      final dx = p.x - x, dy = p.y - y, d = sqrt(dx * dx + dy * dy);
      if (d > 1 && d < r * 1.5 && p.kind != Bit.spark) {
        p.vx += dx / d * 160;
        p.vy += dy / d * 160 - 60;
      }
    }
    addShake(r / 8);
    sound(r > 80 ? Sfx.bigBoom : Sfx.boom, (r / 100).clamp(.4, 1));
  }

  void addSpark(
    double x,
    double y,
    double vx,
    double vy,
    int color,
    double life,
  ) => parts.add(Particle(Bit.spark, x, y, vx, vy, life, color: color));

  // ───────── 무너짐 계산 ─────────
  final Int16List _dist = Int16List(cols * rows);

  final Int32List _queue = Int32List(cols * rows);

  /// 땅에서부터 받침을 따라간다. 위로는 공짜, 옆이나 아래로 매달리면 1씩 부담이
  /// 늘고, [overhang]을 넘거나 땅과 끊긴 칸은 덩어리로 떨어져 나간다.
  /// 자주 불리므로 이웃 칸을 직접 펼쳐 쓰고 버퍼를 재사용한다.
  void _checkSupport() {
    _dirty = false;
    const none = 999, last = (rows - 1) * cols;
    final dist = _dist, g = grid;
    dist.fillRange(0, dist.length, none);
    var cur = <int>[];
    for (var i = last; i < rows * cols; i++) {
      if (g[i] != null) {
        dist[i] = 0;
        cur.add(i);
      }
    }
    for (var d = 0; d <= overhang && cur.isNotEmpty; d++) {
      final next = <int>[];
      final spread = d < overhang;
      void visit(int j) {
        if (g[j] != null && dist[j] > d + 1) {
          dist[j] = d + 1;
          next.add(j);
        }
      }

      for (var q = 0; q < cur.length; q++) {
        final i = cur[q];
        if (dist[i] != d) continue;
        final up = i - cols;
        if (up >= 0 && g[up] != null && dist[up] > d) {
          dist[up] = d;
          cur.add(up);
        }
        if (!spread) continue;
        final x = i % cols;
        if (x > 0) visit(i - 1);
        if (x < cols - 1) visit(i + 1);
        if (i < last) visit(i + cols);
      }
      cur = next;
    }
    final queue = _queue;
    for (var s = 0; s < g.length; s++) {
      if (g[s] == null || dist[s] != none) continue;
      var n = 0;
      void visit(int j) {
        if (g[j] != null && dist[j] == none) {
          dist[j] = -1;
          queue[n++] = j;
        }
      }

      visit(s);
      for (var q = 0; q < n; q++) {
        final i = queue[q], x = i % cols;
        if (x > 0) visit(i - 1);
        if (x < cols - 1) visit(i + 1);
        if (i >= cols) visit(i - cols);
        if (i < last) visit(i + cols);
      }
      _detach(queue.sublist(0, n));
    }
  }

  void _detach(List<int> list) {
    if (list.length < 5) {
      for (final i in list) {
        _hurtGrid(i % cols, i ~/ cols, double.infinity, 0, 0);
      }
      return;
    }
    var x0 = cols, x1 = 0, y0 = rows, y1 = 0;
    final cells = <int, Cell>{};
    for (final i in list) {
      final x = i % cols, y = i ~/ cols;
      x0 = min(x0, x);
      x1 = max(x1, x);
      y0 = min(y0, y);
      y1 = max(y1, y);
      cells[i] = grid[i]!
        ..x = x
        ..y = y;
      grid[i] = null;
    }
    chunks.add(Chunk(cells, x0, x1, y0, y1));
    if (list.length > 60) sound(Sfx.rumble);
    if (list.length > 500) {
      slow = .55;
      addText('와르르!', (x0 + x1) / 2 * cell, y0 * cell, 54, 0xFFFFFFFF);
    }
  }

  /// 덩어리를 한 단계 떨어뜨린다. 계속 떨어지는 중이면 true.
  bool _stepChunk(Chunk ch, double dt) {
    ch.vy = min(900, ch.vy + gravity * dt);
    var left = ch.vy * dt;
    for (
      var guard = 0;
      left > 0 && ch.cells.isNotEmpty && guard < 12;
      guard++
    ) {
      final mv = min(left, cell / 2), next = ch.off + mv;
      final dr = (next / cell).ceil();
      final hits = [
        for (final k in ch.bottoms)
          if (k ~/ cols + dr >= rows || grid[k + dr * cols] != null) k,
      ];
      if (hits.isEmpty) {
        ch.off = next;
        left -= mv;
        continue;
      }
      if (ch.vy < crushSpeed) {
        _settle(ch);
        return false;
      }
      // 닿은 칸끼리 서로 부순다
      final v = ch.vy, d = .6 + v / 130;
      for (final k in hits) {
        final x = k % cols, r = k ~/ cols + dr;
        if (r < rows) _hurtGrid(x, r, d * rnd(.6, 1.2), rnd(-140, 140), -40);
        _hurtChunk(ch, k, d * rnd(.6, 1.2), rnd(-190, 190), -rnd(40, 160));
        if (chance(.12)) addDust(x * cell, min(ground, r * cell), rnd(24, 52));
      }
      final ratio = min(1, hits.length / (ch.x1 - ch.x0 + 1));
      ch.vy *= 1 - (.07 + .2 * ratio);
      addShake(min(13, hits.length * v / 3600));
      if (hits.length > 6) sound(Sfx.rumble);
      left -= mv;
    }
    return ch.cells.isNotEmpty;
  }

  void _settle(Chunk ch) {
    // _stepChunk가 비어 있음을 확인한 줄. 내림하면 한 칸 떠서 무한히 다시 떨어진다.
    final dr = (ch.off / cell - 1e-6).ceil();
    for (final MapEntry(key: k, value: c) in ch.cells.entries) {
      final i = k + dr * cols;
      if (i >= grid.length || grid[i] != null) {
        _kill(c, c.x * cell, min(c.y + dr, rows - 1) * cell, 0, -60);
      } else {
        grid[i] = c;
      }
    }
    ch.cells.clear();
    _dirty = true;
  }

  // ───────── 도구 ─────────
  void select(Tool t) {
    if (unlocked(t)) tool = t;
  }

  void pointerDown(double x, double y) {
    if (phase != Phase.play) return;
    pointerMove(x, y);
    down = true;
    _useTool();
  }

  void pointerMove(double x, double y) {
    px = x.clamp(-300, worldW + 300);
    py = min(ground - 4, y);
  }

  void pointerUp() => down = false;

  void _useTool() {
    if (hazards.seized(tool)) return;
    final x = px, y = py;
    if (tool == Tool.hammer) return _swing();
    if (tool == Tool.ball || cooldowns[tool.index] > 0) return;
    if (usesLeft case final n?) {
      if (n <= 0) return;
      usesLeft = n - 1;
    }
    if (tool == Tool.laser) {
      if (!laserOn) laserEnergy = 1;
      laserOn = true;
      _laserX = _laserY = null;
      return;
    }
    cooldowns[tool.index] = maxCooldown(tool);
    _tellAffinity();
    switch (tool) {
      case Tool.bomb:
        entities.add(Bomb(x, min(y, ground - 12)));
      case Tool.chalk:
        const colors = [0xFFFFFFFF, 0xFFFFD84D, 0xFFFF8FA3, 0xFF8FD3FF];
        for (var i = 0; i < 10; i++) {
          entities.add(
            Delayed(i * .07, (g) {
              final left = i.isOdd;
              g.entities.add(
                Chalk(
                  left ? -60 : worldW + 60,
                  g.sky + g.rnd(40, 360),
                  left ? 260 : -260,
                  -g.rnd(260, 460),
                  x + g.rnd(-58, 58),
                  y + g.rnd(-48, 48),
                  colors[i % 4],
                ),
              );
              g.sound(Sfx.whoosh, .6);
            }),
          );
        }
      case Tool.paw:
        entities.add(Paw(x, max(y, sky + 40), sky - 330));
        sound(Sfx.meow);
      case Tool.tornado:
        entities.add(Tornado(x, x < worldW / 2 ? 1 : -1));
        sound(Sfx.whoosh);
      case Tool.quake:
        entities.add(Quake());
        addText('흔들흔들!', worldW / 2, sky + 90, 48, 0xFFFFD84D);
      case Tool.meteor:
        entities.add(Meteor(x + 620, y - 860, x, y));
        sound(Sfx.whoosh);
      case Tool.fist:
        // 먼 쪽에서 날아와야 뚫고 지나가는 맛이 있다
        entities.add(Fist(x, min(y, ground - 40), x < worldW / 2 ? -1 : 1));
        sound(Sfx.whoosh);
      case Tool.dino:
        final dir = x < worldW / 2 ? 1 : -1;
        final edge = dir > 0
            ? stage.left * cell - 130
            : stage.right * cell + 130;
        entities.add(Dino(edge, dir));
        sound(Sfx.roar);
        addText('크아앙!', edge + dir * 150, ground - 260, 54, 0xFFA6FF7D);
      case Tool.bowling:
        final dir = x < worldW / 2 ? 1 : -1;
        final edge = dir > 0
            ? stage.left * cell - 200
            : stage.right * cell + 200;
        entities.add(BowlingBall(edge, dir));
        sound(Sfx.rumble);
      case Tool.acid:
        entities.add(AcidCloud(x, sky - 40));
        sound(Sfx.whoosh);
      case Tool.lunch:
        const menu = Dish.values;
        for (var i = 0; i < 6; i++) {
          entities.add(
            Delayed(i * .09, (g) {
              g.entities.add(
                Lunch(
                  menu[i % menu.length],
                  x < worldW / 2
                      ? stage.left * cell - 260
                      : stage.right * cell + 260,
                  ground - 40,
                  x + g.rnd(-75, 75),
                  y + g.rnd(-65, 65),
                ),
              );
              g.sound(Sfx.whoosh, .6);
            }),
          );
        }
        addText('급식 왔어요!', x, y - 110, 44, 0xFFFFD84D);
      case Tool.hole:
        entities.add(BlackHole(x, min(y, ground - 30)));
        sound(Sfx.whoosh);
      case Tool.hammer || Tool.ball || Tool.laser:
        break;
    }
  }

  final Set<Tool> _told = {};

  /// 도구를 처음 쓸 때 상성을 알려준다.
  void _tellAffinity() {
    final a = affinity(stage.build, tool);
    if (a == 0 || !_told.add(tool)) return;
    addText(
      a > 0 ? '효과가 굉장해요!' : '별로 안 먹혀요...',
      px,
      py + 50,
      36,
      a > 0 ? 0xFFA6FF7D : 0xFFB9C6CF,
    );
  }

  void _swing() {
    if (_hold > 0 || hazards.seized(tool)) return;
    _hold = .17;
    hammerT = 0;
    hammerX = px;
    hammerY = py;
    if (blast(
          px,
          py,
          30 * reach(Tool.hammer),
          5.5 * power(Tool.hammer),
          push: 170,
        ) >
        0) {
      addShake(3);
      sound(Sfx.crack);
      if (chance(.22)) {
        const words = ['쾅!', '퍽!', '와직!', '콰직!'];
        addText(words[_rng.nextInt(4)], px, py - 26, 28, 0xFFFFFFFF);
      }
    }
  }

  double get ufoX =>
      (worldW / 2 + (px - worldW / 2) * .45).clamp(80, worldW - 80);
  double get ufoY => sky - 30 + sin(clock * 3) * 5;

  void _stepLaser(double dt) {
    if (!laserOn) {
      if (cooldowns[Tool.laser.index] <= 0) laserEnergy = 1;
      return;
    }
    if (!down ||
        tool != Tool.laser ||
        laserEnergy <= 0 ||
        hazards.seized(Tool.laser)) {
      laserOn = false;
      cooldowns[Tool.laser.index] =
          maxCooldown(Tool.laser) * (1.15 - laserEnergy).clamp(.15, 1);
      return;
    }
    laserEnergy -= dt / ((free ? 8 : 2.4) * power(Tool.laser));
    // 빔 끝이 지나간 자리만 자른다. 빠르게 그어도 끊기지 않게 직전 위치에서 잇는다.
    final fx = _laserX ?? px, fy = _laserY ?? py;
    final dx = px - fx, dy = py - fy;
    final n = max(1, (sqrt(dx * dx + dy * dy) / 8).ceil());
    for (var k = 1; k <= n; k++) {
      blast(
        fx + dx * k / n,
        fy + dy * k / n,
        13 * reach(Tool.laser),
        9 * power(Tool.laser),
        push: 60,
      );
    }
    _laserX = px;
    _laserY = py;
    if (chance(.7)) {
      addSpark(px, py, rnd(-260, 260), rnd(-320, 20), 0xFF6FF2C4, rnd(.2, .5));
    }
    addShake(1.6);
    sound(Sfx.laser, .5);
  }

  void _stepBall(double dt) {
    if (tool != Tool.ball || hazards.seized(Tool.ball)) {
      ball = null;
      return;
    }
    const cable = WreckingBall.cable, r = WreckingBall.radius;
    final ty = py - cable, b = ball ??= WreckingBall(px, ty);
    final k = min(1, dt * 13);
    b.ax += (px - b.ax) * k;
    b.ay += (ty - b.ay) * k;
    b.vy += gravity * 2.6 * dt;
    b.x += b.vx * dt;
    b.y += b.vy * dt;
    var dx = b.x - b.ax, dy = b.y - b.ay;
    final d = sqrt(dx * dx + dy * dy);
    if (d > cable) {
      // 줄 길이 유지: 바깥으로 나가는 속도를 없앤다
      dx /= d;
      dy /= d;
      final over = d - cable;
      b.x -= dx * over;
      b.y -= dy * over;
      b.vx -= dx * over / dt * .55;
      b.vy -= dy * over / dt * .55;
      final out = b.vx * dx + b.vy * dy;
      if (out > 0) {
        b.vx -= dx * out;
        b.vy -= dy * out;
      }
    }
    b.vx *= 1 - 1.5 * dt;
    b.vy *= 1 - 1.5 * dt;
    var speed = sqrt(b.vx * b.vx + b.vy * b.vy);
    if (speed > 1500) {
      b.vx *= 1500 / speed;
      b.vy *= 1500 / speed;
      speed = 1500;
    }
    if (b.y > ground - r) {
      b.y = ground - r;
      b.vy *= -.25;
    }
    if (speed > 170) {
      final n = blast(
        b.x,
        b.y,
        (r + 7) * reach(Tool.ball),
        speed / 75 * power(Tool.ball),
        push: 80,
        bx: b.vx * .4,
        by: b.vy * .4,
      );
      if (n > 0) {
        final s = max(.72, 1 - n * .018);
        b.vx *= s;
        b.vy *= s;
        addShake(min(9, n * .7));
        sound(n > 5 ? Sfx.boom : Sfx.crack, .7);
      }
    }
  }

  // ───────── 한 단계 진행 ─────────
  bool passed = false; // 목표를 넘겼거나 다 부쉈다

  /// 남은 시간으로 매기는 별점(0~3).
  int get stars => !passed
      ? 0
      : time >= stage.time * .35
      ? 3
      : time >= stage.time * .15
      ? 2
      : 1;

  void finish({bool cleared = false}) {
    if (phase != Phase.play) return;
    passed = cleared;
    phase = Phase.ending;
    down = laserOn = false;
    ball = null;
    _endT = 2.1;
    if (cleared && !free) bonus = max(0, time).ceil() * 300;
    sound(Sfx.bell);
    final word = !cleared
        ? (goal == null ? '수업 끝!' : (time > 0 ? '실패!' : '시간 끝!'))
        : (percent >= 100 ? '완전 철거!' : '목표 달성!');
    addText(word, worldW / 2, sky + 170, 84, 0xFFFFD84D);
  }

  void step(double dt) {
    clock += dt;
    _shardBudget = _shardsPerStep;
    switch (phase) {
      case Phase.play:
        for (var i = 0; i < cooldowns.length; i++) {
          cooldowns[i] = max(0, cooldowns[i] - dt);
        }
        _hold -= dt;
        if (down && tool == Tool.hammer) _swing();
        _stepLaser(dt);
        _stepBall(dt);
        hazards.step(dt);
        if (!free) {
          final before = time.ceil();
          time -= dt;
          if (time > 0 && time < 5 && time.ceil() != before) sound(Sfx.click);
        }
        final cleared = _achieved;
        if (cleared || (!free && time <= 0)) finish(cleared: cleared);
        if (trial != null) _checkTrial(dt);
      case Phase.ending:
        _endT -= dt;
        if (_endT <= 0) phase = Phase.result;
      case Phase.result:
        break;
    }

    // 처리 중에 새 개체가 추가될 수 있어 목록을 갈아끼운다
    final now = entities;
    entities = [];
    final alive = now.where((e) => e.step(this, dt)).toList();
    entities = alive..addAll(entities);

    if (_dirty) _checkSupport();
    chunks.removeWhere((ch) => !_stepChunk(ch, dt));

    if (hammerT case final t?) hammerT = t + dt * 6 > 1 ? null : t + dt * 6;
    _streakT -= dt;
    if (_streakT <= 0) streak = 0;
    parts.removeWhere((p) => !_stepParticle(p, dt));
    dusts.removeWhere((d) {
      d.x += d.vx * dt;
      d.y += d.vy * dt;
      d.r += 26 * dt;
      return (d.life -= dt * .85) <= 0;
    });
    texts.removeWhere((t) => (t.t += dt) >= 1.1);
  }

  bool _stepParticle(Particle p, double dt) {
    p.life -= dt;
    if (p.life <= 0) return false;
    final paper = p.kind == Bit.paper;
    if (paper) {
      p.phase += dt * 5;
      p.vx += (sin(p.phase) * 60 - p.vx) * dt * 1.6;
      p.vy += (75 - p.vy) * dt * 1.7;
    } else {
      p.vy += gravity * (p.kind == Bit.spark ? .4 : 1) * dt;
    }
    p.x += p.vx * dt;
    p.y += p.vy * dt;
    p.rot += p.vr * dt;
    if (p.y > ground - 3 && p.vy > 0) {
      p.y = ground - 3;
      p.vy *= paper ? 0 : -.32;
      p.vx *= .6;
      p.vr *= paper ? 0 : .4;
    }
    return true;
  }
}

/// k < 0이면 어둡게, k > 0이면 밝게.
int shade(int argb, double k) {
  int f(int v) =>
      (k < 0 ? v * (1 + k) : v + (255 - v) * k).round().clamp(0, 255);
  return 0xFF000000 |
      f(argb >> 16 & 255) << 16 |
      f(argb >> 8 & 255) << 8 |
      f(argb & 255);
}
