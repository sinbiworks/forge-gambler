// 영업 화면 상태(ForgeSession) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/hammer_timing.dart';

EnhanceTable loadRealTable() => EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// 정해 둔 순서대로 0~99 굴림 값을 내놓는 가짜 난수 생성기.
/// 굴림이 성공 확률보다 작으면 성공, 그다음 유지, 하락, 파괴 순서다.
class FixedRandom implements Random {
  FixedRandom(this.values);
  final List<int> values;
  var _i = 0;

  @override
  int nextInt(int max) => values[_i++ % values.length];

  @override
  bool nextBool() => nextInt(2) == 1;

  @override
  double nextDouble() => nextInt(100) / 100;
}

ForgeSession sessionWith(List<int> rolls, {int startGold = 100}) =>
    ForgeSession(
      EnhanceEngine(loadRealTable(), random: FixedRandom(rolls)),
      startGold: startGold,
    );

void main() {
  test('처음에는 골드 100, +0 무기 하나로 시작해 바로 두드릴 수 있다', () {
    final s = sessionWith([0]);
    expect(s.gold, ForgeSession.defaultStartGold);
    expect(s.level, 0);
    expect(s.hasWeapon, isTrue);
    expect(s.canHammer, isTrue);
    expect(s.nextCost, 2);
    expect(s.nextOdds, loadRealTable().stepAt(0).odds);
    expect(s.lastResult, isNull);
  });

  test('성공하면 시도 비용을 내고 한 단계 오른다', () {
    final s = sessionWith([0]);
    final r = s.hammer()!;
    expect(r.outcome, EnhanceOutcome.success);
    expect(s.level, 1);
    expect(s.gold, 98);
    expect(s.hammerCount, 1);
    expect(s.bestLevel, 1);
    expect(s.lastResult, same(r));
  });

  test('유지면 비용만 내고 단계는 그대로, 열기 게이지가 한 칸 찬다', () {
    final s = sessionWith([99]); // +0: 성공 95, 유지 5 → 99는 유지
    s.hammer();
    expect(s.lastResult!.outcome, EnhanceOutcome.keep);
    expect(s.level, 0);
    expect(s.gold, 98);
    expect(s.heat, 1);
  });

  test('파괴되면 무기가 사라지고, 새 무기를 받을 때까지 두드릴 수 없다', () {
    // +0~+4까지 다섯 번 성공(비용 2+2+3+4+5=16), +5에서 99는 파괴(5%)
    final s = sessionWith([0, 0, 0, 0, 0, 99]);
    for (var i = 0; i < 5; i++) {
      s.hammer();
    }
    expect(s.level, 5);
    expect(s.gold, 84);

    final r = s.hammer()!;
    expect(r.isDestroyed, isTrue);
    expect(s.hasWeapon, isFalse);
    expect(s.gold, 78); // +5 시도 비용 6
    expect(s.bestLevel, 5);
    expect(s.nextOdds, isNull);
    expect(s.hammerBlock, HammerBlock.noWeapon);

    // 막힌 상태에서 누르면 아무 일도 없다(골드도 그대로).
    expect(s.hammer(), isNull);
    expect(s.gold, 78);

    s.newWeapon();
    expect(s.hasWeapon, isTrue);
    expect(s.level, 0);
    expect(s.canHammer, isTrue);
    expect(s.bestLevel, 5, reason: '최고 기록은 새 무기를 받아도 남는다');
  });

  test('골드가 시도 비용보다 적으면 못 두드리고, 처음부터 하면 골드가 돌아온다', () {
    final s = sessionWith([0], startGold: 3);
    s.hammer(); // 비용 2 → 1골드 남음, +1
    expect(s.gold, 1);
    expect(s.hammerBlock, HammerBlock.notEnoughGold);
    expect(s.hammer(), isNull);

    s.restart();
    expect(s.gold, 3);
    expect(s.level, 0);
    expect(s.hammerCount, 0);
    expect(s.canHammer, isTrue);
  });

  test('+10에 닿으면 더 두드릴 수 없다', () {
    final s = sessionWith([0], startGold: 1000);
    for (var i = 0; i < 10; i++) {
      s.hammer();
    }
    expect(s.level, 10);
    expect(s.hammerBlock, HammerBlock.maxLevel);
    expect(s.nextCost, 0);
    expect(s.nextOdds, isNull);
  });

  test('성공 못 한 시도가 3번 이어지면 확률 막대에 열기 보너스가 미리 보인다', () {
    // +3까지 세 번 성공, +3에서 80은 유지(성공 75, 유지 20) 세 번
    final s = sessionWith([0, 0, 0, 80, 80, 80]);
    for (var i = 0; i < 6; i++) {
      s.hammer();
    }
    expect(s.level, 3);
    expect(s.heat, 3);
    expect(s.isHeatFull, isTrue);
    // 기본 75/20/5/0에 +5%p: 파괴(0) → 하락(5) 순서로 깎는다.
    expect(
      s.nextOdds,
      const EnhanceOdds(success: 80, keep: 20, down: 0, destroy: 0),
    );
  });

  group('망치질 타이밍(3단계)', () {
    const center = Duration(milliseconds: 300); // 1.2초 왕복에서 가운데
    const edge = Duration(milliseconds: 10); // 왼쪽 끝 빗나감

    test('높은 단계를 노릴수록 게이지가 빨라진다', () {
      final s = sessionWith([0], startGold: 1000);
      expect(s.gaugePeriod, const Duration(milliseconds: 1200)); // +0 → +1
      for (var i = 0; i < 7; i++) {
        s.hammer();
      }
      expect(s.level, 7);
      expect(s.gaugePeriod, const Duration(milliseconds: 800)); // +7 → +8
    });

    test('퍼펙트 보정이 실제 시도 확률에 들어간다', () {
      // +5까지 다섯 번 성공 후, +5에서 퍼펙트로 두드린다.
      final s = sessionWith([0, 0, 0, 0, 0, 0], startGold: 1000);
      for (var i = 0; i < 5; i++) {
        s.hammer();
      }
      // +6을 노리니 게이지는 1.0초 왕복, 가운데는 그 4분의 1인 0.25초.
      expect(s.gaugePeriod, const Duration(milliseconds: 1000));
      final t = s.judgeTiming(const Duration(milliseconds: 250))!;
      expect(t.grade, TimingGrade.perfect);
      // 기본 55/20/20/5에 +8%p: 파괴 5 → 하락 3 순서로 깎는다.
      const boosted = EnhanceOdds(success: 63, keep: 20, down: 17, destroy: 0);
      expect(s.oddsWithBonus(t.bonus), boosted);

      final r = s.strike(t)!;
      expect(r.odds, boosted);
      expect(s.lastTiming, t);
      expect(s.level, 6);
    });

    test('빗나감은 성공 확률을 3%p 깎아 유지로 보낸다', () {
      final s = sessionWith([0]);
      final t = s.judgeTiming(edge)!;
      expect(t.grade, TimingGrade.miss);
      final r = s.strike(t)!;
      expect(
        r.odds,
        const EnhanceOdds(success: 92, keep: 8, down: 0, destroy: 0),
      );
    });

    test('두드릴 수 없으면 판정하지 않고 퍼펙트 연속도 그대로다', () {
      final s = sessionWith([0], startGold: 1);
      expect(s.canHammer, isFalse);
      expect(s.judgeTiming(center), isNull);
      expect(s.timing.perfectStreak, 0);
    });

    test('처음부터 다시 하면 퍼펙트 연속 기록도 지워진다', () {
      final s = sessionWith([0], startGold: 1000);
      s.strike(s.judgeTiming(center)!);
      s.strike(s.judgeTiming(center)!);
      expect(s.timing.perfectStreak, 2);
      s.restart();
      expect(s.timing.perfectStreak, 0);
      expect(s.lastTiming, isNull);
    });
  });
}
