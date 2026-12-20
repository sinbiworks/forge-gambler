// 치장(16단계)을 화면에 입히는 곳. 확률과 규칙에는 아무 영향이 없다.
//
// [ForgeLook]은 "지금 입힌 치장"을 그림 코드가 바로 쓸 색으로 풀어 둔 것이다.
// - 망치 → 망치 버튼 색, 모루 → 모루 색, 무기 외형 → 무기 손잡이·장식·보석 색,
//   간판 → [SignBanner], 벽 장식 → [WallDecorPainter]가 영업 화면 배경에 그린다.
// 치장 상점의 "입혀 보기"는 [ForgeLook.withPreview]로 하나만 바꿔 끼워 그린다.
// 모든 그림은 코드로 그린다(외부 그림 파일 없음).

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:material_ui/material_ui.dart';

import '../logic/weapon.dart';
import '../meta/cosmetics.dart';
import '../meta/profile.dart';
import 'palette.dart';

class ForgeLook {
  const ForgeLook({
    this.hammer,
    this.anvil,
    this.sign,
    this.wall,
    this.skins = const {},
  });

  /// 기본 모습(치장 없음).
  static const ForgeLook plain = ForgeLook();

  final Cosmetic? hammer;
  final Cosmetic? anvil;
  final Cosmetic? sign;
  final Cosmetic? wall;

  /// 무기 종류 → 입힌 외형.
  final Map<WeaponKind, Cosmetic> skins;

  /// 프로필에 입힌 치장으로 만든다.
  factory ForgeLook.of(Profile profile) => ForgeLook(
    hammer: profile.equipped(CosmeticKind.hammer),
    anvil: profile.equipped(CosmeticKind.anvil),
    sign: profile.equipped(CosmeticKind.sign),
    wall: profile.equipped(CosmeticKind.wall),
    skins: {
      for (final id in profile.equippedSkins)
        if (Cosmetics.byId(id) case final Cosmetic c when c.weapon != null)
          c.weapon!: c,
    },
  );

  /// [c] 하나만 바꿔 입힌 모습(치장 상점 입혀 보기).
  ForgeLook withPreview(Cosmetic c) => switch (c.kind) {
    CosmeticKind.hammer => _copy(hammer: c),
    CosmeticKind.anvil => _copy(anvil: c),
    CosmeticKind.sign => _copy(sign: c),
    CosmeticKind.wall => _copy(wall: c),
    CosmeticKind.weaponSkin => _copy(skins: {...skins, c.weapon!: c}),
  };

  ForgeLook _copy({
    Cosmetic? hammer,
    Cosmetic? anvil,
    Cosmetic? sign,
    Cosmetic? wall,
    Map<WeaponKind, Cosmetic>? skins,
  }) => ForgeLook(
    hammer: hammer ?? this.hammer,
    anvil: anvil ?? this.anvil,
    sign: sign ?? this.sign,
    wall: wall ?? this.wall,
    skins: skins ?? this.skins,
  );

  // ── 그림 코드가 쓰는 색 ──

  /// 망치 버튼 [버튼, 눌림, 그림자].
  List<Color> get hammerColors =>
      hammer?.colors ?? const [Palette.forge, Palette.ember, Palette.emberDark];

  /// 모루 [윗면 빛, 몸통, 그늘].
  List<Color> get anvilColors =>
      anvil?.colors ??
      const [Palette.ironLight, Palette.iron, Palette.stoneDark];

  /// 무기 색 표([WeaponSprites.colorsFor])에 외형 색을 덮어쓴다.
  Map<String, Color> skinColors(WeaponKind kind, Map<String, Color> base) {
    final skin = skins[kind];
    if (skin == null) return base;
    final c = skin.colors;
    return {...base, 'H': c[0], 'h': c[1], 'G': c[2], 'J': c[3]};
  }

  @override
  bool operator ==(Object other) =>
      other is ForgeLook &&
      other.hammer == hammer &&
      other.anvil == anvil &&
      other.sign == sign &&
      other.wall == wall &&
      mapEquals(other.skins, skins);

  @override
  int get hashCode => Object.hash(hammer, anvil, sign, wall, skins.length);
}

/// 대장간 간판. 홈과 영업 화면 위에 걸린다.
class SignBanner extends StatelessWidget {
  const SignBanner({super.key, required this.look, this.height = 26});

  final ForgeLook look;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c =
        look.sign?.colors ??
        const [Color(0xFF6B4A2E), Color(0xFF3E2A18), Palette.text];
    return Container(
      key: const ValueKey('sign-banner'),
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c[0],
        border: Border.all(color: c[1], width: 3),
      ),
      alignment: Alignment.center,
      child: Text(
        '도박사의 대장간',
        style: TextStyle(
          fontSize: height * 0.5,
          fontWeight: FontWeight.w700,
          color: c[2],
          letterSpacing: 2,
        ),
      ),
    );
  }
}

/// 벽 장식 픽셀 지도. 글자 1·2·3은 치장 색 [밝음, 어둠, 강조], '.'은 빈칸.
const Map<WallPattern, List<String>> wallMaps = {
  WallPattern.crossedSwords: [
    '1.........1',
    '.1.......1.',
    '..1.....1..',
    '...1...1...',
    '....1.1....',
    '.....2.....',
    '....3.3....',
    '...3...3...',
    '..2.....2..',
  ],
  WallPattern.crest: [
    '22222222',
    '21113112',
    '21113112',
    '23333332',
    '21113112',
    '.211311.',
    '..2112..',
    '...22...',
  ],
  WallPattern.potionShelf: [
    '.2...3...2.',
    '.2..333..2.',
    '222.333.222',
    '222.333.222',
    '111111111111',
    '1..........1',
  ],
  WallPattern.royalBanner: [
    '3333333',
    '1111111',
    '1133311',
    '1131311',
    '1133311',
    '1111111',
    '1121211',
    '12...21',
    '2.....2',
  ],
};

/// 영업 화면 배경 위쪽 양옆에 벽 장식을 그린다(모루와 겹치지 않게 위쪽에만).
class WallDecorPainter extends CustomPainter {
  WallDecorPainter(this.wall);

  final Cosmetic? wall;

  @override
  void paint(Canvas canvas, Size size) {
    final w = wall;
    final pattern = w?.wallPattern;
    if (w == null || pattern == null) return;
    final map = wallMaps[pattern]!;
    final px = (size.width / 60).floorToDouble().clamp(2.0, 6.0);
    final paint = Paint();
    void draw(double left) {
      for (var y = 0; y < map.length; y++) {
        final row = map[y];
        for (var x = 0; x < row.length; x++) {
          final ch = row[x];
          if (ch == '.') continue;
          paint.color = w.colors[int.parse(ch) - 1].withValues(alpha: 0.55);
          canvas.drawRect(
            Rect.fromLTWH(left + x * px, px * 2 + y * px, px, px),
            paint,
          );
        }
      }
    }

    final width = map.first.length * px;
    draw(px * 2); // 왼쪽 벽
    draw(size.width - width - px * 2); // 오른쪽 벽
  }

  @override
  bool shouldRepaint(WallDecorPainter old) => old.wall != wall;
}
