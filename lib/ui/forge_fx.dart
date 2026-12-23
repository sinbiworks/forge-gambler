// 망치질 파티클 연출(22단계): 불꽃, 성공 빛가루, 파괴 조각, 납품 금화.
//
// 기획안: "탭할 때마다 불꽃 파티클과 짧은 화면 흔들림. 퍼펙트는 히트스톱과 화이트 플래시.
// 파괴는 무기가 조각나며 흩어지는 연출."
//
// 만드는 방법(가볍게):
// - 알갱이 하나는 '처음 자리·속도·중력·수명'만 들고 있다. 지금 자리는 지난 시간으로
//   바로 계산한다(자리 = 처음 + 속도 × 시간 + ½ × 중력 × 시간²). 그래서 매 프레임
//   알갱이를 하나하나 옮기는 일이 없고, 같은 시각이면 언제 그려도 같은 그림이 나온다.
// - 한꺼번에 떠 있는 알갱이 수를 [ForgeFx.maxParticles]로 막아 저사양 폰에서도 버벅이지 않게 한다.
// - 그림은 모두 네모 칸(픽셀 느낌)으로 코드로 그린다. 그림 파일이 없어 저작권 걱정이 없다.
// - 순수 계산 부분([ForgeFx])은 화면 없이 테스트할 수 있다.

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/hammer_timing.dart';
import 'palette.dart';

/// 연출 종류.
enum FxKind {
  /// 망치가 닿을 때 튀는 불꽃(판정이 좋을수록 많이).
  sparks,

  /// 강화 성공: 위로 떠오르는 빛가루(단계 빛 색).
  success,

  /// 파괴: 무기가 조각나 사방으로 흩어지며 떨어진다(1.2초).
  destroy,

  /// 납품: 금화가 위로 튀어 오른다.
  coins,
}

/// 알갱이 하나. 자리와 크기는 그림 칸의 짧은 변을 1로 본 비율이다(화면 크기와 상관없이 같은 모양).
class FxParticle {
  const FxParticle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.gravity,
    required this.size,
    required this.life,
    required this.color,
    this.spin = 0,
  });

  /// 처음 자리(비율, 0~1).
  final double x;
  final double y;

  /// 1초에 움직이는 거리(비율).
  final double vx;
  final double vy;

  /// 아래로 당기는 힘(비율/초²). 불꽃·조각은 떨어지고, 빛가루는 음수라 떠오른다.
  final double gravity;

  /// 한 변 크기(비율).
  final double size;

  /// 사는 시간(초). 끝으로 갈수록 흐려진다.
  final double life;

  final Color color;

  /// 1초에 도는 각도(라디안). 파괴 조각만 돈다.
  final double spin;

  /// [t]초 뒤 자리.
  Offset positionAt(double t) =>
      Offset(x + vx * t, y + vy * t + 0.5 * gravity * t * t);

  /// [t]초 뒤 진하기(1 → 0). 수명이 지나면 0.
  double alphaAt(double t) {
    if (t >= life) return 0;
    final left = 1 - t / life;
    return left < 0.4 ? left / 0.4 : 1; // 마지막 40%만 흐려진다
  }
}

/// 한 번 터진 연출(알갱이 묶음과 터진 시각).
class FxBurst {
  FxBurst(this.kind, this.startedAt, this.particles);

  final FxKind kind;

  /// 터진 시각(초, [ForgeFx]의 시계 기준).
  final double startedAt;
  final List<FxParticle> particles;

  /// 가장 오래 사는 알갱이가 사라지는 시각.
  double get endsAt =>
      startedAt + particles.fold<double>(0, (m, p) => max(m, p.life));
}

/// 떠 있는 연출들을 들고 있다. 화면은 [spawn]으로 터뜨리고 [ForgeFxPainter]로 그린다.
class ForgeFx {
  ForgeFx({Random? random}) : _random = random ?? Random();

  final Random _random;
  final List<FxBurst> _bursts = [];

  /// 한꺼번에 떠 있는 알갱이 최대 수(저사양 기기 보호).
  static const int maxParticles = 90;

  List<FxBurst> get bursts => List.unmodifiable(_bursts);
  bool get isEmpty => _bursts.isEmpty;
  int get particleCount => _bursts.fold(0, (n, b) => n + b.particles.length);

  /// 판정마다 불꽃 수. 빗나감은 불꽃이 없다(기획안: 헛도는 소리, 불꽃 없음).
  static int sparkCount(TimingGrade grade) => switch (grade) {
    TimingGrade.perfect => 22,
    TimingGrade.good => 14,
    TimingGrade.normal => 8,
    TimingGrade.miss => 0,
  };

  /// 모루 윗면(망치가 닿는 자리)과 무기 한가운데(비율).
  static const Offset anvilTop = Offset(0.5, 0.68);
  static const Offset weaponCenter = Offset(0.5, 0.42);

  /// [kind] 연출을 [now]초에 터뜨린다. [origin]은 터지는 자리(비율).
  /// [count]는 알갱이 수(sparks에서 판정별 수를 넘긴다), [colors]는 쓸 색들.
  void spawn(
    FxKind kind, {
    required double now,
    Offset origin = anvilTop,
    int? count,
    List<Color>? colors,
  }) {
    prune(now);
    final n = min(count ?? _defaultCount(kind), maxParticles - particleCount);
    if (n <= 0) return;
    final palette = colors ?? _defaultColors(kind);
    final list = [for (var i = 0; i < n; i++) _make(kind, origin, palette)];
    _bursts.add(FxBurst(kind, now, list));
  }

  /// 다 사라진 연출을 버린다.
  void prune(double now) => _bursts.removeWhere((b) => b.endsAt <= now);

  void clear() => _bursts.clear();

  static int _defaultCount(FxKind kind) => switch (kind) {
    FxKind.sparks => 10,
    FxKind.success => 16,
    FxKind.destroy => 26,
    FxKind.coins => 12,
  };

  static List<Color> _defaultColors(FxKind kind) => switch (kind) {
    FxKind.sparks => const [Palette.spark, Palette.forgeLight, Palette.forge],
    FxKind.success => const [Palette.glowGold, Palette.spark],
    FxKind.destroy => const [Palette.ironLight, Palette.keep, Palette.iron],
    FxKind.coins => const [Palette.glowGold, Palette.forgeLight],
  };

  double _between(double a, double b) => a + _random.nextDouble() * (b - a);

  FxParticle _make(FxKind kind, Offset o, List<Color> colors) {
    final color = colors[_random.nextInt(colors.length)];
    switch (kind) {
      case FxKind.sparks:
        // 모루 윗면에서 위쪽 반원으로 튀었다가 떨어진다.
        final a = _between(pi * 1.05, pi * 1.95);
        final speed = _between(0.35, 0.8);
        return FxParticle(
          x: o.dx,
          y: o.dy,
          vx: cos(a) * speed,
          vy: sin(a) * speed,
          gravity: 1.6,
          size: _between(0.008, 0.016),
          life: _between(0.25, 0.5),
          color: color,
        );
      case FxKind.success:
        // 무기 둘레에서 천천히 떠오르는 빛가루.
        return FxParticle(
          x: o.dx + _between(-0.18, 0.18),
          y: o.dy + _between(-0.1, 0.15),
          vx: _between(-0.05, 0.05),
          vy: _between(-0.25, -0.1),
          gravity: -0.1,
          size: _between(0.01, 0.02),
          life: _between(0.5, 0.8),
          color: color,
        );
      case FxKind.destroy:
        // 사방으로 흩어진 쇳조각이 돌면서 떨어진다(1.2초 슬로우 연출과 맞춤).
        final a = _between(0, pi * 2);
        final speed = _between(0.2, 0.65);
        return FxParticle(
          x: o.dx + _between(-0.05, 0.05),
          y: o.dy + _between(-0.12, 0.05),
          vx: cos(a) * speed,
          vy: sin(a) * speed - 0.25,
          gravity: 1.1,
          size: _between(0.014, 0.034),
          life: _between(0.8, 1.2),
          color: color,
          spin: _between(-9, 9),
        );
      case FxKind.coins:
        final a = _between(pi * 1.25, pi * 1.75);
        final speed = _between(0.5, 0.85);
        return FxParticle(
          x: o.dx,
          y: o.dy,
          vx: cos(a) * speed,
          vy: sin(a) * speed,
          gravity: 1.8,
          size: _between(0.018, 0.026),
          life: _between(0.5, 0.75),
          color: color,
          spin: _between(-4, 4),
        );
    }
  }
}

/// [fx]의 알갱이를 [now]초 시각으로 그린다. [time]이 바뀔 때마다 다시 그린다.
class ForgeFxPainter extends CustomPainter {
  ForgeFxPainter(this.fx, this.time) : super(repaint: time);

  final ForgeFx fx;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final now = time.value;
    final unit = size.shortestSide;
    // 비율 자리를 실제 자리로: 아래쪽에 붙인 정사각형(짧은 변 크기) 기준으로 맞춘다.
    // 모루 그림(AnvilPainter)도 아래에 붙어 그려지기 때문에 모루 윗면 자리가 늘 비슷하다.
    final left = (size.width - unit) / 2;
    final top = size.height - unit;
    final paint = Paint()..isAntiAlias = false;
    for (final b in fx.bursts) {
      final t = now - b.startedAt;
      if (t < 0) continue;
      for (final p in b.particles) {
        final alpha = p.alphaAt(t);
        if (alpha <= 0) continue;
        final pos = p.positionAt(t);
        final s = p.size * unit;
        paint.color = p.color.withValues(alpha: alpha);
        final center = Offset(left + pos.dx * unit, top + pos.dy * unit);
        if (p.spin == 0) {
          canvas.drawRect(
            Rect.fromCenter(center: center, width: s, height: s),
            paint,
          );
        } else {
          canvas.save();
          canvas.translate(center.dx, center.dy);
          canvas.rotate(p.spin * t);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: s, height: s * 0.6),
            paint,
          );
          canvas.restore();
        }
      }
    }
  }

  @override
  bool shouldRepaint(ForgeFxPainter old) => old.fx != fx;
}

/// +7 이상 긴장 연출(22단계): 화면 가장자리가 붉게 물든다.
/// [pulse]는 0~1, 심장 박동에 맞춰 잠깐 진해진다.
class TensionVignette extends StatelessWidget {
  const TensionVignette({super.key, required this.pulse});

  final double pulse;

  @override
  Widget build(BuildContext context) {
    final strength = 0.28 + 0.22 * pulse;
    return IgnorePointer(
      child: Container(
        key: const ValueKey('tension-vignette'),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 0.95,
            colors: [
              Colors.transparent,
              Colors.transparent,
              Palette.destroy.withValues(alpha: strength),
            ],
            stops: const [0, 0.62, 1],
          ),
        ),
      ),
    );
  }
}
