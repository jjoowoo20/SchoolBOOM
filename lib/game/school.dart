import 'dart:math';

import 'config.dart';

/// 부술 수 있는 한 칸. 그림은 처음 자리(sx, sy)에서 잘라 쓴다.
class Cell {
  Cell(this.mat, this.color, this.sx, this.sy, double tough)
    : hp = mat.hp * tough;
  final Mat mat;
  final int color;
  final int sx, sy;
  double hp;
  bool cracked = false;
  bool repaired = false; // 수리 로봇이 고친 칸. 다시 부숴도 점수는 없다
  int room = -1;
  int block = 0; // 몇 번째 건물의 칸인지
  int x = 0, y = 0; // 덩어리로 떨어질 때 떼어진 자리
}

class Room {
  Room(this.kind);
  final RoomKind kind;
  int hits = 0;
  bool done = false;
}

/// 창문 하나의 모양. 격자와 그림이 같은 정보를 쓰도록 따로 뽑아둔다.
class WindowSpec {
  const WindowSpec(this.x, this.y, this.pane, this.curtains, this.room);
  final int x, y, pane;
  final List<double> curtains; // 유리 3장의 커튼 길이(0이면 없음)
  final RoomKind? room;
}

class School {
  School._(this.stage, this.grid, this.rooms, this.windows)
    : total = grid.where((c) => c != null).length;

  final Stage stage;
  final List<Cell?> grid;
  final List<Room> rooms;
  final List<WindowSpec> windows;
  final int total;

  factory School.build(Stage st) {
    final grid = List<Cell?>.filled(cols * rows, null);
    final roomList = <Room>[];
    final windows = <WindowSpec>[];
    final rng = Random(st.name.length * 31 + st.left); // 학교마다 늘 같은 모습
    final night = st.theme == SkyTheme.night;

    var block = 0;
    void put(int x, int y, Mat m, int color) {
      if (x < 0 || y < 0 || x >= cols || y >= rows) return;
      grid[y * cols + x] = Cell(m, color, x, y, st.tough)..block = block;
    }

    if (st.picture case final p?) {
      for (var i = 0; i < p.colors.length; i++) {
        if (p.colors[i] == 0) continue;
        put(st.left + i % p.w, rows - p.h + i ~/ p.w, Mat.wall, p.colors[i]);
      }
    }
    for (final (bi, b) in st.blocks.indexed) {
      block = bi;
      final top = rows - b.floors * floorH;
      for (var y = top; y < rows; y++) {
        for (var x = b.x; x < b.x + b.w; x++) {
          put(x, y, Mat.wall, b.wall);
        }
      }
      for (var x = b.x; x < b.x + b.w; x++) {
        put(x, top - 1, Mat.roof, b.trim);
      }
      for (var f = 0; f < b.floors; f++) {
        final y0 = rows - (f + 1) * floorH;
        if (!b.gym || f < b.floors - 1) {
          for (var x = b.x; x < b.x + b.w; x++) {
            put(x, y0, Mat.conc, 0xFFB8B1A3);
          }
        }
        if (b.main && f == 0) continue; // 1층 가운데는 현관
        final bays = (b.w - 1) ~/ 8, pad = (b.w - bays * 8 + 1) ~/ 2;
        for (var k = 0; k < bays; k++) {
          final wx = b.x + pad + k * 8;
          RoomKind? kind;
          for (final r in st.rooms) {
            if (r.block == bi && r.floor == f && r.bay == k) kind = r.kind;
          }
          final lit = rng.nextDouble() < .55;
          final pane = switch (kind) {
            RoomKind.science => 0xFF8CF06A,
            RoomKind.staff => 0xFFFFCF5C,
            null => !night ? 0xFF9FD6EA : (lit ? 0xFFFFE39A : 0xFF3A5470),
          };
          for (var y = y0 + 2; y < y0 + 5; y++) {
            for (var x = wx; x < wx + 7; x++) {
              put(x, y, Mat.glass, pane);
            }
          }
          windows.add(
            WindowSpec(wx, y0 + 2, pane, [
              for (var i = 0; i < 3; i++)
                kind == null && rng.nextDouble() < .3
                    ? 7 + rng.nextDouble() * 11
                    : 0,
            ], kind),
          );
          if (kind != null) {
            final id = roomList.length;
            roomList.add(Room(kind));
            for (var y = y0 + 1; y < y0 + floorH; y++) {
              for (var x = wx; x < wx + 7; x++) {
                grid[y * cols + x]?.room = id;
              }
            }
          }
        }
      }
      for (final x in [b.x, b.x + b.w - 1]) {
        for (var y = top; y < rows; y++) {
          put(x, y, Mat.conc, b.trim);
        }
      }
      if (b.gym) {
        final r = b.w / 2;
        for (var y = top - 6; y < top; y++) {
          for (var x = b.x; x < b.x + b.w; x++) {
            // 곡선이 조금이라도 걸치는 칸은 넣어야 가장자리가 깎이지 않는다
            final dx = ((x + .5 - b.x - r).abs() - .5) / r;
            final dy = (top - y - 1) / 6;
            if (dx * dx + dy * dy < 1) {
              put(x, y, Mat.roof, b.trim);
            } else {
              grid[y * cols + x] = null;
            }
          }
        }
      }
      if (b.main) {
        const h = 5; // 시계탑 삼각 지붕
        for (var i = 0; i < h; i++) {
          final half = (i + 1) / h * b.w / 2;
          for (var x = b.x; x < b.x + b.w; x++) {
            if ((x + .5 - b.x - b.w / 2).abs() - .5 < half) {
              put(x, top - 1 - h + i, Mat.roof, b.trim);
            }
          }
        }
        final dx = b.x + (b.w - 7) ~/ 2;
        for (var y = rows - 4; y < rows; y++) {
          for (var x = dx; x < dx + 7; x++) {
            put(x, y, Mat.glass, 0xFF9FD6EA);
          }
        }
      }
    }
    return School._(st, grid, roomList, windows);
  }
}
