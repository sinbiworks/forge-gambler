// 망치질 타이밍 규칙 테스트. 화면 없이 판정, 게이지 속도, 연속 보너스를 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test`

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/hammer_timing.dart';

Duration ms(int v) => Duration(milliseconds: v);

void main() {
  group('판정 구역 (기획안 폭: 퍼펙트 6%, 좋음 15%, 보통 12%, 빗나감 20%)', () {
    const z = TimingZones.standard;

    test('구역 폭의 합은 100%이고 빗나감은 양 끝 20%씩', () {
      expect(z.miss, closeTo(0.20, 1e-9));
      expect(z.perfect + 2 * (z.good + z.normal + z.miss), closeTo(1, 1e-9));
    });

    test('가운데에서 바깥으로 퍼펙트 → 좋음 → 보통 → 빗나감', () {
      expect(z.gradeAt(0.5), TimingGrade.perfect);
      expect(z.gradeAt(0.47), TimingGrade.perfect); // 가운데 6%의 끝
      expect(z.gradeAt(0.46), TimingGrade.good);
      expect(z.gradeAt(0.32), TimingGrade.good); // 0.5-0.03-0.15
      expect(z.gradeAt(0.30), TimingGrade.normal);
      expect(z.gradeAt(0.20), TimingGrade.normal); // 0.5-0.03-0.15-0.12
      expect(z.gradeAt(0.19), TimingGrade.miss);
      expect(z.gradeAt(0.0), TimingGrade.miss);
      // 오른쪽도 똑같다.
      expect(z.gradeAt(0.53), TimingGrade.perfect);
      expect(z.gradeAt(0.75), TimingGrade.normal);
      expect(z.gradeAt(1.0), TimingGrade.miss);
    });

    test('판정 창 절반(왕실 주문 대비): 남는 폭이 모두 빗나감', () {
      final half = z.scaled(0.5);
      expect(half.perfect, closeTo(0.03, 1e-9));
      expect(half.miss, closeTo(0.35, 1e-9));
      expect(half.gradeAt(0.48), TimingGrade.good);
    });

    test('퍼펙트 폭 50% 넓히기(부적 대비): 좋음이 그만큼 줄고 합은 그대로', () {
      final wide = z.withPerfectScaled(1.5);
      expect(wide.perfect, closeTo(0.09, 1e-9));
      expect(wide.good, closeTo(0.135, 1e-9));
      expect(wide.miss, closeTo(0.20, 1e-9));
    });
  });

  group('게이지 움직임', () {
    test('왕복 시간: +4까지 1.2초, 한 단계마다 0.1초 빨라져 +8 이상 0.8초', () {
      expect(HammerTiming.periodFor(1), ms(1200));
      expect(HammerTiming.periodFor(4), ms(1200));
      expect(HammerTiming.periodFor(5), ms(1100));
      expect(HammerTiming.periodFor(7), ms(900));
      expect(HammerTiming.periodFor(8), ms(800));
      expect(HammerTiming.periodFor(10), ms(800));
    });

    test('왼쪽 끝에서 출발해 왕복의 4분의 1에 가운데, 절반에 오른쪽 끝', () {
      final p = ms(1200);
      expect(HammerTiming.positionAt(Duration.zero, p), 0);
      expect(HammerTiming.positionAt(ms(300), p), closeTo(0.5, 1e-9));
      expect(HammerTiming.positionAt(ms(600), p), closeTo(1, 1e-9));
      expect(HammerTiming.positionAt(ms(900), p), closeTo(0.5, 1e-9));
      expect(HammerTiming.positionAt(ms(1200), p), closeTo(0, 1e-9));
      // 여러 번 왕복해도 같은 리듬
      expect(HammerTiming.positionAt(ms(2700), p), closeTo(0.5, 1e-9));
    });
  });

  group('판정과 보정', () {
    test('가운데에서 누르면 퍼펙트 +8%p, 끝에서 누르면 빗나감 -3%p', () {
      final t = HammerTiming();
      final perfect = t.judge(ms(300), ms(1200));
      expect(perfect.grade, TimingGrade.perfect);
      expect(perfect.bonus, 8);
      expect(perfect.label, '퍼펙트 +8%p');

      final miss = t.judge(ms(10), ms(1200));
      expect(miss.grade, TimingGrade.miss);
      expect(miss.bonus, -3);
      expect(miss.label, '빗나감 -3%p');
    });

    test('좋음 +4%p, 보통 0%p', () {
      final t = HammerTiming();
      // 위치 0.4 = 왕복 1.2초 중 0.24초
      expect(t.judge(ms(240), ms(1200)).bonus, 4);
      // 위치 0.25 = 0.15초
      final normal = t.judge(ms(150), ms(1200));
      expect(normal.grade, TimingGrade.normal);
      expect(normal.bonus, 0);
    });

    test('퍼펙트가 이어지면 +1%p씩 더해 최대 +4%p, 즉 최대 보정 12%p', () {
      final t = HammerTiming();
      final bonuses = [
        for (var i = 0; i < 7; i++) t.judge(ms(300), ms(1200)).bonus,
      ];
      expect(bonuses, [8, 9, 10, 11, 12, 12, 12]);
      expect(t.perfectStreak, 7);
    });

    test('퍼펙트가 아니면 연속 보너스가 초기화된다', () {
      final t = HammerTiming();
      t.judge(ms(300), ms(1200));
      t.judge(ms(300), ms(1200));
      expect(t.nextComboBonus, 2);
      t.judge(ms(240), ms(1200)); // 좋음
      expect(t.perfectStreak, 0);
      expect(t.judge(ms(300), ms(1200)).bonus, 8);
    });

    test('입력 지연 보정: 늦게 반응하는 폰은 그만큼 앞당겨 판정하고, ±80ms를 넘지 않는다', () {
      // 0.38초에 눌렀지만 80ms 늦게 들어온 것이라면 실제로는 0.3초(가운데)
      final t = HammerTiming(inputOffsetMs: 80);
      expect(t.judge(ms(380), ms(1200)).grade, TimingGrade.perfect);

      t.inputOffsetMs = 500;
      expect(t.inputOffsetMs, 80);
      t.inputOffsetMs = -500;
      expect(t.inputOffsetMs, -80);
    });

    test('자동 망치는 언제 눌러도 보통 판정(0%p)이고 표시가 붙는다', () {
      final t = HammerTiming(autoHammer: true);
      final r = t.judge(ms(300), ms(1200));
      expect(r.grade, TimingGrade.normal);
      expect(r.bonus, 0);
      expect(r.auto, isTrue);
      expect(t.perfectStreak, 0);
    });
  });
}
