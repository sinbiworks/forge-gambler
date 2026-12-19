import 'package:material_ui/material_ui.dart';

import '../logic/charm.dart';
import 'palette.dart';

/// 등급별 테두리 색. 일반은 돌빛, 희귀는 푸른 빛, 에픽은 보랏빛, 전설은 금빛.
Color colorForRarity(CharmRarity rarity) => switch (rarity) {
  CharmRarity.common => Palette.textDim,
  CharmRarity.rare => Palette.glowBlue,
  CharmRarity.epic => Palette.glowPurple,
  CharmRarity.legendary => Palette.glowGold,
};

/// 부적 한 장을 작은 칸으로 그린다(이미지 파일 없이 코드로만).
///
/// 생김새: 누런 종이 부적 위에 등급 색 테두리, 위쪽에 붉은 띠, 가운데 큰 글자 하나(glyph).
/// [charm]이 null이면 빈 칸(+ 표시)이다.
class CharmBadge extends StatelessWidget {
  const CharmBadge({super.key, required this.charm, this.size = 52});

  final Charm? charm;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = charm;
    if (c == null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: Palette.stone, width: 2),
        ),
        alignment: Alignment.center,
        child: Text(
          '+',
          style: TextStyle(fontSize: size * 0.35, color: Palette.stoneLight),
        ),
      );
    }

    final rim = colorForRarity(c.rarity);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: rim, width: 2),
      ),
      padding: EdgeInsets.symmetric(horizontal: size * 0.16, vertical: 3),
      child: Container(
        // 종이 부적: 누런 종이, 위에 붉은 띠
        decoration: const BoxDecoration(color: Color(0xFFE9D9A6)),
        child: Column(
          children: [
            Container(height: size * 0.1, color: Palette.ember),
            Expanded(
              child: Center(
                child: Text(
                  c.glyph,
                  style: TextStyle(
                    fontSize: size * 0.34,
                    height: 1,
                    fontWeight: FontWeight.w900,
                    color: Palette.emberDark,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
