// 판을 넘어 남는 기록(16단계 메타 성장): 명성, 영구 강화, 부적 해금, 치장.
//
// 기획안: "판이 끝나면 점수와 그 판에서 번 골드의 10%가 명성으로 바뀌고,
// 명성으로 영구 강화, 해금, 치장을 산다."
//
// 이 파일은 게임 규칙만 안다(화면·파일 없음). 저장은 AutoSave가 profile.json에 한다.

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../logic/charm.dart';
import '../logic/forge_session.dart';
import '../logic/run_state.dart';
import 'codex.dart';
import 'cosmetics.dart';
import 'upgrades.dart';

/// 명성 상점에서 무엇을 사려다 안 됐는지.
enum BuyResult {
  ok('샀어요'),
  notEnoughFame('명성이 모자라요'),
  maxed('이미 끝까지 올렸어요'),
  alreadyOwned('이미 가지고 있어요'),
  notForSale('상점에서 팔지 않아요');

  const BuyResult(this.message);
  final String message;
}

/// 판 하나가 명성으로 바뀐 내역(결과 화면에 줄줄이 보여 준다).
class FameAward {
  const FameAward({
    required this.fromGold,
    required this.fromLevel,
    required this.fromHearts,
    required this.clearBonus,
    this.codex = const CodexUpdate(),
  });

  /// 번 골드의 10%.
  final int fromGold;

  /// 가장 높게 납품한 단계 × 3.
  final int fromLevel;

  /// 남은 평판 하트 × 5.
  final int fromHearts;

  /// 이 판으로 도감에 새로 더한 것(21단계). 도감 명성은 [total]에 넣지 않는다
  /// (명성 2배 광고가 판 점수만 두 배로 하게).
  final CodexUpdate codex;

  /// 판을 깼을 때 더하는 값(지금은 0: [FameRules.clearBonus]).
  final int clearBonus;

  int get total => fromGold + fromLevel + fromHearts + clearBonus;
}

/// 판이 끝났을 때 명성을 셈하는 규칙. 숫자는 처음 값이고 24단계(밸런스)에서 다시 본다.
///
/// 기획안: "판 종료 점수: 번 골드 총합, 최고 강화 단계, 남은 평판. 이것이 명성으로 바뀐다."
/// 기획안의 기준: 클리어 판 60~120, 중간에 폐업한 판 15~40.
/// 시뮬레이터(tool/simulate.dart, 1만 판)로 맞춘 값: 클리어 약 119, 폐업 약 26.
/// 클리어 보너스를 20 주면 클리어가 139로 기준을 넘어서 0으로 두었다(왕실 주문 보수 400이
/// 이미 번 골드에 들어가 클리어 판이 훨씬 많이 받는다).
class FameRules {
  FameRules._();

  static const double goldRate = 0.10;
  static const int perLevel = 3;
  static const int perHeart = 5;
  static const int clearBonus = 0;

  /// 이 판에서 번 골드: 손님마다 받은 돈(보수·팁, 위약금은 빼기)에서 망치 비용을 뺀 합.
  /// 부적을 사느라 쓴 골드는 빼지 않는다(상점을 쓴다고 명성이 줄지 않게).
  /// 0보다 작으면 0. 받은 보수 합(망치 비용 빼기 전)으로 세면 클리어 판이
  /// 기획안 기준(60~120)을 크게 넘어서, 남긴 돈으로 셌다.
  static int earnedGold(ForgeSession? session) {
    if (session == null) return 0;
    var sum = 0;
    for (final r in session.records) {
      sum += r.net;
    }
    return max(0, sum);
  }

  static FameAward award(RunState run, {required bool success}) {
    final session = run.session;
    return FameAward(
      fromGold: (earnedGold(session) * goldRate).floor(),
      fromLevel: (session?.bestDeliveredLevel ?? 0) * perLevel,
      fromHearts: max(0, run.reputation) * perHeart,
      clearBonus: success ? clearBonus : 0,
    );
  }
}

/// 판을 넘어 남는 기록. 바뀌면 듣는 쪽(화면, 자동 저장)에 알린다.
class Profile extends ChangeNotifier {
  Profile();

  bool _notifyQueued = false;

  /// 바뀐 것을 알린다. 화면을 그리는 도중(결과 화면이 열릴 때 명성을 더하는 등)에
  /// 불려도 괜찮게, 지금 하는 일이 끝난 다음 차례에 한 번만 알린다.
  @override
  void notifyListeners() {
    if (_notifyQueued) return;
    _notifyQueued = true;
    scheduleMicrotask(() {
      _notifyQueued = false;
      super.notifyListeners();
    });
  }

  /// 지금 가진 명성.
  int fame = 0;

  /// 지금까지 얻은 명성 합(쓴 것 포함).
  int totalFame = 0;

  /// 끝낸 판 수와 깬 판 수.
  int runsFinished = 0;
  int runsCleared = 0;

  /// 튜토리얼(23단계: 첫 판 손님 3명이 한 줄씩 가르침)을 이미 봤는지.
  /// 옛 저장 파일에는 이 값이 없으니, 판을 한 번이라도 끝냈으면 본 것으로 친다.
  bool tutorialDone = false;

  /// 새 판을 튜토리얼 판으로 열지. 아직 안 봤을 때만.
  bool get wantsTutorial => !tutorialDone;

  /// 튜토리얼을 봤다고 적는다(첫날 마감이나 판이 끝날 때).
  void markTutorialDone() {
    if (tutorialDone) return;
    tutorialDone = true;
    notifyListeners(); // 자동 저장이 듣고 기기에 남긴다.
  }

  /// 설정의 "튜토리얼 다시 보기": 다음 새 판에서 다시 가르친다.
  void resetTutorial() {
    if (!tutorialDone) return;
    tutorialDone = false;
    notifyListeners();
  }

  /// 영구 강화 단계.
  final Map<Upgrade, int> _upgrades = {};

  /// 명성으로 해금한 부적 id(처음 열린 15종은 넣지 않는다).
  final Set<String> _unlockedCharms = {};

  /// 가진 치장 id(기본 치장은 넣지 않아도 가진 것으로 본다).
  final Set<String> _ownedCosmetics = {};

  /// 종류마다 입힌 치장 id. 없으면 기본(무기 외형·벽 장식은 "없음").
  final Map<CosmeticKind, String> _equipped = {};

  /// 무기 외형은 무기 종류마다 따로 입힌다.
  final Set<String> _equippedSkins = {};

  int upgradeLevel(Upgrade u) => _upgrades[u] ?? 0;
  Set<String> get unlockedCharms => Set.unmodifiable(_unlockedCharms);

  bool owns(Cosmetic c) =>
      c.source == CosmeticSource.starter || _ownedCosmetics.contains(c.id);

  bool isEquipped(Cosmetic c) => c.kind == CosmeticKind.weaponSkin
      ? _equippedSkins.contains(c.id)
      : equippedId(c.kind) == c.id;

  /// [kind]에 입힌 치장 id. 기본이면 그 종류의 기본 id, 벽 장식은 없으면 null.
  String? equippedId(CosmeticKind kind) {
    final id = _equipped[kind];
    if (id != null) return id;
    for (final c in Cosmetics.starters) {
      if (c.kind == kind) return c.id;
    }
    return null;
  }

  Cosmetic? equipped(CosmeticKind kind) => Cosmetics.byId(equippedId(kind));

  /// 무기 외형 id들.
  Set<String> get equippedSkins => Set.unmodifiable(_equippedSkins);

  // ───────────────────── 판 끝 ─────────────────────

  /// 판이 끝났을 때 한 번 부른다. 명성을 더하고 그 내역을 돌려준다.
  FameAward finishRun(RunState run, {required bool success}) {
    final base = FameRules.award(run, success: success);
    // 도감(21단계): 이 판에서 만난 손님·납품한 무기·가져 본 부적·사건을 더한다.
    final update = codex.recordRun(run);
    final award = FameAward(
      fromGold: base.fromGold,
      fromLevel: base.fromLevel,
      fromHearts: base.fromHearts,
      clearBonus: base.clearBonus,
      codex: update,
    );
    runsFinished++;
    if (success) runsCleared++;
    addFame(award.total + update.fameBonus);
    if (update.fameBonus == 0 && award.total == 0 && !update.isEmpty) {
      notifyListeners(); // 명성은 그대로여도 도감이 바뀌었으니 저장한다.
    }
    return award;
  }

  /// 도감 기록(21단계).
  final Codex codex = Codex();

  /// 명성을 더한다(판 끝, 결과 화면의 명성 2배 광고, 도감 보너스 등).
  void addFame(int amount) {
    if (amount <= 0) return;
    fame += amount;
    totalFame += amount;
    notifyListeners();
  }

  // ───────────────────── 명성 상점 ─────────────────────

  BuyResult buyUpgrade(Upgrade u) {
    final cost = u.nextCost(upgradeLevel(u));
    if (cost == null) return BuyResult.maxed;
    if (fame < cost) return BuyResult.notEnoughFame;
    fame -= cost;
    _upgrades[u] = upgradeLevel(u) + 1;
    notifyListeners();
    return BuyResult.ok;
  }

  /// 부적 해금 값(명성): 일반 20 · 희귀 40 · 에픽 60 · 전설 90 (docs/CHARMS.md 3절).
  static int unlockCost(CharmRarity rarity) => switch (rarity) {
    CharmRarity.common => 20,
    CharmRarity.rare => 40,
    CharmRarity.epic => 60,
    CharmRarity.legendary => 90,
  };

  bool isCharmUnlocked(Charm charm) =>
      charm.startsUnlocked || _unlockedCharms.contains(charm.id);

  BuyResult unlockCharm(Charm charm) {
    if (isCharmUnlocked(charm)) return BuyResult.alreadyOwned;
    final cost = unlockCost(charm.rarity);
    if (fame < cost) return BuyResult.notEnoughFame;
    fame -= cost;
    _unlockedCharms.add(charm.id);
    notifyListeners();
    return BuyResult.ok;
  }

  BuyResult buyCosmetic(Cosmetic c) {
    if (owns(c)) return BuyResult.alreadyOwned;
    if (!c.forSale) return BuyResult.notForSale;
    if (fame < c.price) return BuyResult.notEnoughFame;
    fame -= c.price;
    _ownedCosmetics.add(c.id);
    notifyListeners();
    return BuyResult.ok;
  }

  /// 조건을 채워 얻는 치장(하드 첫 클리어, 무한 모드 처음 달성)을 준다. 새로 받았으면 true.
  bool grantCosmetic(Cosmetic c) {
    if (owns(c)) return false;
    _ownedCosmetics.add(c.id);
    notifyListeners();
    return true;
  }

  /// 가진 치장을 입힌다. 입힌 무기 외형·벽 장식을 다시 누르면 벗는다. 입혔으면 true.
  bool toggleEquip(Cosmetic c) {
    if (!owns(c)) return false;
    if (c.kind == CosmeticKind.weaponSkin) {
      if (!_equippedSkins.remove(c.id)) _equippedSkins.add(c.id);
    } else if (c.kind == CosmeticKind.wall && _equipped[c.kind] == c.id) {
      _equipped.remove(c.kind);
    } else {
      _equipped[c.kind] = c.id;
    }
    notifyListeners();
    return true;
  }

  // ───────────────────── 판에 적용 ─────────────────────

  /// 새 판에 적용할 영구 강화와 해금. [catalog]는 부적 목록(처음 열린 것 + 해금한 것).
  RunPerks perksFor(CharmCatalog catalog) => RunPerks(
    startGoldBonus: 20 * upgradeLevel(Upgrade.vault),
    extraSlots: upgradeLevel(Upgrade.shelf),
    extraHearts: upgradeLevel(Upgrade.trustedSign),
    successBonus: min(3, upgradeLevel(Upgrade.trainedHand)),
    freeRefresh: upgradeLevel(Upgrade.merchantFriend) > 0,
    unlockedCharmIds: {
      for (final c in catalog.charms)
        if (isCharmUnlocked(c)) c.id,
    },
  );

  /// 시작 부적 고르기를 샀는지.
  bool get canPickStarter => upgradeLevel(Upgrade.starterPick) > 0;

  /// 시작 부적 후보: 해금한 일반 부적 중 무작위 3장.
  List<Charm> starterChoices(CharmCatalog catalog, Random random) {
    final pool = [
      for (final c in catalog.charms)
        if (c.rarity == CharmRarity.common && isCharmUnlocked(c)) c,
    ]..shuffle(random);
    return pool.take(3).toList();
  }

  // ───────────────────── 저장 ─────────────────────

  static const int version = 1;

  Map<String, Object?> toSave() => {
    'version': version,
    'fame': fame,
    'totalFame': totalFame,
    'runsFinished': runsFinished,
    'runsCleared': runsCleared,
    'upgrades': {for (final e in _upgrades.entries) e.key.name: e.value},
    'unlockedCharms': _unlockedCharms.toList(),
    'ownedCosmetics': _ownedCosmetics.toList(),
    'equipped': {for (final e in _equipped.entries) e.key.name: e.value},
    'equippedSkins': _equippedSkins.toList(),
    'codex': codex.toSave(),
    'tutorialDone': tutorialDone,
  };

  /// 저장 값을 되살린다. 모르는 이름(빠진 강화·치장)은 건너뛴다.
  void loadSave(Map<String, Object?> json) {
    int i(String k) => (json[k] as num?)?.toInt() ?? 0;
    fame = i('fame');
    totalFame = i('totalFame');
    runsFinished = i('runsFinished');
    runsCleared = i('runsCleared');
    // 값이 없는 옛 저장 파일: 판을 끝낸 적이 있으면 이미 익숙한 사람으로 본다.
    tutorialDone = (json['tutorialDone'] as bool?) ?? runsFinished > 0;
    codex.loadSave((json['codex'] as Map?)?.cast<String, Object?>());
    _upgrades.clear();
    for (final e in ((json['upgrades'] as Map?) ?? const {}).entries) {
      final u = Upgrade.values.asNameMap()[e.key];
      if (u != null) _upgrades[u] = min(u.maxLevel, (e.value as num).toInt());
    }
    _unlockedCharms
      ..clear()
      ..addAll(((json['unlockedCharms'] as List?) ?? const []).cast<String>());
    _ownedCosmetics
      ..clear()
      ..addAll([
        for (final id in (json['ownedCosmetics'] as List?) ?? const [])
          if (Cosmetics.byId(id as String) != null) id,
      ]);
    _equipped.clear();
    for (final e in ((json['equipped'] as Map?) ?? const {}).entries) {
      final kind = CosmeticKind.values.asNameMap()[e.key];
      final c = Cosmetics.byId(e.value as String?);
      if (kind != null && c != null && c.kind == kind && owns(c)) {
        _equipped[kind] = c.id;
      }
    }
    _equippedSkins
      ..clear()
      ..addAll([
        for (final id in (json['equippedSkins'] as List?) ?? const [])
          if (Cosmetics.byId(id as String) case final Cosmetic c
              when owns(c) && c.kind == CosmeticKind.weaponSkin)
            id,
      ]);
    notifyListeners();
  }

  /// 처음 상태로(테스트).
  void reset() {
    fame = totalFame = runsFinished = runsCleared = 0;
    tutorialDone = false;
    _upgrades.clear();
    _unlockedCharms.clear();
    _ownedCosmetics.clear();
    _equipped.clear();
    _equippedSkins.clear();
    codex.reset();
    notifyListeners();
  }
}
