part of 'engine.dart';

/// 화면에서 스스로 움직이는 것들. [step]이 false를 돌려주면 사라진다.
sealed class Entity {
  bool step(Engine g, double dt);
}

class Delayed extends Entity {
  Delayed(this.t, this.run);
  double t;
  final void Function(Engine g) run;

  @override
  bool step(Engine g, double dt) {
    if ((t -= dt) > 0) return true;
    run(g);
    return false;
  }
}

class Boom extends Entity {
  Boom(this.x, this.y, this.r, this.color);
  final double x, y, r;
  final int color;
  double t = 0;

  @override
  bool step(Engine g, double dt) => (t += dt * 2.6) < 1;
}

class Bomb extends Entity {
  Bomb(this.x, this.y);
  final double x;
  double y, vy = 0, fuse = 1;

  @override
  bool step(Engine g, double dt) {
    fuse -= dt;
    if (y < ground - 12 && !g.solidAt(x, y + 6)) {
      vy += gravity * dt;
      y = min(ground - 12, y + vy * dt);
    } else {
      vy = 0;
    }
    if (fuse > 0) return true;
    g.explode(
      x,
      y,
      88 * g.reach(Tool.bomb),
      max(11, 1.3 * g.stage.tough) * g.power(Tool.bomb),
    );
    return false;
  }
}

class Chalk extends Entity {
  Chalk(this.x, this.y, this.vx, this.vy, this.tx, this.ty, this.color);
  double x, y, vx, vy, t = 0;
  final double tx, ty;
  final int color;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    final dx = tx - x, dy = ty - y, d = max(1.0, sqrt(dx * dx + dy * dy));
    final k = min(1, dt * (2 + t * 9)), v = 520 + t * 700;
    vx += (dx / d * v - vx) * k;
    vy += (dy / d * v - vy) * k;
    x += vx * dt;
    y += vy * dt;
    if (g.chance(.5) && g.dusts.length < g._maxDust) {
      g.dusts.add(Dust(x, y, 7, 0, 0, .7, .45));
    }
    if (d >= 20 && t <= 3) return true;
    g.explode(
      x,
      y,
      36 * g.reach(Tool.chalk),
      1.7 * g.stage.tough * g.power(Tool.chalk),
      color,
    );
    return false;
  }
}

class Paw extends Entity {
  Paw(this.x, this.ty, this.from) : y = from;
  final double x, ty, from;
  double y, t = 0;
  bool landed = false;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    final power = g.power(Tool.paw), reach = g.reach(Tool.paw);
    if (!landed) {
      y = min(ty, y + 2000 * dt);
      g.blast(x, y, 78 * reach, 9 * power, push: 260, by: 160);
      if (y >= ty) {
        landed = true;
        t = 0;
        g.blast(x, y, 92 * reach, 12 * power, push: 380);
        g.addShake(15);
        g.sound(Sfx.bigBoom, .9);
        g.addText('냥!', x, y - 100, 60, 0xFFFF8FA3);
        for (var i = 0; i < 8; i++) {
          g.addDust(x + g.rnd(-90, 90), y + 30, g.rnd(24, 50));
        }
      }
    } else if (t > .28) {
      y -= 900 * dt;
    }
    return y > from - 160;
  }
}

class Tornado extends Entity {
  Tornado(this.x, this.dir);
  double x, t = 0, _tick = 0;
  final int dir;

  double xAt(double y) =>
      x + sin(t * 5 + y * .012) * 20 * (1 - y / ground * .6);

  @override
  bool step(Engine g, double dt) {
    t += dt;
    _tick += dt;
    x += dir * 125 * dt;
    while (_tick > .05) {
      _tick -= .05;
      for (var i = 0; i < 2; i++) {
        final h = g.rnd(0, 1), y = ground - h * (ground - g.sky);
        g.blast(
          xAt(y) + g.rnd(-1, 1) * (16 + h * 62),
          y,
          18 * g.reach(Tool.tornado),
          2.1 *
              min(4, g.stage.tough) *
              g.power(Tool.tornado), // 튼튼한 학교에서도 제 몫을 하게
          push: 60,
          bx: g.rnd(-260, 260),
          by: -260,
        );
      }
    }
    for (final p in g.parts) {
      final w = 60 + (ground - p.y) * .3, dx = xAt(p.y) - p.x;
      if (dx.abs() < w * 1.7) {
        p.vx += dx * 16 * dt + cos(t * 9 + p.y * .02) * 1500 * dt;
        p.vy = max(p.vy - 2100 * dt, -520);
        p.life += dt * .7;
      }
    }
    g.addShake(2.5);
    g.sound(Sfx.rumble, .7);
    return t < 5.5 && x > -120 && x < worldW + 120;
  }
}

class Quake extends Entity {
  double t = 2.4, _tick = 0;

  @override
  bool step(Engine g, double dt) {
    t -= dt;
    _tick += dt;
    g.addShake(9);
    g.sound(Sfx.rumble);
    while (_tick > .07) {
      _tick -= .07;
      final base = [
        for (var i = (rows - 4) * cols; i < rows * cols; i++)
          if (g.grid[i] != null) i,
      ];
      if (base.isNotEmpty) {
        final i = base[g._rng.nextInt(base.length)];
        g.blast(
          (i % cols + .5) * cell,
          (i ~/ cols + .5) * cell,
          32 * g.reach(Tool.quake),
          2.2 * min(4, g.stage.tough) * g.power(Tool.quake),
          push: 90,
        );
      }
      g.blast(g.rnd(0, worldW), g.rnd(0, ground), 26, 1.6, push: 60);
      g.addDust(g.rnd(0, worldW), ground, g.rnd(14, 34));
    }
    return t > 0;
  }
}

class Meteor extends Entity {
  Meteor(this.x, this.y, this.tx, this.ty);
  double x, y, t = 0;
  final double tx, ty;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    final dx = tx - x, dy = ty - y, d = sqrt(dx * dx + dy * dy);
    final s = 1250 * dt;
    if (d <= s) {
      g.explode(
        tx,
        ty,
        158 * g.reach(Tool.meteor),
        17 * g.power(Tool.meteor),
        0xFFFF7A2E,
      );
      g.shake = 26;
      g.flash = 1;
      g.slow = .5;
      g.addText('콰아앙!', tx, ty - 90, 70, 0xFFFFD84D);
      return false;
    }
    x += dx / d * s;
    y += dy / d * s;
    g.blast(x, y, 34, 12, push: 240, bx: dx / d * 200);
    for (var i = 0; i < 2; i++) {
      g.addSpark(
        x + g.rnd(-20, 20),
        y + g.rnd(-20, 20),
        -dx / d * 140 + g.rnd(-60, 60),
        -dy / d * 140 + g.rnd(-60, 60),
        g.chance(.5) ? 0xFFFFD84D : 0xFFFF7A2E,
        g.rnd(.3, .7),
      );
    }
    return true;
  }
}

/// 옆에서 날아와 누른 곳까지 뚫고 가는 로봇 주먹.
class Fist extends Entity {
  Fist(this.tx, this.y, this.dir) : x = dir > 0 ? -160 : worldW + 160;
  final double tx, y;
  final int dir; // 1이면 왼쪽에서 오른쪽으로
  double x, t = 0;
  bool landed = false;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    final power = g.power(Tool.fist), reach = g.reach(Tool.fist);
    if (landed) {
      if (t > .25) x -= dir * 1300 * dt;
      return x > -400 && x < worldW + 400;
    }
    final left = (tx - x) * dir, move = min(left, 1500 * dt);
    x += dir * move;
    g.blast(x, y, 52 * reach, 7 * power, push: 200, bx: dir * 320);
    g.addShake(3);
    if (left - move <= 0) {
      landed = true;
      t = 0;
      g.blast(x, y, 92 * reach, 17 * power, push: 380, bx: dir * 200);
      g.addShake(15);
      g.sound(Sfx.bigBoom, .9);
      g.addText('로켓 펀치!', x, y - 80, 52, 0xFFFFD84D);
      for (var i = 0; i < 6; i++) {
        g.addDust(x + g.rnd(-60, 60), y + g.rnd(-60, 60), g.rnd(24, 46));
      }
    }
    return true;
  }
}

/// 학교를 가로질러 걸어가며 발과 머리로 부수는 공룡.
class Dino extends Entity {
  Dino(this.x, this.dir);
  final int dir;
  double x, t = 0, _tick = 0;
  int steps = 0;
  static const double stride = .4; // 한 걸음에 걸리는 시간

  @override
  bool step(Engine g, double dt) {
    t += dt;
    _tick += dt;
    x += dir * 185 * dt;
    final power = g.power(Tool.dino), reach = g.reach(Tool.dino);
    final hard = min(4, g.stage.tough);
    while (_tick > .1) {
      _tick -= .1;
      // 몸통과 물어뜯는 머리
      g.blast(
        x + dir * 40,
        ground - 80,
        46 * reach,
        hard * power,
        push: 120,
        bx: dir * 160,
      );
      g.blast(
        x + dir * 95,
        ground - 175 + sin(t * 8) * 14,
        38 * reach,
        1.15 * hard * power,
        push: 160,
        bx: dir * 120,
        by: -120,
      );
    }
    if (t ~/ stride > steps) {
      steps++;
      g.blast(
        x + dir * 25,
        ground - 16,
        62 * reach,
        2.5 * hard * power,
        push: 260,
        by: -120,
      );
      g.addShake(8);
      g.sound(Sfx.boom, .8);
      g.addDust(x + dir * 20, ground, g.rnd(26, 44));
    }
    return x > g.stage.left * cell - 220 && x < g.stage.right * cell + 220;
  }
}

/// 주변을 빨아들이다가 터지는 블랙홀.
class BlackHole extends Entity {
  BlackHole(this.x, this.y);
  final double x, y;
  double t = 0, _tick = 0;
  static const double life = 2.4;

  double get size => min(1, t * 1.6) * (1 + sin(t * 14) * .04);

  @override
  bool step(Engine g, double dt) {
    t += dt;
    _tick += dt;
    final power = g.power(Tool.hole), reach = g.reach(Tool.hole);
    final hard = min(4, g.stage.tough);
    while (_tick > .1) {
      _tick -= .1;
      g.blast(x, y, 100 * reach * size, 1.35 * hard * power, push: -900);
    }
    for (final p in g.parts) {
      final dx = x - p.x, dy = y - p.y, d = sqrt(dx * dx + dy * dy) + 1;
      if (d > 330) continue;
      // 안쪽으로 당기면서 소용돌이치게 돌린다
      p.vx += (dx / d * 2600 - dy / d * 900) * dt;
      p.vy += (dy / d * 2600 + dx / d * 900) * dt;
      if (d < 26) p.life = 0;
    }
    g.addShake(3);
    g.sound(Sfx.rumble, .8);
    if (t < life) return true;
    g.explode(x, y, 140 * reach, 4.5 * hard * power, 0xFFB86BFF);
    g.flash = max(g.flash, .5);
    g.slow = max(g.slow, .3);
    g.addText('콰직!', x, y - 80, 60, 0xFFE3C2FF);
    return false;
  }
}

/// 땅을 굴러 1층을 쓸어버리는 볼링공. 많이 부술수록 느려진다.
class BowlingBall extends Entity {
  BowlingBall(this.x, this.dir);
  static const double radius = 46;
  final int dir;
  double x, speed = 760, rot = 0;
  int _hit = 0;

  @override
  bool step(Engine g, double dt) {
    final power = g.power(Tool.bowling), reach = g.reach(Tool.bowling);
    x += dir * speed * dt;
    rot += dir * speed * dt / radius;
    final n = g.blast(
      x,
      ground - radius,
      (radius + 8) * reach,
      0.75 * min(5, g.stage.tough) * power,
      push: 260,
      bx: dir * speed * .5,
      by: -160,
    );
    if (n > 0) {
      if (_hit < 60 && _hit + n >= 60) {
        g.addText('스트라이크!', x, ground - 170, 56, 0xFFFFD84D);
        g.sound(Sfx.bigBoom, .8);
      }
      _hit += n;
      g.addShake(5);
      g.sound(Sfx.boom, .6);
    }
    // 강화할수록 덜 느려져서 더 멀리 굴러간다
    speed -= 70 * dt + n * 1.6 / power;
    if (speed > 60 && x > -400 && x < worldW + 400) return true;
    for (var i = 0; i < 5; i++) {
      g.addDust(x + g.rnd(-40, 40), ground - 20, g.rnd(20, 40));
    }
    return false;
  }
}

/// 떠 있는 동안 아래쪽 지붕을 녹이는 산성 구름.
class AcidCloud extends Entity {
  AcidCloud(this.x, this.y);
  static const double life = 5, half = 135;
  final double x, y;
  double t = 0, _tick = 0;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    _tick += dt;
    final power = g.power(Tool.acid), reach = g.reach(Tool.acid);
    while (_tick > .035) {
      _tick -= .035;
      final dx = x + g.rnd(-half, half) * reach, gx = (dx / cell).floor();
      if (gx < 0 || gx >= cols) continue;
      // 맨 위 칸을 찾아 녹인다
      var gy = 0;
      while (gy < rows && g.grid[gy * cols + gx] == null) {
        gy++;
      }
      final top = gy * cell;
      g.blast(
        dx,
        top + 6,
        20 * reach,
        1.5 * min(6, g.stage.tough) * power,
        push: 30,
        by: -60,
      );
      if (g.chance(.4 * g.detail)) {
        g.addSpark(dx, top, g.rnd(-50, 50), -g.rnd(60, 160), 0xFF9BE34A, .4);
      }
      if (g.chance(.1)) g.addDust(dx, top, g.rnd(12, 24));
    }
    g.sound(Sfx.rumble, .3);
    return t < life;
  }
}

enum Dish { rice, egg, chicken, milk, soup, kimchi }

/// 포물선을 그리며 날아가 터지는 급식 메뉴.
class Lunch extends Entity {
  Lunch(this.dish, this.x0, this.y0, this.tx, this.ty) : x = x0, y = y0;
  static const double flight = .8;
  final Dish dish;
  final double x0, y0, tx, ty;
  double x, y, t = 0;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    final k = min(1.0, t / flight);
    x = x0 + (tx - x0) * k;
    y = y0 + (ty - y0) * k - sin(k * pi) * 260;
    if (k < 1) return true;
    const colors = {
      Dish.rice: 0xFFFFFDF4,
      Dish.egg: 0xFFFFD84D,
      Dish.chicken: 0xFFE08A3C,
      Dish.milk: 0xFFDDEBFF,
      Dish.soup: 0xFFE0A03C,
      Dish.kimchi: 0xFFE0402B,
    };
    g.explode(
      x,
      y,
      48 * g.reach(Tool.lunch),
      1.6 * min(5, g.stage.tough) * g.power(Tool.lunch),
      colors[dish]!,
    );
    return false;
  }
}

/// 크레인 줄에 매달려 날아와 누른 곳을 한 번 세게 치는 철거공.
class Wrecker extends Entity {
  Wrecker(this.tx, this.ty, this.dir);
  static const double radius = 30, cable = 460;
  static const double swing = .3, back = .5; // 날아오는 시간, 튕겨 돌아가는 시간
  final double tx, ty;
  final int dir; // 1이면 왼쪽에서 날아온다
  double t = 0;
  bool hit = false;

  /// 줄의 기울기. 누른 곳에서 0이 된다.
  double get angle {
    if (!hit) {
      final k = t / swing;
      return -dir * 1.25 * (1 - k * k);
    }
    final k = min(1.0, t / back);
    return -dir * .9 * sin(k * pi / 2);
  }

  double get x => tx + sin(angle) * cable;
  double get y => ty - cable + cos(angle) * cable;

  @override
  bool step(Engine g, double dt) {
    t += dt;
    if (hit) return t < back;
    if (t < swing) return true;
    hit = true;
    t = 0;
    final reach = g.reach(Tool.ball);
    final dmg = max(10, 1.5 * g.stage.tough) * g.power(Tool.ball);
    // 맞은 곳과 그 안쪽까지 움푹 파인다
    final n =
        g.blast(tx, ty, 58 * reach, dmg, push: 300, bx: dir * 260) +
        g.blast(tx + dir * 34, ty, 44 * reach, dmg, push: 200, bx: dir * 260);
    g.addShake(n > 0 ? 11 : 3);
    if (n > 0) {
      g.sound(Sfx.boom);
      g.entities.add(Boom(tx, ty, 46, 0xFFFFF1D2));
      if (g.chance(.5)) g.addText('쿵!', tx, ty - 60, 46, 0xFFFFFFFF);
      for (var i = 0; i < 4; i++) {
        g.addDust(tx + g.rnd(-40, 40), ty + g.rnd(-40, 40), g.rnd(20, 38));
      }
    }
    return true;
  }
}
