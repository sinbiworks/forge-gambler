import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../logic/charm.dart';
import 'charm_sprites.dart';
import 'palette.dart';

/// 등급별 테두리 색. 일반은 돌빛, 희귀는 푸른 빛, 에픽은 보랏빛, 전설은 금빛.
Color colorForRarity(CharmRarity rarity) => switch (rarity) {
  CharmRarity.common => Palette.textDim,
  CharmRarity.rare => Palette.glowBlue,
  CharmRarity.epic => Palette.glowPurple,
  CharmRarity.legendary => Palette.glowGold,
};

/// 부적 한 장을 작은 칸으로 그린다(이미지 파일 없이 코드로만, 10-2단계).
///
/// 가운데에는 부적 이름에 맞는 16×16 픽셀 그림([CharmSprites])을 크게 그리고,
/// 등급은 테두리와 바탕으로 보여 준다(docs/CHARMS.md 6절):
///   - 일반: 돌빛 테두리, 어두운 남색 바탕
///   - 희귀: 푸른 테두리, 바탕에 옅은 푸른 빛
///   - 에픽: 보랏빛 두 겹 테두리, 옅은 보랏빛, 위쪽 두 모서리에 작은 보석
///   - 전설: 금 두 겹 테두리, 네 모서리 금장식, 천천히 지나가는 반짝임
/// 등급이 오를수록 꾸밈이 하나씩 늘어서(빛 → 장식 → 반짝임) 색을 잘 못 가려도 등급을 알 수 있다.
///
/// 그림 지도가 없는 부적은 예전처럼 종이 부적 + 글자 하나로 그린다.
/// [charm]이 null이면 빈 칸(+ 표시)이다.
class CharmBadge extends StatelessWidget {
  const CharmBadge({super.key, required this.charm, this.size = 52});

  /// 전설 부적의 반짝임을 움직일지. 화면 테스트처럼 움직임을 멈춰야 할 때 false로 둔다.
  /// (기기 설정의 '애니메이션 줄이기'가 켜져 있어도 멈춘다.)
  static bool shimmer = true;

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
    final map = CharmSprites.mapFor(c.id);
    final doubleRim =
        c.rarity == CharmRarity.epic || c.rarity == CharmRarity.legendary;

    // 바깥 테두리 → (에픽·전설은) 안쪽 가는 테두리 → 바탕 → 그림 순서로 겹친다.
    Widget body = Container(
      decoration: BoxDecoration(gradient: _backgroundFor(c.rarity)),
      child: map == null
          ? _PaperGlyph(glyph: c.glyph, size: size)
          : Padding(
              padding: EdgeInsets.all(size * 0.05),
              child: CustomPaint(
                painter: CharmSpritePainter(map),
                size: Size.infinite,
              ),
            ),
    );
    if (doubleRim) {
      body = Container(
        padding: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: Palette.nightDeep,
          border: Border.all(color: rim.withValues(alpha: 0.7), width: 1),
        ),
        child: body,
      );
    }

    return Semantics(
      label: '${c.name} (${c.rarity.label}${c.empowered ? ', 강화' : ''})',
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: rim, width: 2),
        ),
        padding: EdgeInsets.all(doubleRim ? 1 : 0),
        child: Stack(
          fit: StackFit.expand,
          children: [
            body,
            if (c.rarity == CharmRarity.legendary) const _Shimmer(),
            if (c.rarity == CharmRarity.epic) ..._corners(rim, bottom: false),
            if (c.rarity == CharmRarity.legendary)
              ..._corners(rim, bottom: true),
            // 떠돌이 상인에게 강화받은 부적: 아래 가운데에 금빛 '+' 표시.
            if (c.empowered) _EmpoweredMark(size: size),
          ],
        ),
      ),
    );
  }

  /// 등급별 바탕: 가운데가 조금 밝은 둥근 빛. 어두운 그림(숯, 검은 고양이)도 보이게 한다.
  static Gradient _backgroundFor(CharmRarity rarity) {
    final center = switch (rarity) {
      CharmRarity.common => Palette.nightLight,
      CharmRarity.rare => const Color(0xFF2F5A9C),
      CharmRarity.epic => const Color(0xFF55358F),
      CharmRarity.legendary => const Color(0xFF7D5E12),
    };
    return RadialGradient(radius: 0.75, colors: [center, Palette.night]);
  }

  /// 모서리 장식: 위 두 모서리(에픽 보석), [bottom]이면 아래 두 모서리까지(전설 금장식).
  List<Widget> _corners(Color color, {required bool bottom}) {
    final dot = math.max(3.0, size * 0.1);
    Widget piece(Alignment a) => Align(
      alignment: a,
      child: Container(
        width: dot,
        height: dot,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: Palette.text, width: 0.8),
        ),
      ),
    );
    return [
      piece(Alignment.topLeft),
      piece(Alignment.topRight),
      if (bottom) piece(Alignment.bottomLeft),
      if (bottom) piece(Alignment.bottomRight),
    ];
  }
}

/// 그림 지도가 없는 부적: 누런 종이 부적 위에 붉은 띠, 가운데 큰 글자 하나(9단계 모습).
class _PaperGlyph extends StatelessWidget {
  const _PaperGlyph({required this.glyph, required this.size});

  final String glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: size * 0.14, vertical: 2),
      child: Container(
        decoration: const BoxDecoration(color: Color(0xFFE9D9A6)),
        child: Column(
          children: [
            Container(height: size * 0.1, color: Palette.ember),
            Expanded(
              child: Center(
                child: Text(
                  glyph,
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

/// 전설 부적의 반짝임: 비스듬한 밝은 띠가 3초에 한 번 천천히 지나간다.
class _Shimmer extends StatefulWidget {
  const _Shimmer();

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still =
        !CharmBadge.shimmer ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (still) {
      _c.stop();
      _c.value = 0.3; // 멈출 때는 띠를 왼쪽 위에 두어 그림을 가리지 않게 한다.
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          // 띠가 왼쪽 위 바깥에서 오른쪽 아래 바깥까지 지나간다(t: -0.2 → 1.2).
          final t = -0.2 + 1.4 * _c.value;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                stops: [
                  (t - 0.1).clamp(0.0, 1.0),
                  t.clamp(0.0, 1.0),
                  (t + 0.1).clamp(0.0, 1.0),
                ],
                colors: const [
                  Color(0x00FFFFFF),
                  Color(0x33FFF4C0),
                  Color(0x00FFFFFF),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 강화한 부적 표시: 칸 아래 가운데의 작은 금빛 '+' 딱지(이미지 없이 코드로 그린다).
class _EmpoweredMark extends StatelessWidget {
  const _EmpoweredMark({required this.size});

  /// 부적 칸 크기. 딱지 크기를 이에 맞춘다.
  final double size;

  @override
  Widget build(BuildContext context) {
    final side = math.max(10.0, size * 0.3);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        key: const ValueKey('charm-empowered-mark'),
        width: side,
        height: side,
        decoration: BoxDecoration(
          color: Palette.nightDeep,
          border: Border.all(color: Palette.glowGold, width: 1.2),
        ),
        alignment: Alignment.center,
        child: Text(
          '+',
          style: TextStyle(
            fontSize: side * 0.8,
            height: 1,
            fontWeight: FontWeight.w900,
            color: Palette.glowGold,
          ),
        ),
      ),
    );
  }
}
