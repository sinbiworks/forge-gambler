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

/// 사기를 눌렀을 때의 결과.
enum BuyResult {
  bought(''),
  alreadyOwned('이미 가지고 있어요'),
  notEnoughGold('골드가 모자라요'),
  needReserve('망치질할 돈은 남겨야 해요'),
  slotsFull('칸이 꽉 찼어요. 내 부적을 눌러 팔면 칸이 비어요'),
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
  CharmShop({required this.catalog, this.rules = const NormalShopRules()});

  final CharmCatalog catalog;
  final ShopRules rules;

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
  List<Charm> stock(ForgeSession? session, {int day = 1}) => rules.stock(
    unlocked: unlocked,
    owned: session?.charms.charms ?? const [],
    day: day,
  );

  /// [charm]의 값. [session]의 부적이 값을 깎으면(상인의 저울 -20%) 깎은 값.
  int priceOf(Charm charm, [ForgeSession? session]) {
    final base = rules.priceOf(charm);
    final discount = session?.charms.shopDiscountPercent ?? 0;
    if (discount <= 0) return base;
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
    if (!s.addCharm(charm)) return BuyResult.slotsFull;
    s.changeGold(-price);
    _paid[charm.id] = price;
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
