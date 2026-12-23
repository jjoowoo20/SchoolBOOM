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
    g.explode(x, y, 88 * g.reach(Tool.bomb), 11 * g.power(Tool.bomb));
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
    g.explode(x, y, 36 * g.reach(Tool.chalk), 7 * g.power(Tool.chalk), color);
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
