// 강화 확률표 데이터.
//
// 이 파일은 Flutter를 쓰지 않는 순수 Dart 코드다. 그래서 화면 없이도
// 테스트와 밸런스 시뮬레이터(tool/simulate.dart)에서 그대로 쓸 수 있다.
//
// 확률은 모두 "정수 퍼센트(%)"로 다룬다. 기획안의 보정 값이 +4%p, +5%p처럼
// 모두 정수라서, 소수 대신 정수를 쓰면 네 확률의 합이 항상 정확히 100으로 맞는다.

/// 한 번의 강화 시도에서 나올 수 있는 네 가지 결과의 확률(%).
///
/// 네 값의 합은 항상 100이다.
class EnhanceOdds {
  const EnhanceOdds({
    required this.success,
    required this.keep,
    required this.down,
    required this.destroy,
  });

  /// 성공: 1단계 오른다.
  final int success;

  /// 유지: 단계 그대로, 시도 비용만 쓴다.
  final int keep;

  /// 하락: 1단계 내려간다(+0 아래로는 안 내려감).
  final int down;

  /// 파괴: 무기가 사라진다.
  final int destroy;

  int get total => success + keep + down + destroy;

  /// 성공 확률을 [bonus]%p만큼 바꾼 새 확률을 돌려준다.
  ///
  /// 기획안의 '보정 적용 순서'를 따른다.
  /// - 성공이 오르면, 오른 만큼을 파괴 → 하락 → 유지 순서로 깎는다.
  /// - 성공 확률은 [maxSuccess](기본 95%)를 넘지 않는다.
  ///   넘치는 보너스는 그냥 버려진다.
  /// - 성공이 내려가면(빗나감 -3%p 같은 경우), 줄어든 만큼은 '유지'로 간다.
  ///   기획안에 정해져 있지 않아 가장 덜 가혹한 쪽으로 정했다.
  ///   (파괴나 하락이 늘어나면 손이 미끄러진 벌이 너무 커지기 때문)
  EnhanceOdds withSuccessBonus(int bonus, {int maxSuccess = 95}) {
    if (bonus == 0) return this;

    if (bonus < 0) {
      // 성공은 0% 아래로 내려가지 않는다.
      final cut = bonus.abs() > success ? success : bonus.abs();
      return EnhanceOdds(
        success: success - cut,
        keep: keep + cut,
        down: down,
        destroy: destroy,
      );
    }

    // 성공 상한 때문에 실제로 더할 수 있는 양을 먼저 구한다.
    final room = success >= maxSuccess ? 0 : maxSuccess - success;
    var remaining = bonus < room ? bonus : room;
    final added = remaining;

    // 파괴 → 하락 → 유지 순서로, 남은 보너스만큼 깎는다.
    var newDestroy = destroy;
    var newDown = down;
    var newKeep = keep;

    final fromDestroy = remaining < newDestroy ? remaining : newDestroy;
    newDestroy -= fromDestroy;
    remaining -= fromDestroy;

    final fromDown = remaining < newDown ? remaining : newDown;
    newDown -= fromDown;
    remaining -= fromDown;

    final fromKeep = remaining < newKeep ? remaining : newKeep;
    newKeep -= fromKeep;
    remaining -= fromKeep;

    // 세 칸을 다 깎아도 모자라면(이론상 성공이 이미 100에 가까운 경우),
    // 실제로 깎은 만큼만 성공에 더한다. 그래야 합이 100으로 유지된다.
    return EnhanceOdds(
      success: success + added - remaining,
      keep: newKeep,
      down: newDown,
      destroy: newDestroy,
    );
  }

  /// 파괴 확률을 [bonus]%p만큼 올린 새 확률(붉은 달 같은 부적).
  ///
  /// 늘어난 파괴만큼 유지 → 하락 → 성공 순서로 깎는다. 성공은 마지막에 깎아서
  /// "성공도 오르고 파괴도 오르는" 도박 부적이 성공 보너스를 되도록 지키게 했다.
  EnhanceOdds withDestroyBonus(int bonus) {
    if (bonus <= 0) return this;
    var remaining = bonus;
    var newKeep = keep;
    var newDown = down;
    var newSuccess = success;

    final fromKeep = remaining < newKeep ? remaining : newKeep;
    newKeep -= fromKeep;
    remaining -= fromKeep;

    final fromDown = remaining < newDown ? remaining : newDown;
    newDown -= fromDown;
    remaining -= fromDown;

    final fromSuccess = remaining < newSuccess ? remaining : newSuccess;
    newSuccess -= fromSuccess;
    remaining -= fromSuccess;

    return EnhanceOdds(
      success: newSuccess,
      keep: newKeep,
      down: newDown,
      destroy: destroy + bonus - remaining,
    );
  }

  /// 하락 확률의 [percent]%를 유지로 옮긴 새 확률(부적 '쇠사슬', 10-1단계).
  /// 옮기는 양은 내림한다(하락 5%의 절반 → 2%p).
  EnhanceOdds withDownToKeep(int percent) {
    if (percent <= 0 || down == 0) return this;
    final move = down * percent.clamp(0, 100) ~/ 100;
    return EnhanceOdds(
      success: success,
      keep: keep + move,
      down: down - move,
      destroy: destroy,
    );
  }

  /// 유지 확률에서 [points]%p를 하락으로 옮긴 새 확률(하드 모드 제약 '헐거운 집게', 17단계).
  /// 유지보다 많이 옮기지는 않는다.
  EnhanceOdds withKeepToDown(int points) {
    if (points <= 0 || keep == 0) return this;
    final move = points < keep ? points : keep;
    return EnhanceOdds(
      success: success,
      keep: keep - move,
      down: down + move,
      destroy: destroy,
    );
  }

  /// 파괴 확률을 [points]%p만큼 유지로 옮긴 새 확률(담금질 기름, 불붙은 숯).
  /// 파괴보다 많이 옮기지는 않는다.
  EnhanceOdds withDestroyToKeep(int points) {
    if (points <= 0 || destroy == 0) return this;
    final move = points < destroy ? points : destroy;
    return EnhanceOdds(
      success: success,
      keep: keep + move,
      down: down,
      destroy: destroy - move,
    );
  }

  /// 반드시 성공하는 확률(성공 100%). 용의 숨결·별똥별처럼 성공을 보장하는 부적이 쓴다.
  /// 성공 상한(95%)을 일부러 넘기는 유일한 길이다.
  static const EnhanceOdds guaranteed = EnhanceOdds(
    success: 100,
    keep: 0,
    down: 0,
    destroy: 0,
  );

  @override
  String toString() => '성공 $success% · 유지 $keep% · 하락 $down% · 파괴 $destroy%';

  @override
  bool operator ==(Object other) =>
      other is EnhanceOdds &&
      other.success == success &&
      other.keep == keep &&
      other.down == down &&
      other.destroy == destroy;

  @override
  int get hashCode => Object.hash(success, keep, down, destroy);
}

/// 확률표의 한 줄: "+[from] → +[from]+1" 시도의 기본 확률과 비용.
class EnhanceStep {
  const EnhanceStep({
    required this.from,
    required this.odds,
    required this.cost,
  });

  /// 시도하기 전 단계(+0이면 0).
  final int from;

  /// 망치 타이밍 보정 전 기본 확률.
  final EnhanceOdds odds;

  /// 한 번 두드릴 때 드는 골드.
  final int cost;
}

/// 강화 확률표 전체. assets/data/enhance_table.json에서 읽어 온다.
class EnhanceTable {
  EnhanceTable({
    required List<EnhanceStep> steps,
    this.maxSuccess = 95,
    this.heatFailStreak = 3,
    this.heatBonus = 5,
  }) : steps = List.unmodifiable(steps) {
    _validate();
  }

  /// JSON 데이터(이미 파싱된 Map)로 확률표를 만든다.
  ///
  /// 파일 읽기는 하지 않는다. 앱에서는 rootBundle로, 시뮬레이터와 테스트에서는
  /// dart:io로 읽은 뒤 jsonDecode 결과를 넘기면 된다.
  factory EnhanceTable.fromJson(Map<String, dynamic> json) {
    final heat = (json['heat'] as Map<String, dynamic>?) ?? const {};
    final steps = (json['steps'] as List<dynamic>).map((raw) {
      final row = raw as Map<String, dynamic>;
      return EnhanceStep(
        from: row['from'] as int,
        cost: row['cost'] as int,
        odds: EnhanceOdds(
          success: row['success'] as int,
          keep: row['keep'] as int,
          down: row['down'] as int,
          destroy: row['destroy'] as int,
        ),
      );
    }).toList();

    return EnhanceTable(
      steps: steps,
      maxSuccess: (json['maxSuccess'] as int?) ?? 95,
      heatFailStreak: (heat['failStreak'] as int?) ?? 3,
      heatBonus: (heat['bonus'] as int?) ?? 5,
    );
  }

  /// +0부터 순서대로 놓인 확률표 줄들.
  final List<EnhanceStep> steps;

  /// 어떤 보정을 받아도 넘을 수 없는 성공 확률 상한(%).
  final int maxSuccess;

  /// 열기 게이지: 성공 못 한 시도가 이만큼 이어지면 다음 시도에 보너스.
  final int heatFailStreak;

  /// 열기 게이지가 찼을 때 더해지는 성공 확률(%p).
  final int heatBonus;

  /// 오를 수 있는 가장 높은 단계(+10).
  int get maxLevel => steps.length;

  /// [level]에서 한 번 더 두드릴 때의 확률표 줄.
  EnhanceStep stepAt(int level) {
    if (level < 0 || level >= steps.length) {
      throw RangeError('+$level에서는 더 강화할 수 없어요 (최대 +$maxLevel).');
    }
    return steps[level];
  }

  /// 데이터 파일을 잘못 고쳤을 때 게임이 이상하게 돌지 않도록 바로 알려 준다.
  void _validate() {
    if (steps.isEmpty) {
      throw const FormatException('확률표가 비어 있어요.');
    }
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      if (step.from != i) {
        throw FormatException(
          '확률표 ${i + 1}번째 줄의 from이 $i가 아니라 ${step.from}이에요.',
        );
      }
      final o = step.odds;
      if (o.success < 0 || o.keep < 0 || o.down < 0 || o.destroy < 0) {
        throw FormatException('+$i 줄에 음수 확률이 있어요: $o');
      }
      if (o.total != 100) {
        throw FormatException('+$i 줄의 확률 합이 100이 아니라 ${o.total}이에요: $o');
      }
      if (step.cost < 0) {
        throw FormatException('+$i 줄의 시도 비용이 음수예요.');
      }
    }
  }
}
