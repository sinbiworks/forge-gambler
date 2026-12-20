// 떠돌이 상인의 '부적 강화' 테스트(11단계). 화면 없이 규칙만 확인한다.
//
// 강화 = 부적의 이로운 수치를 1.5배(반올림은 0에서 먼 쪽). 대가로 붙은 나쁜 수치와
// 조건 값은 그대로, 작을수록 좋은 조건(퍼펙트 N연속)은 1.5로 나눈다(docs/CHARMS.md 7절).
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/charm_empower_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_plan.dart';
import 'package:forge_gambler/logic/run_state.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

final table = EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

Charm charm(String id) => catalog.byId(id)!;

/// [c]의 [type] 효과 중 첫 번째의 [key] 값.
int paramOf(Charm c, CharmEffectType type, String key) =>
    c.effectsOf(type).first.intParam(key);

ForgeSession newSession() => ForgeSession(
  EnhanceEngine(table, seed: 1),
  customers: CustomerGenerator(seed: 1),
  charms: CharmLoadout(slots: catalog.slots),
  plan: RunPlan.standard,
  startGold: 1000,
);

/// [day]일째, [ids] 부적을 끼운 판.
RunState runOn(int day, {List<String> ids = const []}) {
  final run = RunState()
    ..charmCatalog = catalog
    ..session = newSession();
  for (final id in ids) {
    expect(run.session!.addCharm(charm(id)), isTrue, reason: id);
  }
  run.day = day;
  return run;
}

void main() {
  group('강화 규칙(이로운 수치 1.5배)', () {
    test('강화할 수 있는 부적은 34종, 수치 없는 6종은 강화할 수 없다', () {
      final cannot = catalog.charms
          .where((c) => !c.canEmpower)
          .map((c) => c.id)
          .toSet();
      expect(cannot, {
        'smith_soul',
        'old_apron',
        'thick_gloves',
        'hourglass',
        'dragon_breath',
        'shooting_star',
      });
      expect(catalog.charms.where((c) => c.canEmpower), hasLength(34));
    });

    test('강화할 수 있는 부적에만 강화 설명이 있고, 바뀐 수치가 설명에 적혀 있다', () {
      for (final c in catalog.charms) {
        expect(
          c.empoweredText != null,
          c.canEmpower,
          reason: '${c.id}: 강화 설명과 강화 가능 여부가 맞아야 해요',
        );
        if (!c.canEmpower) continue;
        final next = c.empoweredEffects;
        for (var i = 0; i < c.effects.length; i++) {
          for (final MapEntry(:key, :value) in next[i].params.entries) {
            if (c.effects[i].params[key] == value) continue;
            expect(
              c.empoweredText,
              contains('${(value as num).abs()}'),
              reason: '${c.id}의 $key가 $value(으)로 바뀌었는데 설명에 없어요',
            );
          }
        }
      }
    });

    test('반올림은 0에서 먼 쪽: 5 → 8, 3 → 5, 비용 -1 → -2', () {
      expect(
        paramOf(
          charm('oiled_whetstone').empower(),
          CharmEffectType.firstHitBonus,
          'bonus',
        ),
        8,
      );
      expect(
        paramOf(
          charm('lucky_horseshoe').empower(),
          CharmEffectType.afterHoldBonus,
          'bonus',
        ),
        5,
      );
      final coal = charm('charcoal').empower();
      expect(paramOf(coal, CharmEffectType.costDelta, 'value'), -2);
      expect(
        paramOf(coal, CharmEffectType.costDelta, 'min'),
        1,
        reason: '조건 값',
      );
    });

    test('대가로 붙은 나쁜 수치는 그대로 둔다', () {
      final anvil = charm('black_anvil').empower();
      expect(paramOf(anvil, CharmEffectType.costDelta, 'value'), 2);
      expect(paramOf(anvil, CharmEffectType.successFlat, 'bonus'), 8);

      final stamp = charm('loan_stamp').empower();
      expect(paramOf(stamp, CharmEffectType.penaltyPercent, 'percent'), -75);
      expect(paramOf(stamp, CharmEffectType.payPercent, 'percent'), -10);

      final ring = charm('gambler_ring').empower();
      expect(paramOf(ring, CharmEffectType.doubleSuccess, 'chance'), 30);
      expect(paramOf(ring, CharmEffectType.failToDestroy, 'chance'), 20);

      final oath = charm('royal_oath').empower();
      expect(paramOf(oath, CharmEffectType.payPercent, 'percent'), 150);
      expect(paramOf(oath, CharmEffectType.penaltyPercent, 'percent'), 100);

      final moon = charm('red_moon').empower();
      expect(paramOf(moon, CharmEffectType.highTargetGamble, 'success'), 15);
      expect(paramOf(moon, CharmEffectType.highTargetGamble, 'destroy'), 5);
      expect(
        paramOf(moon, CharmEffectType.highTargetGamble, 'fromTarget'),
        7,
        reason: '조건 값',
      );
    });

    test('주사위는 좋은 쪽 끝만 늘어난다(-10~+10 → -10~+15)', () {
      final dice = charm('gambler_dice').empower();
      expect(paramOf(dice, CharmEffectType.dice, 'min'), -10);
      expect(paramOf(dice, CharmEffectType.dice, 'max'), 15);
    });

    test('작을수록 좋은 조건은 1.5로 나눈다(불붙은 숯: 퍼펙트 3연속 → 2연속)', () {
      final coal = charm('burning_coal').empower();
      expect(paramOf(coal, CharmEffectType.comboShield, 'streak'), 2);
    });

    test('횟수도 1.5배를 반올림한다(판당 1번 → 2번, 판당 2번 → 3번)', () {
      expect(
        paramOf(
          charm('phoenix_ash').empower(),
          CharmEffectType.revive,
          'perRun',
        ),
        2,
      );
      final insurance = charm('rusty_insurance').empower();
      expect(paramOf(insurance, CharmEffectType.destroyPayout, 'perRun'), 3);
      expect(paramOf(insurance, CharmEffectType.destroyPayout, 'gold'), 75);
    });

    test('강화한 부적은 id·이름·등급이 같고, 설명이 바뀌고, 다시 강화할 수 없다', () {
      final base = charm('true_anvil');
      final strong = base.empower();
      expect(strong.id, base.id);
      expect(strong.name, base.name);
      expect(strong.rarity, base.rarity);
      expect(strong.empowered, isTrue);
      expect(strong.text, base.empoweredText);
      expect(strong.canEmpower, isFalse);
      expect(identical(strong.empower(), strong), isTrue);
      // 원래 부적(목록에 있는 것)은 바뀌지 않는다.
      expect(base.empowered, isFalse);
      expect(paramOf(base, CharmEffectType.perfectWidth, 'percent'), 50);
    });
  });

  group('강화한 부적이 실제로 세진다', () {
    test('부적 칸에서 강화하면 같은 칸에 남고 효과 계산이 바뀐다', () {
      final loadout = CharmLoadout()
        ..add(charm('charcoal'))
        ..add(charm('merchant_scale'));
      expect(loadout.adjustCost(5), 4);
      expect(loadout.shopDiscountPercent, 20);

      expect(loadout.empowerAt(0), isTrue);
      expect(loadout.charms.first.id, 'charcoal');
      expect(loadout.charms.first.empowered, isTrue);
      expect(loadout.adjustCost(5), 3);
      expect(loadout.adjustCost(2), 1, reason: '최소 1골드는 그대로');

      expect(loadout.empowerAt(1), isTrue);
      expect(loadout.shopDiscountPercent, 30);

      // 한 부적은 한 번만, 없는 칸은 안 된다.
      expect(loadout.empowerAt(0), isFalse);
      expect(loadout.empowerAt(5), isFalse);
    });

    test('수치 없는 부적은 칸에서도 강화되지 않는다', () {
      final loadout = CharmLoadout()..add(charm('thick_gloves'));
      expect(loadout.empowerAt(0), isFalse);
      expect(loadout.charms.first.empowered, isFalse);
    });

    test('영업 상태에서 강화하면 게이지·열기처럼 미리 정해 둔 값도 다시 읽는다', () {
      final s = newSession()
        ..addCharm(charm('bellows'))
        ..addCharm(charm('giant_hammer'));
      final heatBefore = s.heatMax;
      expect(s.charms.gaugePeriodFactor, closeTo(1.25, 1e-9));

      expect(s.empowerCharmAt(0), isTrue);
      expect(s.heatMax, heatBefore > 1 ? heatBefore - 1 : 1);

      expect(s.empowerCharmAt(1), isTrue);
      expect(s.charms.gaugePeriodFactor, closeTo(100 / 70, 1e-9));
    });
  });

  group('떠돌이 상인의 부적 강화', () {
    test('공짜로 강화되고(평판·골드 그대로), 강화하면 상인은 떠난다', () {
      final run = runOn(3, ids: ['oiled_whetstone', 'cat_paw']);
      final gold = run.gold;
      expect(run.canEmpowerAtMerchant(1), MerchantResult.ok);
      expect(run.empowerAtMerchant(1), MerchantResult.ok);
      expect(run.reputation, RunState.startReputation);
      expect(run.gold, gold);
      final owned = run.session!.charms.charms;
      expect(owned.map((c) => c.id), ['oiled_whetstone', 'cat_paw']);
      expect(owned[1].empowered, isTrue);
      expect(owned[0].empowered, isFalse);
      expect(run.merchantHere, isFalse);

      // 강화했으면 전설 부적은 받을 수 없고, 하나 더 강화할 수도 없다.
      expect(run.takeFromMerchant(charm('phoenix_ash')), MerchantResult.gone);
      expect(run.empowerAtMerchant(0), MerchantResult.gone);
    });

    test('전설 부적을 받으면 강화는 할 수 없다(둘 중 하나만)', () {
      final run = runOn(3, ids: ['oiled_whetstone']);
      expect(
        run.takeFromMerchant(run.merchantOffers().first),
        MerchantResult.ok,
      );
      expect(run.empowerAtMerchant(0), MerchantResult.gone);
      expect(run.session!.charms.charms.first.empowered, isFalse);
    });

    test('평판이 하트 1개여도 강화는 할 수 있다(하트를 내지 않으니까)', () {
      final run = runOn(3, ids: ['coin_pouch'])..reputation = 1;
      expect(run.empowerAtMerchant(0), MerchantResult.ok);
      expect(run.reputation, 1);
    });

    test('부적이 없거나, 수치 없는 부적이거나, 이미 강화했으면 못 한다', () {
      expect(runOn(3).empowerAtMerchant(0), MerchantResult.noCharm);

      final gloves = runOn(3, ids: ['thick_gloves']);
      expect(gloves.empowerAtMerchant(0), MerchantResult.cannotEmpower);
      expect(gloves.merchantHere, isTrue, reason: '못 했으면 상인은 그대로 있다');

      final done = runOn(3, ids: ['coin_pouch']);
      done.session!.empowerCharmAt(0);
      expect(done.empowerAtMerchant(0), MerchantResult.alreadyEmpowered);

      final run = runOn(3, ids: ['coin_pouch']);
      expect(run.empowerAtMerchant(-1), MerchantResult.noCharm);
      expect(run.empowerAtMerchant(1), MerchantResult.noCharm);
    });

    test('상인이 없는 날에는 강화할 수 없다', () {
      final run = runOn(2, ids: ['coin_pouch']);
      expect(run.empowerAtMerchant(0), MerchantResult.gone);
      expect(run.session!.charms.charms.first.empowered, isFalse);
    });

    test('강화한 부적도 상점에 팔 수 있다', () {
      final run = runOn(3, ids: ['coin_pouch']);
      run.empowerAtMerchant(0);
      expect(run.sellCharm(0), isNotNull);
      expect(run.session!.charms.charms, isEmpty);
    });
  });
}
