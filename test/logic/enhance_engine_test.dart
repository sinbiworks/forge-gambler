// 강화 확률표와 확률 엔진 테스트.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';

/// 실제 게임이 쓰는 확률표 파일을 그대로 읽는다.
EnhanceTable loadRealTable() => EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// 정해진 순서대로 수를 내놓는 가짜 난수 생성기. 결과를 정확히 정해 두고 시험할 때 쓴다.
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

void main() {
  group('확률표 파일', () {
    test('기획안 표(24단계에서 +5~+9 파괴를 올림)대로 +0~+10이 들어 있다', () {
      final table = loadRealTable();
      expect(table.maxLevel, 10);
      expect(table.maxSuccess, 95);
      expect(table.heatFailStreak, 3);
      expect(table.heatBonus, 5);

      // 기획안 몇 줄을 직접 확인한다.
      expect(
        table.stepAt(0).odds,
        const EnhanceOdds(success: 95, keep: 5, down: 0, destroy: 0),
      );
      expect(table.stepAt(0).cost, 2);
      expect(
        table.stepAt(5).odds,
        const EnhanceOdds(success: 55, keep: 20, down: 18, destroy: 7),
      );
      expect(
        table.stepAt(9).odds,
        const EnhanceOdds(success: 22, keep: 18, down: 30, destroy: 30),
      );
      expect(table.stepAt(9).cost, 15);
    });

    test('+0~+4에는 파괴가 없고 +5부터 생긴다', () {
      final table = loadRealTable();
      for (var level = 0; level <= 4; level++) {
        expect(table.stepAt(level).odds.destroy, 0, reason: '+$level');
      }
      for (var level = 5; level <= 9; level++) {
        expect(
          table.stepAt(level).odds.destroy,
          greaterThan(0),
          reason: '+$level',
        );
      }
    });

    test('모든 줄의 확률 합이 100이다', () {
      for (final step in loadRealTable().steps) {
        expect(step.odds.total, 100, reason: '+${step.from}');
      }
    });

    test('합이 100이 아닌 줄이 있으면 바로 오류를 낸다', () {
      expect(
        () => EnhanceTable.fromJson({
          'steps': [
            {
              'from': 0,
              'success': 90,
              'keep': 5,
              'down': 0,
              'destroy': 0,
              'cost': 1,
            },
          ],
        }),
        throwsFormatException,
      );
    });

    test('+10에서 더 두드리려 하면 오류를 낸다', () {
      expect(() => loadRealTable().stepAt(10), throwsRangeError);
    });
  });

  group('성공 확률 보정', () {
    const base = EnhanceOdds(success: 55, keep: 20, down: 20, destroy: 5);

    test('보너스는 파괴 → 하락 → 유지 순서로 깎는다', () {
      expect(
        base.withSuccessBonus(3),
        const EnhanceOdds(success: 58, keep: 20, down: 20, destroy: 2),
      );
      expect(
        base.withSuccessBonus(8),
        const EnhanceOdds(success: 63, keep: 20, down: 17, destroy: 0),
      );
      expect(
        base.withSuccessBonus(30),
        const EnhanceOdds(success: 85, keep: 15, down: 0, destroy: 0),
      );
    });

    test('성공 확률은 95%를 넘지 않는다', () {
      final odds = base.withSuccessBonus(80);
      expect(odds.success, 95);
      expect(odds.total, 100);

      const easy = EnhanceOdds(success: 95, keep: 5, down: 0, destroy: 0);
      expect(easy.withSuccessBonus(12), easy);
    });

    test('마이너스 보정은 줄어든 만큼 유지로 간다', () {
      expect(
        base.withSuccessBonus(-3),
        const EnhanceOdds(success: 52, keep: 23, down: 20, destroy: 5),
      );
    });

    test('성공은 0% 아래로 내려가지 않는다', () {
      const hard = EnhanceOdds(success: 2, keep: 18, down: 50, destroy: 30);
      final odds = hard.withSuccessBonus(-10);
      expect(odds.success, 0);
      expect(odds.total, 100);
    });

    test('어떤 보정을 넣어도 네 확률의 합은 항상 100이다', () {
      final table = loadRealTable();
      for (final step in table.steps) {
        for (var bonus = -30; bonus <= 40; bonus++) {
          final odds = step.odds.withSuccessBonus(bonus);
          expect(odds.total, 100, reason: '+${step.from}, 보정 $bonus');
          expect(odds.success, inInclusiveRange(0, 95));
        }
      }
    });
  });

  group('굴림 결과', () {
    const odds = EnhanceOdds(success: 55, keep: 20, down: 20, destroy: 5);

    test('0~99 굴림을 확률 구간대로 나눈다', () {
      expect(EnhanceEngine.outcomeForRoll(odds, 0), EnhanceOutcome.success);
      expect(EnhanceEngine.outcomeForRoll(odds, 54), EnhanceOutcome.success);
      expect(EnhanceEngine.outcomeForRoll(odds, 55), EnhanceOutcome.keep);
      expect(EnhanceEngine.outcomeForRoll(odds, 74), EnhanceOutcome.keep);
      expect(EnhanceEngine.outcomeForRoll(odds, 75), EnhanceOutcome.down);
      expect(EnhanceEngine.outcomeForRoll(odds, 94), EnhanceOutcome.down);
      expect(EnhanceEngine.outcomeForRoll(odds, 95), EnhanceOutcome.destroy);
      expect(EnhanceEngine.outcomeForRoll(odds, 99), EnhanceOutcome.destroy);
    });

    test('성공은 1단계 오르고, 하락은 1단계 내리고, 유지는 그대로다', () {
      final table = loadRealTable();
      // +5 확률: 성공 0~54, 유지 55~74, 하락 75~94, 파괴 95~99
      final engine = EnhanceEngine(
        table,
        random: FixedRandom([10, 60, 80, 97]),
      );

      final success = engine.attempt(5);
      expect(success.outcome, EnhanceOutcome.success);
      expect(success.toLevel, 6);
      expect(success.cost, 6);

      final keep = engine.attempt(5);
      expect(keep.outcome, EnhanceOutcome.keep);
      expect(keep.toLevel, 5);

      final down = engine.attempt(5);
      expect(down.outcome, EnhanceOutcome.down);
      expect(down.toLevel, 4);

      final destroyed = engine.attempt(5);
      expect(destroyed.outcome, EnhanceOutcome.destroy);
      expect(destroyed.isDestroyed, isTrue);
    });

    test('타이밍 보정이 결과를 바꾼다', () {
      final table = loadRealTable();
      // 굴림 57은 기본 +5 확률에선 유지지만, +4%p면 성공(0~58)이다.
      expect(
        EnhanceEngine(table, random: FixedRandom([57])).attempt(5).outcome,
        EnhanceOutcome.keep,
      );
      expect(
        EnhanceEngine(
          table,
          random: FixedRandom([57]),
        ).attempt(5, bonus: 4).outcome,
        EnhanceOutcome.success,
      );
    });
  });

  group('열기 게이지', () {
    test('성공 못 한 시도가 3번 이어지면 다음 시도 성공 +5%p, 성공하면 초기화', () {
      final table = loadRealTable();
      // +5에서 유지 3번(굴림 60) 뒤 네 번째 시도
      final engine = EnhanceEngine(
        table,
        random: FixedRandom([60, 60, 60, 57, 60]),
      );

      for (var i = 0; i < 3; i++) {
        final r = engine.attempt(5);
        expect(r.heatBonusUsed, isFalse);
        expect(r.outcome, EnhanceOutcome.keep);
      }
      expect(engine.isHeatFull, isTrue);
      expect(engine.previewOdds(5).success, 60);

      // 굴림 57: 기본(55%)이면 유지지만 열기 게이지 덕에 성공한다.
      final hot = engine.attempt(5);
      expect(hot.heatBonusUsed, isTrue);
      expect(
        hot.odds,
        const EnhanceOdds(success: 60, keep: 20, down: 18, destroy: 2),
      );
      expect(hot.outcome, EnhanceOutcome.success);
      expect(engine.failStreak, 0);
      expect(engine.isHeatFull, isFalse);
    });

    test('하락과 파괴도 게이지를 채운다', () {
      final engine = EnhanceEngine(
        loadRealTable(),
        random: FixedRandom([80, 97, 60]),
      );
      engine.attempt(5); // 하락
      engine.attempt(5); // 파괴
      engine.attempt(5); // 유지
      expect(engine.isHeatFull, isTrue);
      engine.resetHeat();
      expect(engine.failStreak, 0);
    });
  });

  group('시드', () {
    test('같은 시드면 결과가 똑같고, 다른 시드면 달라진다', () {
      List<EnhanceOutcome> play(int seed) {
        final engine = EnhanceEngine(loadRealTable(), seed: seed);
        return [for (var i = 0; i < 50; i++) engine.attempt(i % 10).outcome];
      }

      expect(play(123), play(123));
      expect(play(123), isNot(play(456)));
    });

    test('많이 굴리면 실제 비율이 확률표에 가깝다', () {
      final engine = EnhanceEngine(loadRealTable(), seed: 2026);
      final counts = {for (final o in EnhanceOutcome.values) o: 0};
      const n = 100000;
      for (var i = 0; i < n; i++) {
        // 열기 게이지가 끼어들지 않도록 매번 비운다.
        engine.resetHeat();
        final o = engine.attempt(9).outcome;
        counts[o] = counts[o]! + 1;
      }
      // +9 → +10: 성공 22, 유지 18, 하락 35, 파괴 25 (±1%p 안)
      expect(counts[EnhanceOutcome.success]! / n, closeTo(0.22, 0.01));
      expect(counts[EnhanceOutcome.keep]! / n, closeTo(0.18, 0.01));
      expect(counts[EnhanceOutcome.down]! / n, closeTo(0.30, 0.01));
      expect(counts[EnhanceOutcome.destroy]! / n, closeTo(0.30, 0.01));
    });
  });
}
