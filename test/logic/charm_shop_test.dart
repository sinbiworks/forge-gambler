// 부적 상점 테스트(10단계). 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/charm_shop_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/charm_shop.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

Charm charm(String id) => catalog.byId(id)!;

/// 골드 [gold]를 들고, 부적 [ids]를 끼운 영업 상태(주문 없음: 하루 정산 뒤 상점에 온 상태).
ForgeSession sessionWith({int gold = 500, List<String> ids = const []}) {
  final s = ForgeSession(
    EnhanceEngine(
      EnhanceTable.fromJson(
        jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
            as Map<String, dynamic>,
      ),
      seed: 1,
    ),
    startGold: gold,
  );
  for (final id in ids) {
    expect(s.addCharm(charm(id)), isTrue, reason: id);
  }
  return s;
}

RunState runWith({int gold = 500, List<String> ids = const []}) => RunState()
  ..charmCatalog = catalog
  ..session = sessionWith(gold: gold, ids: ids);

void main() {
  group('진열(일반 모드)', () {
    test('처음부터 열린 부적 15장이 모두, 일반 → 희귀 → 전설 순서로 놓인다', () {
      final run = runWith();
      final stock = run.shopStock();
      expect(stock, hasLength(catalog.startingUnlocked.length));
      expect(stock, hasLength(15));
      final ranks = stock.map((c) => c.rarity.index).toList();
      expect(ranks, List.of(ranks)..sort());
    });

    test('날이 바뀌어도 진열은 같다(고정 목록), 가진 부적도 목록에 남는다', () {
      final run = runWith(ids: ['cat_paw']);
      final day1 = run.shopStock().map((c) => c.id).toList();
      run.nextDay();
      expect(run.shopStock().map((c) => c.id).toList(), day1);
      expect(day1, contains('cat_paw'));
      expect(run.canBuy(charm('cat_paw')), BuyResult.alreadyOwned);
    });

    test('locked 부적은 해금 전까지 나오지 않고, 해금 목록을 주면 그것만 나온다', () {
      final locked = CharmCatalog.fromJson({
        'charms': [
          {
            'id': 'a',
            'name': '가',
            'glyph': '가',
            'rarity': 'common',
            'text': '',
            'effects': <Object>[],
          },
          {
            'id': 'b',
            'name': '나',
            'glyph': '나',
            'rarity': 'rare',
            'text': '',
            'effects': <Object>[],
            'locked': true,
          },
        ],
      });
      final shop = CharmShop(catalog: locked);
      expect(shop.stock(null).map((c) => c.id), ['a']);
      shop.unlockedIds = {'a', 'b'};
      expect(shop.stock(null).map((c) => c.id), ['a', 'b']);
    });
  });

  group('사기', () {
    test('값은 등급대로: 일반 30, 희귀 60, 에픽 100, 전설 150골드', () {
      final shop = runWith().shop!;
      expect(shop.priceOf(charm('charcoal')), 30);
      expect(shop.priceOf(charm('gambler_dice')), 60);
      expect(shop.priceOf(charm('red_moon')), 100);
      expect(shop.priceOf(charm('phoenix_ash')), 150);
    });

    test('사면 골드가 줄고 내 부적 칸에 들어간다', () {
      final run = runWith(gold: 100);
      expect(run.buyCharm(charm('charcoal')), BuyResult.bought);
      expect(run.gold, 70);
      expect(run.session!.charms.has('charcoal'), isTrue);
      // 같은 부적은 두 장 못 산다.
      expect(run.buyCharm(charm('charcoal')), BuyResult.alreadyOwned);
      expect(run.gold, 70);
    });

    test('골드가 모자라면 못 사고, 망치질 밑천(2골드)은 남겨야 한다', () {
      final poor = runWith(gold: 29);
      expect(poor.buyCharm(charm('charcoal')), BuyResult.notEnoughGold);

      final exact = runWith(gold: 30);
      expect(exact.buyCharm(charm('charcoal')), BuyResult.needReserve);
      expect(exact.gold, 30);

      final enough = runWith(gold: 32);
      expect(enough.buyCharm(charm('charcoal')), BuyResult.bought);
      expect(enough.gold, 2);
      expect(enough.session!.isBroke, isFalse);
    });

    test('칸이 꽉 차면 살 수 없다(팔아서 비워야 함)', () {
      final run = runWith(
        ids: [
          'charcoal',
          'true_anvil',
          'cat_paw',
          'regular_ledger',
          'cold_bucket',
        ],
      );
      expect(run.buyCharm(charm('gambler_dice')), BuyResult.slotsFull);
      expect(run.gold, 500);
      expect(run.session!.charms.charms, hasLength(5));
    });

    test('영업 상태가 없으면 살 수 없다', () {
      final run = RunState()..charmCatalog = catalog;
      expect(run.buyCharm(charm('charcoal')), BuyResult.noSession);
    });
  });

  group('팔기', () {
    test('산 값의 절반을 돌려받고 칸이 빈다', () {
      final run = runWith(gold: 500);
      run.buyCharm(charm('phoenix_ash')); // 전설 150
      expect(run.gold, 350);
      expect(run.sellCharm(0), 75);
      expect(run.gold, 425);
      expect(run.session!.charms.charms, isEmpty);
    });

    test('꽉 찬 칸에서 하나 팔면 새 부적을 살 수 있다', () {
      final run = runWith(
        ids: [
          'charcoal',
          'true_anvil',
          'cat_paw',
          'regular_ledger',
          'cold_bucket',
        ],
      );
      expect(run.sellCharm(1), 15); // 정 맞은 모루(일반, 상점 밖에서 받음 → 30의 절반)
      expect(run.buyCharm(charm('gambler_dice')), BuyResult.bought);
      expect(run.session!.charms.has('true_anvil'), isFalse);
      expect(run.session!.charms.has('gambler_dice'), isTrue);
      expect(run.gold, 500 + 15 - 60);
    });

    test('판 부적은 다시 제값을 내고 사야 한다', () {
      final run = runWith(gold: 200);
      run.buyCharm(charm('charcoal'));
      run.sellCharm(0);
      expect(run.gold, 185);
      run.buyCharm(charm('charcoal'));
      expect(run.gold, 155);
    });

    test('없는 칸은 팔 수 없다', () {
      final run = runWith();
      expect(run.sellCharm(0), isNull);
      expect(run.sellCharm(-1), isNull);
    });

    test('정 맞은 모루를 팔면 퍼펙트 폭도 원래대로 돌아온다', () {
      final run = runWith(ids: ['true_anvil']);
      final widened = run.session!.timing.zones;
      run.sellCharm(0);
      expect(run.session!.timing.zones, isNot(same(widened)));
      expect(run.session!.charms.perfectWidthFactor, 1);
    });
  });

  group('모드별 규칙', () {
    test('모드별 규칙: 일반·하드는 팔아서 비우기, 무한은 버리고 사기(17·18단계)', () {
      final normal = RunState.shopRulesFor(RunMode.normal);
      final hard = RunState.shopRulesFor(RunMode.hard);
      final endless = RunState.shopRulesFor(RunMode.endless);
      expect(normal.fullSlotPolicy, FullSlotPolicy.sellFirst);
      expect(hard.fullSlotPolicy, FullSlotPolicy.sellFirst);
      expect(endless.fullSlotPolicy, FullSlotPolicy.discardOnBuy);
      for (final r in [normal, hard, endless]) {
        expect(r.canSell, isTrue);
      }
      expect(normal.cursesOnBuy, isFalse);
      expect(hard.cursesOnBuy, isTrue);
      expect(endless.randomStock, isTrue);
      expect(hard.randomStock, isFalse);
    });

    test('버리고 사기 규칙(무한 모드용)이면 꽉 찬 칸에서 하나 버리고 산다', () {
      final s = sessionWith(
        ids: [
          'charcoal',
          'true_anvil',
          'cat_paw',
          'regular_ledger',
          'cold_bucket',
        ],
      );
      final shop = CharmShop(catalog: catalog, rules: const _DiscardRules());
      expect(shop.buy(s, charm('gambler_dice')), BuyResult.slotsFull);
      expect(
        shop.buy(s, charm('gambler_dice'), discardIndex: 0),
        BuyResult.bought,
      );
      expect(s.charms.has('charcoal'), isFalse);
      expect(s.charms.has('gambler_dice'), isTrue);
      expect(s.gold, 440);
    });
  });
}

/// 18단계 무한 모드 규칙을 흉내 낸 시험용 규칙: 꽉 차면 버리고 산다, 팔 수 없다.
class _DiscardRules extends NormalShopRules {
  const _DiscardRules();

  @override
  FullSlotPolicy get fullSlotPolicy => FullSlotPolicy.discardOnBuy;

  @override
  bool get canSell => false;
}
