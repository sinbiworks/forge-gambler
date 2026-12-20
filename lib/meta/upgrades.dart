// 명성 상점의 영구 강화(16단계). 기획안 "메타 성장" 표 그대로.
//
// 확률을 직접 올리는 영구 강화(손에 익은 망치)는 합쳐서 +3%p까지만 둔다
// (오래 한 사람도 매 판 긴장하게).

/// 영구 강화 한 종류. [costs]의 길이가 최대 단계 수다.
enum Upgrade {
  vault('두둑한 금고', '시작 골드 +20씩', [50, 100, 200]),
  shelf('넓은 진열대', '부적 칸 +1씩', [150, 400]),
  merchantFriend('단골 상인', '하루 1번 상점 새로고침 무료(무한 모드)', [120]),
  trustedSign('믿음직한 간판', '평판 하트 +1', [300]),
  trainedHand('손에 익은 망치', '모든 시도 성공 +1%p씩', [100, 250, 500]),
  starterPick('시작 부적 고르기', '판 시작 때 일반 부적 3장 중 1장 선택', [200]);

  const Upgrade(this.label, this.effect, this.costs);

  final String label;

  /// 한 단계의 효과 한 줄.
  final String effect;

  /// 단계마다 값(명성). 1단계 값, 2단계 값, ...
  final List<int> costs;

  int get maxLevel => costs.length;

  /// 지금 [level]에서 다음 단계 값. 다 올렸으면 null.
  int? nextCost(int level) => level < maxLevel ? costs[level] : null;
}

/// 영구 강화와 해금을 한 판에 적용한 값. 판을 시작할 때 정해서 판 저장에 함께 넣는다
/// (판 도중에 명성 상점에서 더 사도 진행 중인 판은 바뀌지 않는다).
class RunPerks {
  const RunPerks({
    this.startGoldBonus = 0,
    this.extraSlots = 0,
    this.extraHearts = 0,
    this.successBonus = 0,
    this.freeRefresh = false,
    this.unlockedCharmIds,
  });

  /// 영구 강화가 하나도 없는 판(테스트, 예전 저장).
  static const RunPerks none = RunPerks();

  /// 시작 골드에 더할 값(두둑한 금고).
  final int startGoldBonus;

  /// 부적 칸에 더할 수(넓은 진열대).
  final int extraSlots;

  /// 평판 하트에 더할 수(믿음직한 간판).
  final int extraHearts;

  /// 모든 시도 성공 확률 보정 %p(손에 익은 망치, 최대 3).
  final int successBonus;

  /// 하루 1번 상점 새로고침 무료(단골 상인). 새로고침은 18단계 무한 모드에서 생긴다.
  final bool freeRefresh;

  /// 상점에 나오는 부적 id(처음 열린 15종 + 명성으로 해금한 것). null이면 처음 열린 것만.
  final Set<String>? unlockedCharmIds;

  Map<String, Object?> toSave() => {
    'startGoldBonus': startGoldBonus,
    'extraSlots': extraSlots,
    'extraHearts': extraHearts,
    'successBonus': successBonus,
    'freeRefresh': freeRefresh,
    'unlocked': unlockedCharmIds?.toList(),
  };

  factory RunPerks.fromSave(Map<String, Object?>? json) {
    if (json == null) return none;
    int i(String k) => (json[k] as num?)?.toInt() ?? 0;
    final unlocked = json['unlocked'] as List?;
    return RunPerks(
      startGoldBonus: i('startGoldBonus'),
      extraSlots: i('extraSlots'),
      extraHearts: i('extraHearts'),
      successBonus: i('successBonus'),
      freeRefresh: json['freeRefresh'] as bool? ?? false,
      unlockedCharmIds: unlocked?.cast<String>().toSet(),
    );
  }
}
