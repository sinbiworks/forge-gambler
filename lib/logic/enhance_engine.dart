// 강화 확률 엔진: 망치 한 번에 성공·유지·하락·파괴 중 무엇이 나오는지 정한다.
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 난수 생성기(Random)를 밖에서 넣을 수
// 있어서, 같은 시드(seed)를 넣으면 언제나 같은 결과가 나온다. 이 성질 덕분에
// - 버그가 나면 같은 시드로 똑같이 재현하고,
// - 밸런스 시뮬레이터에서 결과를 비교하고,
// - 나중에 "오늘의 챌린지"처럼 모두가 같은 운으로 겨루는 모드를 만들 수 있다.

import 'dart:math';

import 'enhance_table.dart';

/// 한 번 두드린 결과의 종류.
enum EnhanceOutcome {
  success('성공'),
  keep('유지'),
  down('하락'),
  destroy('파괴');

  const EnhanceOutcome(this.label);

  /// 화면과 로그에 보여 줄 한국어 이름.
  final String label;
}

/// 망치 한 번의 결과.
class AttemptResult {
  const AttemptResult({
    required this.fromLevel,
    required this.toLevel,
    required this.outcome,
    required this.odds,
    required this.cost,
    required this.heatBonusUsed,
    required this.roll,
  });

  /// 두드리기 전 단계.
  final int fromLevel;

  /// 두드린 뒤 단계. 파괴면 무기가 사라졌으므로 의미가 없고, 편의상 fromLevel과 같다.
  final int toLevel;

  final EnhanceOutcome outcome;

  /// 이번 시도에 실제로 쓰인 확률(타이밍·부적·열기 게이지 보정 반영 후).
  final EnhanceOdds odds;

  /// 이번 시도에 든 골드.
  final int cost;

  /// 열기 게이지 보너스가 이번 시도에 들어갔는지.
  final bool heatBonusUsed;

  /// 0~99 사이에서 뽑힌 수. 디버깅과 테스트용.
  final int roll;

  bool get isDestroyed => outcome == EnhanceOutcome.destroy;

  @override
  String toString() =>
      '+$fromLevel → ${isDestroyed ? '파괴' : '+$toLevel'} (${outcome.label}, 굴림 $roll, $odds)';
}

/// 강화 확률 엔진.
///
/// 한 판(또는 한 화면) 동안 하나를 만들어 쓰면 된다. 엔진은 열기 게이지 상태를
/// 기억한다.
class EnhanceEngine {
  /// [random]을 넣으면 그 난수 생성기를 쓴다. 없으면 [seed]로 새로 만들고,
  /// 둘 다 없으면 매번 다른 결과가 나오는 일반 난수를 쓴다.
  EnhanceEngine(this.table, {Random? random, int? seed})
    : _random = random ?? Random(seed);

  final EnhanceTable table;
  final Random _random;

  int _failStreak = 0;

  /// 열기 게이지가 차는 데 필요한 실패 횟수를 줄이는 값(부적 '풀무', 10-1단계).
  /// 0이면 확률표 그대로(3번). 1이면 2번만 실패해도 가득 찬다. 최소 1번은 남긴다.
  int heatStreakReduce = 0;

  /// 지금까지 성공하지 못한 시도가 몇 번 이어졌는지(열기 게이지).
  int get failStreak => _failStreak;

  /// 열기 게이지가 가득 차는 실패 횟수(부적 반영). 화면의 게이지 칸 수로도 쓴다.
  int get heatThreshold => max(1, table.heatFailStreak - heatStreakReduce);

  /// 열기 게이지를 [streak]으로 되돌린다. '시간의 모래'(되돌리기, 10-1단계)가 쓴다.
  void restoreHeat(int streak) => _failStreak = max(0, streak);

  /// 열기 게이지가 차서 다음 시도에 보너스가 들어가는지.
  ///
  /// 기획안: 성공하지 못한 시도가 3번 이어지면 다음 시도 성공 +5%p,
  /// 성공하면 게이지 초기화. 운이 한쪽으로 쏠려 앱을 지우는 일을 줄이는 장치다.
  bool get isHeatFull => _failStreak >= heatThreshold;

  /// 새 판을 시작할 때처럼 열기 게이지를 비운다.
  void resetHeat() => _failStreak = 0;

  /// [level]에서 두드릴 때 쓰일 확률을 미리 계산한다(굴리지는 않는다).
  ///
  /// 화면의 확률 막대에 그대로 보여 주면 된다.
  /// [bonus]는 망치 타이밍, 부적 등 성공 확률 보정의 합(%p)이다. 음수도 된다.
  /// 열기 게이지 보너스는 엔진이 알아서 더한다.
  /// [destroyBonus]는 파괴 확률을 올리는 부적(붉은 달)의 값(%p)이다.
  /// 성공 보정을 먼저 넣고(파괴부터 깎임), 그다음 파괴를 올린다.
  /// [adjust]가 있으면 마지막에 한 번 더 바꾼다. 부적처럼 "하락의 절반을 유지로",
  /// "다음 시도는 반드시 성공" 같은 규칙을 엔진이 몰라도 끼울 수 있게 한 자리다.
  EnhanceOdds previewOdds(
    int level, {
    int bonus = 0,
    int destroyBonus = 0,
    EnhanceOdds Function(EnhanceOdds odds)? adjust,
  }) {
    final base = table.stepAt(level).odds;
    final heat = isHeatFull ? table.heatBonus : 0;
    final odds = base
        .withSuccessBonus(bonus + heat, maxSuccess: table.maxSuccess)
        .withDestroyBonus(destroyBonus);
    return adjust == null ? odds : adjust(odds);
  }

  /// [level]의 무기를 한 번 두드린다.
  AttemptResult attempt(
    int level, {
    int bonus = 0,
    int destroyBonus = 0,
    EnhanceOdds Function(EnhanceOdds odds)? adjust,
  }) {
    final step = table.stepAt(level);
    final heatUsed = isHeatFull;
    final odds = previewOdds(
      level,
      bonus: bonus,
      destroyBonus: destroyBonus,
      adjust: adjust,
    );

    // 0~99 중 하나를 뽑아, 확률 구간에 따라 결과를 정한다.
    // 예) 성공 55, 유지 20, 하락 20, 파괴 5 →
    //     0~54 성공, 55~74 유지, 75~94 하락, 95~99 파괴
    final roll = _random.nextInt(100);
    final outcome = outcomeForRoll(odds, roll);

    final toLevel = switch (outcome) {
      EnhanceOutcome.success => level + 1,
      EnhanceOutcome.keep => level,
      EnhanceOutcome.down => level > 0 ? level - 1 : 0,
      EnhanceOutcome.destroy => level,
    };

    // 열기 게이지: 성공하면 비우고, 그 밖의 결과는 한 칸 채운다.
    // 무기가 파괴돼도 게이지는 이어진다(다음 무기에서 운을 조금 돌려받는다).
    if (outcome == EnhanceOutcome.success) {
      _failStreak = 0;
    } else {
      _failStreak++;
    }

    return AttemptResult(
      fromLevel: level,
      toLevel: toLevel,
      outcome: outcome,
      odds: odds,
      cost: step.cost,
      heatBonusUsed: heatUsed,
      roll: roll,
    );
  }

  /// 0~99의 [roll]이 [odds]에서 어떤 결과에 해당하는지 정한다.
  static EnhanceOutcome outcomeForRoll(EnhanceOdds odds, int roll) {
    if (roll < odds.success) return EnhanceOutcome.success;
    if (roll < odds.success + odds.keep) return EnhanceOutcome.keep;
    if (roll < odds.success + odds.keep + odds.down) return EnhanceOutcome.down;
    return EnhanceOutcome.destroy;
  }
}
