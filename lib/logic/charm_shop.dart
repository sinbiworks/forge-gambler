// 부적 상점(10단계): 하루 정산 다음에 들러 골드로 부적을 사고판다.
//
// 순수 Dart 코드라 Flutter 없이 돌아간다. 규칙은 docs/CHARMS.md 1절을 따른다.
//
// 모드마다 상점 규칙이 다르다(일반·하드: 해금한 부적 고정 진열, 칸이 꽉 차면 팔아서 비우기 /
// 무한: 무작위 진열과 새로고침, 꽉 차면 버리고 교체 / 하드: 살 때마다 제약).
// 그래서 "무엇을 진열하고, 값이 얼마고, 팔 수 있는지"를 [ShopRules]라는 작은 규칙 객체로
// 나눴다. 10단계는 일반 모드 규칙([NormalShopRules])과 팔기를 만들고,
// 17단계(하드 제약)와 18단계(무한 무작위 진열)가 규칙 객체를 하나씩 더하면 된다.
//
// 상점([CharmShop])은 규칙과 영업 상태([ForgeSession])를 이어 주는 일만 한다:
// 골드가 되는지, 칸이 남는지, 망치질 밑천이 남는지 확인하고 골드를 옮긴다.

import 'dart:math';

import 'charm.dart';
import 'forge_session.dart';

/// 칸(5칸)이 꽉 찼을 때 새 부적을 어떻게 사는지.
enum FullSlotPolicy {
  /// 살 수 없다. 가진 부적을 먼저 팔아서 칸을 비워야 한다(일반·하드 모드).
  sellFirst,

  /// 사는 순간 가진 부적 하나를 골라 버린다(무한 모드, 18단계에서 쓴다).
  discardOnBuy,
}

/// 모드별 상점 규칙. 진열, 값, 되팔 값, 칸이 꽉 찼을 때의 방식을 정한다.
abstract class ShopRules {
  const ShopRules();

  /// 칸이 꽉 찼을 때의 방식.
  FullSlotPolicy get fullSlotPolicy;

  /// 가진 부적을 팔 수 있는지.
  bool get canSell;

  /// 상점에 놓을 부적. [unlocked]는 해금한 부적, [owned]는 지금 가진 부적.
  /// 가진 부적도 목록에 남겨 두고 화면이 '가지고 있음'으로 막는다.
  List<Charm> stock({
    required List<Charm> unlocked,
    required List<Charm> owned,
    required int day,
  });

  /// [charm]의 값(골드).
  int priceOf(Charm charm) => charm.rarity.price;

  /// 산 값이 [paid]골드인 부적을 팔 때 돌려받는 골드.
  int sellPriceFor(int paid) => paid ~/ 2;

  /// 부적을 살 때 제약(대가)이 붙는지. 하드 모드만 true(17단계).
  bool get cursesOnBuy => false;

  /// 날마다 무작위로 진열하는지(무한 모드, 18단계). 그러면 [CharmShop]이 진열을 굴려
  /// 기억해 두고, [stock] 대신 [rollStock]을 쓴다. 새로고침도 이때만 된다.
  bool get randomStock => false;

  /// 무작위 진열 한 번에 [unlocked] 중 [owned]를 뺀 부적을 골라 돌려준다.
  /// 무작위 진열이 아닌 규칙은 [stock]과 같다.
  List<Charm> rollStock(
    Random random, {
    required List<Charm> unlocked,
    required List<Charm> owned,
    required int day,
  }) => stock(unlocked: unlocked, owned: owned, day: day);

  /// 그날 [count]번째(0부터) 새로고침 값. 새로고침이 없는 규칙은 null.
  int? refreshCost(int count) => null;
}

/// 일반 모드 상점: 해금한 부적 전부를 고정 목록으로 진열하고(등급 순서),
/// 값은 등급대로(일반 30 · 희귀 60 · 에픽 100 · 전설 150골드), 칸이 꽉 차면 팔아서 비운다.
/// 판 값은 산 값의 절반이다.
///
/// 하드 모드도 진열과 값은 같다. 살 때 붙는 제약은 17단계에서 이 규칙을 감싸 더한다.
class NormalShopRules extends ShopRules {
  const NormalShopRules();

  @override
  FullSlotPolicy get fullSlotPolicy => FullSlotPolicy.sellFirst;

  @override
  bool get canSell => true;

  @override
  List<Charm> stock({
    required List<Charm> unlocked,
    required List<Charm> owned,
    required int day,
  }) {
    // 등급(일반 → 희귀 → 에픽 → 전설) 순서로, 같은 등급 안에서는 charms.json 순서 그대로.
    final list = List.of(unlocked);
    final order = {for (final (i, c) in unlocked.indexed) c.id: i};
    list.sort((a, b) {
      final r = a.rarity.index.compareTo(b.rarity.index);
      return r != 0 ? r : order[a.id]!.compareTo(order[b.id]!);
    });
    return list;
  }
}

/// 하드 모드 상점(17단계): 진열·값·팔기는 일반 모드와 같고, 부적을 살 때마다 제약 하나가 붙는다.
/// 어떤 제약이 붙을지는 [CharmShop.curseOffer]가 카드마다 미리 정해 보여 준다.
class HardShopRules extends NormalShopRules {
  const HardShopRules();

  @override
  bool get cursesOnBuy => true;
}

/// 무한 모드 상점(18단계, docs/CHARMS.md 1·5절):
/// - 매일 해금한 부적 중 가진 것을 뺀 4장을 등급 비율대로 무작위로 진열한다.
///   비율(처음 값): 일반 55 · 희귀 28 · 에픽 12 · 전설 5%, 10일째부터 47 · 28 · 16 · 9%.
/// - 새로고침: 10골드, 하루 안에서 누를 때마다 +10골드.
/// - 칸이 꽉 차면 사는 순간 가진 부적 하나를 골라 버린다(돌려받는 골드 없음).
///   팔기도 그대로 된다(산 값의 절반).
class EndlessShopRules extends NormalShopRules {
  const EndlessShopRules();

  /// 한 번에 진열하는 장수.
  static const int displayCount = 4;

  /// 첫 새로고침 값과, 같은 날 누를 때마다 오르는 값.
  static const int refreshBase = 10;
  static const int refreshStep = 10;

  /// [day]일째 등급 비율(일반 · 희귀 · 에픽 · 전설, 합 100).
  static List<int> rarityWeights(int day) =>
      day >= 10 ? const [47, 28, 16, 9] : const [55, 28, 12, 5];

  @override
  FullSlotPolicy get fullSlotPolicy => FullSlotPolicy.discardOnBuy;

  @override
  bool get randomStock => true;

  @override
  int? refreshCost(int count) => refreshBase + refreshStep * count;

  @override
  List<Charm> rollStock(
    Random random, {
    required List<Charm> unlocked,
    required List<Charm> owned,
    required int day,
  }) {
    final ownedIds = {for (final c in owned) c.id};
    // 등급별 후보(가진 부적은 뺀다).
    final pools = {
      for (final r in CharmRarity.values)
        r: unlocked
            .where((c) => c.rarity == r && !ownedIds.contains(c.id))
            .toList(),
    };
    final weights = rarityWeights(day);
    final picked = <Charm>[];
    while (picked.length < displayCount) {
      // 후보가 남은 등급만 놓고 비율을 다시 나눈다(전설을 다 가졌으면 나머지 등급에서).
      final live = [
        for (final r in CharmRarity.values)
          if (pools[r]!.isNotEmpty) r,
      ];
      if (live.isEmpty) break;
      final total = live.fold(0, (sum, r) => sum + weights[r.index]);
      var roll = random.nextInt(total);
      var rarity = live.last;
      for (final r in live) {
        if (roll < weights[r.index]) {
          rarity = r;
          break;
        }
        roll -= weights[r.index];
      }
      final pool = pools[rarity]!;
      picked.add(pool.removeAt(random.nextInt(pool.length)));
    }
    return picked;
  }
}

/// 사기를 눌렀을 때의 결과.
enum BuyResult {
  bought(''),
  alreadyOwned('이미 가지고 있어요'),
  notEnoughGold('골드가 모자라요'),
  needReserve('망치질할 돈은 남겨야 해요'),
  slotsFull('칸이 꽉 찼어요. 내 부적을 눌러 팔면 칸이 비어요'),
  brokenSlot('깨진 슬롯이 칸 하나를 잠가요. 칸이 두 개 비어 있어야 살 수 있어요'),
  notInStock('지금 상점에 없는 부적이에요'),
  noSession('아직 영업을 시작하지 않았어요');

  const BuyResult(this.message);

  /// 화면에 띄울 한 줄 안내.
  final String message;
}

/// 한 판 동안 쓰는 부적 상점.
///
/// 산 값을 부적마다 기억해 두었다가, 팔 때 그 값의 절반을 돌려준다.
/// (값이 바뀌는 부적·제약이 생겨도 '산 값의 절반'이 지켜지게.)
class CharmShop {
  CharmShop({
    required this.catalog,
    this.rules = const NormalShopRules(),
    Random? random,
  }) : _random = random ?? Random();

  final CharmCatalog catalog;
  final ShopRules rules;
  final Random _random;

  // ───────────────────────── 하드 모드 제약 진열(17단계) ─────────────────────────
  //
  // 카드마다 붙을 제약을 미리 정해 두고, 같은 날 상점에 있는 동안은 바꾸지 않는다
  // (나갔다 와도 같은 날이면 그대로라, 껐다 켜서 다시 뽑을 수 없다).
  // 다른 카드의 부적을 사서 그 제약을 이미 받게 되면, 그 카드만 새로 뽑는다.

  int _curseDay = 0;
  final Map<String, String?> _curseOffers = {}; // 부적 id → 제약 id(없으면 대가 없음)

  /// 저장용: 제약을 정한 날과 카드별 제약.
  Map<String, Object?> curseOffersToSave() => {
    'day': _curseDay,
    'offers': Map.of(_curseOffers),
  };

  /// 저장해 둔 카드별 제약을 되살린다.
  void restoreCurseOffers(Map<String, Object?>? json) {
    if (json == null) return;
    _curseDay = (json['day'] as num?)?.toInt() ?? 0;
    _curseOffers
      ..clear()
      ..addAll({
        for (final e in ((json['offers'] as Map?) ?? const {}).entries)
          e.key as String: e.value as String?,
      });
  }

  /// [charm]을 [day]일째에 사면 붙는 제약. 하드 모드가 아니거나, 남은 제약이 없으면 null.
  ///
  /// 부적 등급에 맞는 무게에서 무작위로 고르고, 그 무게의 제약을 이미 다 받았으면
  /// 한 단계 가벼운 무게에서 고른다(전부 받았으면 대가 없이 산다). docs/CHARMS.md 4절.
  Curse? curseOffer(ForgeSession? session, Charm charm, {int day = 1}) {
    if (!rules.cursesOnBuy || catalog.curses.isEmpty) return null;
    if (day != _curseDay) {
      _curseDay = day;
      _curseOffers.clear();
    }
    final owned = session?.charms;
    if (_curseOffers.containsKey(charm.id)) {
      final id = _curseOffers[charm.id];
      if (id == null) return null; // 정할 때 남은 제약이 없었다(대가 없음).
      final curse = catalog.curseById(id);
      // 아직 받지 않은 제약이면 그대로 보여 준다. 이미 받았으면 아래에서 새로 뽑는다.
      if (curse != null && (owned == null || !owned.hasCurse(id))) return curse;
    }
    final picked = _pickCurse(charm.rarity, owned);
    _curseOffers[charm.id] = picked?.id;
    return picked;
  }

  Curse? _pickCurse(CharmRarity rarity, CharmLoadout? owned) {
    for (var w = CurseWeight.forRarity(rarity).index; w >= 0; w--) {
      final pool = catalog.curses
          .where((c) => c.weight.index == w)
          .where((c) => owned == null || !owned.hasCurse(c.id))
          .toList();
      if (pool.isNotEmpty) return pool[_random.nextInt(pool.length)];
    }
    return null;
  }

  /// 해금한 부적 id. null이면 처음부터 열린 부적([CharmCatalog.startingUnlocked]).
  /// 명성 상점(16단계)이 해금 목록을 넘겨준다.
  Set<String>? unlockedIds;

  /// 부적 id → 산 값. 상점을 거치지 않고 받은 부적(테스트 등)은 없다.
  final Map<String, int> _paid = {};

  /// 저장용: 부적 id → 산 값(자동 저장, 14단계).
  Map<String, int> get paidPrices => Map.unmodifiable(_paid);

  /// 저장해 둔 산 값을 되살린다.
  void restorePaid(Map<String, int> paid) {
    _paid
      ..clear()
      ..addAll(paid);
  }

  /// 해금한 부적.
  List<Charm> get unlocked {
    final ids = unlockedIds;
    if (ids == null) return catalog.startingUnlocked;
    return catalog.charms.where((c) => ids.contains(c.id)).toList();
  }

  /// 오늘 진열. [session]이 null이면 가진 부적이 없는 것으로 본다.
  /// 무한 모드는 그날 처음 볼 때 무작위로 굴려 두고, 새로고침 전까지 그대로 쓴다
  /// (산 부적도 진열에 남아 '보유'로 보인다).
  List<Charm> stock(ForgeSession? session, {int day = 1}) {
    final owned = session?.charms.charms ?? const <Charm>[];
    if (!rules.randomStock) {
      return rules.stock(unlocked: unlocked, owned: owned, day: day);
    }
    if (_rolledDay != day || _rolled == null) {
      _rolledDay = day;
      _refreshes = 0;
      _roll(owned, day);
    }
    return [
      for (final id in _rolled!)
        if (catalog.byId(id) case final Charm c) c,
    ];
  }

  void _roll(List<Charm> owned, int day) {
    _rolled = [
      for (final c in rules.rollStock(
        _random,
        unlocked: unlocked,
        owned: owned,
        day: day,
      ))
        c.id,
    ];
  }

  // ───────────────────────── 무한 모드 진열·새로고침(18단계) ─────────────────────────

  int _rolledDay = 0;
  List<String>? _rolled; // 오늘 굴린 진열(부적 id)
  int _refreshes = 0; // 오늘 새로고침한 횟수

  /// 지금 새로고침 값. 새로고침이 없는 모드면 null.
  int? refreshCostNow({int day = 1}) {
    if (!rules.randomStock) return null;
    return rules.refreshCost(_rolledDay == day ? _refreshes : 0);
  }

  /// 진열을 새로 굴린다(골드를 낸다). 못 하면 그 까닭.
  BuyResult refresh(ForgeSession? session, {int day = 1}) {
    if (session == null) return BuyResult.noSession;
    stock(session, day: day); // 오늘 진열이 없으면 먼저 만든다.
    final cost = refreshCostNow(day: day);
    if (cost == null) return BuyResult.notInStock;
    if (session.gold < cost) return BuyResult.notEnoughGold;
    if (session.gold - cost < session.cheapestHammerCost) {
      return BuyResult.needReserve;
    }
    session.changeGold(-cost);
    _refreshes++;
    _roll(session.charms.charms, day);
    return BuyResult.bought;
  }

  /// 저장용: 무작위 진열(날, 부적 id, 새로고침 횟수).
  Map<String, Object?> rolledToSave() => {
    'day': _rolledDay,
    'ids': _rolled,
    'refreshes': _refreshes,
  };

  /// 저장해 둔 무작위 진열을 되살린다.
  void restoreRolled(Map<String, Object?>? json) {
    if (json == null) return;
    _rolledDay = (json['day'] as num?)?.toInt() ?? 0;
    final ids = json['ids'] as List?;
    _rolled = ids?.cast<String>().toList();
    _refreshes = (json['refreshes'] as num?)?.toInt() ?? 0;
  }

  /// [charm]의 값. [session]의 부적이 값을 깎으면(상인의 저울 -20%) 깎은 값.
  int priceOf(Charm charm, [ForgeSession? session]) {
    final base = rules.priceOf(charm);
    final discount = session?.charms.shopDiscountPercent ?? 0;
    // 할인이 음수면 바가지 상인(하드 모드 제약)이라 값이 오른다.
    if (discount == 0) return base;
    return (base * (100 - discount) / 100).round();
  }

  /// 가진 [charm]을 팔면 받는 골드. 산 기록이 없으면 지금 값의 절반으로 친다.
  int sellPriceOf(Charm charm) =>
      rules.sellPriceFor(_paid[charm.id] ?? priceOf(charm));

  /// [charm]을 지금 살 수 있는지(사지는 않는다). 화면이 버튼을 켜고 끌 때 쓴다.
  BuyResult check(ForgeSession? session, Charm charm, {int day = 1}) {
    if (session == null) return BuyResult.noSession;
    if (session.charms.has(charm.id)) return BuyResult.alreadyOwned;
    if (!stock(session, day: day).any((c) => c.id == charm.id)) {
      return BuyResult.notInStock;
    }
    final price = priceOf(charm, session);
    if (session.gold < price) return BuyResult.notEnoughGold;
    // 다 사고 나서도 가장 싼 망치질 한 번은 할 수 있어야 한다.
    // 안 그러면 다음 날 영업을 못 해서 판이 바로 끝난다(기획안에 없어서 정한 규칙).
    if (session.gold - price < session.cheapestHammerCost) {
      return BuyResult.needReserve;
    }
    if (session.charms.isFull &&
        rules.fullSlotPolicy == FullSlotPolicy.sellFirst) {
      return BuyResult.slotsFull;
    }
    // 깨진 슬롯: 사는 순간 칸 하나가 잠기므로, 산 부적까지 넣을 자리가 남아야 한다.
    final curse = curseOffer(session, charm, day: day);
    if (curse != null) {
      var lock = 0;
      for (final e in curse.effects) {
        if (e.type == CharmEffectType.lockSlot) lock += e.intParam('count', 1);
      }
      if (lock > 0 &&
          session.charms.charms.length + 1 > session.charms.openSlots - lock) {
        return BuyResult.brokenSlot;
      }
    }
    return BuyResult.bought;
  }

  /// [charm]을 산다. 무한 모드처럼 칸이 꽉 차면 버리는 규칙이면 [discardIndex]번 칸을
  /// 버리고 넣는다(돌려받는 골드 없음).
  BuyResult buy(
    ForgeSession? session,
    Charm charm, {
    int day = 1,
    int? discardIndex,
  }) {
    final result = check(session, charm, day: day);
    if (result != BuyResult.bought) return result;
    final s = session!;
    if (s.charms.isFull) {
      // 여기 오면 discardOnBuy 규칙이다(sellFirst는 check에서 막힌다).
      if (discardIndex == null) return BuyResult.slotsFull;
      final dropped = s.removeCharmAt(discardIndex);
      _paid.remove(dropped.id);
    }
    // 값은 넣기 전에 정한다(상인의 저울을 사는 순간 자기 값이 깎이지 않게).
    final price = priceOf(charm, s);
    // 하드 모드: 넣기 전에 붙을 제약을 정해 둔다(넣은 뒤엔 진열이 바뀔 수 있어서).
    final curse = curseOffer(s, charm, day: day);
    if (!s.addCharm(charm)) return BuyResult.slotsFull;
    s.changeGold(-price);
    _paid[charm.id] = price;
    if (curse != null) s.addCurse(curse);
    return BuyResult.bought;
  }

  /// [index]번 칸의 부적을 판다. 받은 골드를 돌려준다. 팔 수 없으면 null.
  int? sell(ForgeSession? session, int index) {
    if (session == null || !rules.canSell) return null;
    if (index < 0 || index >= session.charms.charms.length) return null;
    final charm = session.charms.charms[index];
    final gold = sellPriceOf(charm);
    session.removeCharmAt(index);
    session.changeGold(gold);
    _paid.remove(charm.id);
    return gold;
  }
}
