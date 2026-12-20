// 5일 판 구성과 떠돌이 상인 테스트(11단계). 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/run_plan_test.dart`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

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

ForgeSession newSession({int seed = 1, RunPlan plan = RunPlan.standard}) =>
    ForgeSession(
      EnhanceEngine(table, seed: seed),
      customers: CustomerGenerator(seed: seed),
      charms: CharmLoadout(slots: catalog.slots),
      plan: plan,
      startGold: 1000,
    );

RunState runOn(int day, {List<String> ids = const []}) {
  final run = RunState()
    ..charmCatalog = catalog
    ..session = newSession();
  for (final id in ids) {
    expect(run.session!.addCharm(catalog.byId(id)!), isTrue, reason: id);
  }
  run.day = day;
  return run;
}

/// 오늘 남은 손님을 모두 거절해 하루를 끝낸다.
void rejectAll(ForgeSession s) {
  for (var i = 0; i < 10 && s.offer != null; i++) {
    skip(s);
  }
}

void main() {
  group('5일 판 구성(기획안 판 구성)', () {
    const plan = RunPlan.standard;

    test('5일이고, 1~4일은 손님 3명, 5일째는 2명 뒤에 왕실 주문', () {
      expect(plan.days, 5);
      expect(
        [for (var d = 1; d <= 5; d++) plan.dayPlan(d).customers],
        [3, 3, 3, 3, 2],
      );
      expect(plan.dayPlan(5).royalOrder, isTrue);
      expect(plan.dayPlan(5).totalCustomers, 3);
      for (var d = 1; d <= 4; d++) {
        expect(plan.dayPlan(d).royalOrder, isFalse, reason: '$d일째');
      }
    });

    test('떠돌이 상인은 3일째 마감 뒤에만 온다', () {
      for (var d = 1; d <= 5; d++) {
        expect(plan.dayPlan(d).merchantAfter, d == 3, reason: '$d일째');
      }
    });

    test('1~2일은 주민과 모험가만, 3일째 기사 등장, 4일째부터 기사 비중이 오른다', () {
      for (final d in [1, 2]) {
        expect(
          plan.dayPlan(d).weights.keys,
          unorderedEquals([CustomerKind.villager, CustomerKind.adventurer]),
        );
      }
      final knight3 = plan.dayPlan(3).weights[CustomerKind.knight]!;
      final knight4 = plan.dayPlan(4).weights[CustomerKind.knight]!;
      expect(knight3, greaterThan(0));
      expect(knight4, greaterThan(knight3));
    });

    test('날마다 소개 한 줄이 있다', () {
      for (var d = 1; d <= 5; d++) {
        expect(plan.dayPlan(d).intro, isNotEmpty);
      }
    });

    test('무한 모드는 끝이 없고 왕실 주문이 없으며, 5일째부터는 4일째 구성을 되풀이한다', () {
      final endless = RunPlan.endless;
      expect(endless.days, isNull);
      expect(endless.isLastDay(100), isFalse);
      for (final d in [5, 9, 30]) {
        final p = endless.dayPlan(d);
        expect(p.day, d);
        expect(p.customers, 3);
        expect(p.royalOrder, isFalse);
        expect(p.merchantAfter, isFalse);
        expect(p.weights, endless.dayPlan(4).weights);
      }
    });

    test('판의 모드에 맞는 구성을 고른다', () {
      expect(RunState(mode: RunMode.normal).plan, same(RunPlan.standard));
      expect(RunState(mode: RunMode.hard).plan, same(RunPlan.standard));
      expect(RunState(mode: RunMode.endless).plan.days, isNull);
    });
  });

  group('영업에 판 구성 적용', () {
    test('날마다 받는 손님 수를 판 구성에서 가져온다(5일째는 보통 손님 2명 + 왕실 주문)', () {
      final s = newSession();
      for (var d = 1; d <= 5; d++) {
        s.startDay(d);
        expect(s.customersToday, d == 5 ? 2 : 3, reason: '$d일째');
        rejectAll(s);
        expect(s.recordsOfDay(d), hasLength(s.customersToday));
        if (d == 5) {
          // 5일째는 보통 손님 2명 뒤에 왕실 주문(12단계)이 남아 있다.
          expect(s.offer!.isRoyal, isTrue);
          expect(s.isDayDone, isFalse);
          s.acceptOffer();
          s.giveUp();
        }
        expect(s.isDayDone, isTrue);
      }
    });

    test('1~2일째에는 기사가 오지 않는다(여러 시드로)', () {
      for (var seed = 0; seed < 30; seed++) {
        final s = newSession(seed: seed);
        for (final d in [1, 2]) {
          s.startDay(d);
          for (var i = 0; i < 3; i++) {
            expect(s.offer!.kind, isNot(CustomerKind.knight));
            skip(s);
          }
        }
      }
    });

    test('4일째에는 3일째보다 기사가 자주 온다(손님 3000명 비교)', () {
      final gen = CustomerGenerator(seed: 5);
      int knights(int day) {
        var n = 0;
        for (var i = 0; i < 3000; i++) {
          final o = gen.next(
            day,
            weights: RunPlan.standard.dayPlan(day).weights,
          );
          if (o.kind == CustomerKind.knight) n++;
        }
        return n;
      }

      expect(knights(4), greaterThan(knights(3)));
    });

    test('단골 명함은 그날 손님 수에 1명을 더한다(5일째도)', () {
      final s = newSession()..addCharm(catalog.byId('regular_card')!);
      s.startDay(1);
      expect(s.customersToday, 4);
      rejectAll(s);
      s.startDay(5);
      expect(s.customersToday, 3);
    });
  });

  group('떠돌이 상인(3일째 마감 뒤)', () {
    test('3일째에만 오고, 해금한 전설 부적 중 가진 것을 뺀 것을 늘어놓는다', () {
      expect(runOn(2).merchantHere, isFalse);
      final run = runOn(3, ids: ['smith_soul']);
      expect(run.merchantHere, isTrue);
      final offers = run.merchantOffers(random: Random(1));
      expect(offers, isNotEmpty);
      expect(offers.length, lessThanOrEqualTo(RunState.merchantOfferCount));
      for (final c in offers) {
        expect(c.rarity, CharmRarity.legendary);
        expect(c.startsUnlocked, isTrue, reason: '해금한 부적만');
        expect(c.id, isNot('smith_soul'), reason: '가진 부적은 빠진다');
      }
      // 같은 날 다시 물어도 같은 부적.
      expect(run.merchantOffers().map((c) => c.id), offers.map((c) => c.id));
    });

    test('평판 1을 내고 전설 부적을 받으면, 칸에 들어가고 상인은 떠난다', () {
      final run = runOn(3);
      final pick = run.merchantOffers().first;
      expect(run.takeFromMerchant(pick), MerchantResult.ok);
      expect(run.reputation, RunState.startReputation - 1);
      expect(run.session!.charms.has(pick.id), isTrue);
      expect(run.merchantHere, isFalse);
      // 두 번은 받을 수 없다.
      final other = catalog.byId('phoenix_ash')!;
      expect(run.takeFromMerchant(other), MerchantResult.gone);
    });

    test('평판이 하트 1개면 받을 수 없다(폐업을 막으려고)', () {
      final run = runOn(3)..reputation = 1;
      final pick = run.merchantOffers().first;
      expect(run.takeFromMerchant(pick), MerchantResult.lowReputation);
      expect(run.reputation, 1);
      expect(run.session!.charms.has(pick.id), isFalse);
    });

    test('상인이 늘어놓지 않은 부적은 받을 수 없다', () {
      final run = runOn(3);
      expect(
        run.takeFromMerchant(catalog.byId('cat_paw')!),
        MerchantResult.notOffered,
      );
    });

    test('칸이 꽉 찼으면 버릴 부적을 골라야 하고, 고른 칸 자리에 들어간다', () {
      final run = runOn(
        3,
        ids: ['charcoal', 'true_anvil', 'cat_paw', 'cold_bucket', 'loan_stamp'],
      );
      final pick = run.merchantOffers().first;
      expect(run.takeFromMerchant(pick), MerchantResult.needReplace);
      expect(run.reputation, RunState.startReputation);
      final gold = run.gold;
      expect(run.takeFromMerchant(pick, replaceIndex: 2), MerchantResult.ok);
      final ids = run.session!.charms.charms.map((c) => c.id).toList();
      expect(ids, contains(pick.id));
      expect(ids, isNot(contains('cat_paw')));
      expect(ids, hasLength(5));
      expect(run.gold, gold, reason: '버린 부적은 골드를 돌려받지 않는다');
    });

    test('상인을 만나지 않고 다음 날로 넘어가면 상인은 떠나고 다시 오지 않는다', () {
      final run = runOn(3);
      run.nextDay();
      expect(run.day, 4);
      expect(run.merchantHere, isFalse);
      expect(run.merchantOffers(), isEmpty);
    });
  });
}

/// 손님을 넘기려고 거절한다. 거절이 쌓여 평판으로 폐업하지 않게(13단계)
/// 하트를 채운 뒤 거절한다. 이 파일은 평판이 아니라 손님 순서를 본다.
void skip(ForgeSession s) => s
  ..reputation = ForgeSession.startReputation
  ..rejectOffer();
