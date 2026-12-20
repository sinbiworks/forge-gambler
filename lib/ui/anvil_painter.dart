import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../logic/weapon.dart';
import 'forge_look.dart';
import 'palette.dart';
import 'weapon_sprites.dart';

/// 무기 단계에 따른 빛 색.
///
/// 기획안 아트 방향: +0~+3 무색, +4~+6 푸른 빛, +7~+9 보라 빛, +10 금빛 불꽃.
/// 빛이 없는 단계는 null.
Color? glowColorForLevel(int level) {
  if (level >= 10) return Palette.glowGold;
  if (level >= 7) return Palette.glowPurple;
  if (level >= 4) return Palette.glowBlue;
  return null;
}

/// 모루와 그 위에 놓인 무기를 코드로 그린다(외부 그림 파일 없음, 저작권 걱정 없음).
///
/// 그림은 "픽셀 지도" 방식이다. 아래 문자열의 글자 하나가 픽셀 하나이고,
/// 글자마다 정해진 색으로 네모를 칠한다. 이렇게 하면 그림을 고칠 때
/// 글자만 바꾸면 되고, 화면 크기가 달라도 칸 크기만 바꿔서 또렷하게 그릴 수 있다.
class AnvilPainter extends CustomPainter {
  AnvilPainter({
    required this.level,
    required this.hasWeapon,
    this.weapon = WeaponKind.sword,
    this.flash = 0,
    this.look = ForgeLook.plain,
  });

  /// 입힌 치장(16단계): 모루 색과 무기 외형 색. 확률과는 상관없다.
  final ForgeLook look;

  /// 무기 강화 단계. 모습 등급(녹슨 쇠 → 문양 강철 → 보석 장식 → 전설)과 빛 색을 정한다.
  final int level;

  /// 모루 위 무기 종류(검·망치·철퇴·도끼·방패).
  final WeaponKind weapon;

  /// false면 무기 대신 부서진 조각을 그린다.
  final bool hasWeapon;

  /// 0~1. 성공했을 때 잠깐 하얗게 번쩍이는 정도.
  final double flash;

  // 부서진 칼날 조각들 (모루 위에 흩어져 있음). [x, y, 가로, 세로] 픽셀 단위.
  static const List<List<int>> _shards = [
    [-6, -3, 3, 2],
    [-1, -5, 2, 3],
    [3, -2, 4, 2],
    [8, -4, 2, 2],
    [-10, -1, 2, 1],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    // 화면 크기에 맞춰 픽셀 한 칸의 크기를 정한다.
    // 세로로는 무기(가장 긴 검 26줄) + 모루(12줄), 가로로는 모루(뿔 포함 약 31칸)가 들어가야 한다.
    final fit = min(size.height / 40, size.width / 36);
    final px = fit.floorToDouble().clamp(2.0, 12.0);
    final centerX = size.width / 2;
    final anvilTop = size.height - px * 12;

    _paintAnvil(canvas, centerX, anvilTop, px);

    if (hasWeapon) {
      _paintWeapon(canvas, centerX, anvilTop, px);
    } else {
      _paintShards(canvas, centerX, anvilTop, px);
    }
  }

  void _paintAnvil(Canvas canvas, double cx, double top, double px) {
    final paint = Paint();
    // 모루는 [왼쪽 끝, 위, 너비, 높이]를 픽셀 칸 단위로 쌓아서 만든다.
    void block(double x, double y, double w, double h, Color c) {
      paint.color = c;
      canvas.drawRect(
        Rect.fromLTWH(cx + x * px, top + y * px, w * px, h * px),
        paint,
      );
    }

    // 치장 모루면 색만 바뀐다 [윗면 빛, 몸통, 그늘].
    final c = look.anvilColors;
    block(-14, 0, 26, 1, c[0]); // 윗면 빛 받는 줄
    block(-14, 1, 26, 3, c[1]); // 윗판
    block(-19, 1, 5, 2, c[1]); // 왼쪽 뿔
    block(-17, 3, 3, 1, c[1]);
    block(-7, 4, 14, 3, c[2]); // 허리
    block(-11, 7, 22, 2, c[1]); // 받침
    block(-12, 9, 24, 3, c[2]); // 바닥
  }

  void _paintWeapon(Canvas canvas, double cx, double anvilTop, double px) {
    final glow = glowColorForLevel(level);
    final tier = WeaponTier.forLevel(level);
    final map = WeaponSprites.mapFor(weapon, tier);
    // 무기 외형 치장이 있으면 손잡이·장식·보석 색만 바꿔 끼운다.
    final colors = look.skinColors(
      weapon,
      WeaponSprites.colorsFor(weapon, tier),
    );
    final width = map.first.length * px;
    final height = map.length * px;
    final left = cx - width / 2;
    final top = anvilTop - height + px; // 아래 끝이 모루 윗면에 살짝 걸치게

    // 단계별 빛: 무기 뒤에 흐릿한 빛 덩어리를 깐다.
    if (glow != null) {
      final glowPaint = Paint()
        ..color = glow.withValues(alpha: level >= 10 ? 0.55 : 0.35)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, px * 5);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, top + height * 0.4),
          width: width * 1.3,
          height: height * 0.9,
        ),
        glowPaint,
      );
    }

    final paint = Paint();
    for (var y = 0; y < map.length; y++) {
      final row = map[y];
      for (var x = 0; x < row.length; x++) {
        final color = colors[row[x]];
        if (color == null) continue; // '.'은 빈칸
        // 성공 순간에는 하얀색 쪽으로 잠깐 섞는다.
        paint.color = flash > 0
            ? Color.lerp(color, Colors.white, flash)!
            : color;
        canvas.drawRect(
          Rect.fromLTWH(left + x * px, top + y * px, px + 0.5, px + 0.5),
          paint,
        );
      }
    }
  }

  void _paintShards(Canvas canvas, double cx, double anvilTop, double px) {
    final paint = Paint()..color = const Color(0xFF9AA2B8);
    for (final s in _shards) {
      canvas.drawRect(
        Rect.fromLTWH(
          cx + s[0] * px,
          anvilTop + s[1] * px,
          s[2] * px,
          s[3] * px,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(AnvilPainter old) =>
      old.level != level ||
      old.hasWeapon != hasWeapon ||
      old.weapon != weapon ||
      old.flash != flash ||
      old.look != look;
}
