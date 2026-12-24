// 10-1단계에서 더한 부적 25종(새 효과 21종) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/charm_effects_test.dart`
//
// 확률표(assets/data/enhance_table.json)에서 자주 쓰는 줄:
//   +5 → +6: 성공 55, 유지 20, 하락 20, 파괴 5, 비용 6
//   +6 → +7: 성공 45, 유지 20, 하락 27, 파괴 8, 비용 8
// 굴림(0~99)은 성공 → 유지 → 하락 → 파괴 순서로 구간을 나눈다.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/charm_shop.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/hammer_timing.dart';

EnhanceTable loadRealTable() => EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);
Charm charm(String id) => catalog.byId(id)!;

/// 정해 둔 순서대로 값을 내놓는 가짜 난수 생성기.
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

/// 모험가 주문(보수 80, 위약금 40). [start]단계 무기를 맡긴다.
Order adventurer({int start = 5, int target = 10}) =>
    Order(kind: CustomerKind.adventurer, startLevel: start, target: target);

/// 부적 [ids]를 끼우고 첫 주문을 받아 둔 영업 상태.
ForgeSession sessionWith(
  List<String> ids, {
  List<int> rolls = const [0],
  List<int> charmRolls = const [99],
  List<Order>? orders,
  int startGold = 500,
}) {
  final s = ForgeSession(
    EnhanceEngine(loadRealTable(), random: FixedRandom(rolls)),
    startGold: startGold,
    customers: ScriptedCustomers(orders ?? [adventurer()]),
    charms: CharmLoadout(random: FixedRandom(charmRolls)),
  );
  for (final id in ids) {
    expect(s.addCharm(charm(id)), isTrue, reason: id);
  }
  return s
    ..startDay(1)
    ..acceptOffer();
}

void main() {
  group('데이터', () {
    test('새 25장은 모두 잠겨 있고, 효과 종류를 모두 읽을 수 있다', () {
      final locked = catalog.charms.where((c) => !c.startsUnlocked).toList();
      expect(locked, hasLength(25));
      // 새 효과 21종이 데이터 어딘가에서 한 번 이상 쓰인다.
      // 17단계 제약 전용 효과 9종은 curses.json에서 쓴다(test/logic/hard_mode_test.dart).
      final curses = CharmCatalog.fromJson(
        const {'charms': []},
        jsonDecode(File('assets/data/curses.json').readAsStringSync())
            as Map<String, dynamic>,
      ).curses;
      final used = {
        for (final c in catalog.charms)
          for (final e in c.effects) e.type,
        for (final c in curses)
          for (final e in c.effects) e.type,
      };
      expect(used, containsAll(CharmEffectType.values));
    });

    test('에픽 등급은 100골드, 전설은 150골드', () {
      expect(CharmRarity.parse('epic'), CharmRarity.epic);
      expect(CharmRarity.epic.price, 100);
      expect(CharmRarity.legendary.price, 150);
      expect(charm('twin_flame').rarity, CharmRarity.epic);
      expect(charm('golden_tongs').rarity, CharmRarity.epic);
    });
  });

  group('일반', () {
    test('기름 먹인 숫돌: 주문의 첫 망치질에만 +5%p', () {
      final s = sessionWith(['oiled_whetstone'], rolls: [65]);
      expect(s.nextOdds!.success, 60);
      s.hammer(); // 65 → 유지(성공 0~59, 유지 60~79)
      expect(s.lastResult!.outcome, EnhanceOutcome.keep);
      expect(s.nextOdds!.success, 55);
    });

    test('낡은 앞치마: 하락하면 비용을 돌려받는다', () {
      final s = sessionWith(['old_apron'], rolls: [90]);
      s.hammer(); // 90 → 하락
      expect(s.lastResult!.outcome, EnhanceOutcome.down);
      expect(s.level, 4);
      expect(s.gold, 500);
      expect(s.lastCharmNote, contains('낡은 앞치마'));
    });

    test('행운의 편자: 유지 다음 시도만 +3%p, 쌓이지 않는다', () {
      final s = sessionWith(['lucky_horseshoe'], rolls: [60, 60, 0]);
      s.hammer(); // 유지
      expect(s.nextOdds!.success, 58);
      s.hammer(); // 또 유지(60은 성공 0~57 밖)
      expect(s.nextOdds!.success, 58);
      s.hammer(); // 성공
      expect(s.nextOdds!.success, 45); // +6 → +7 기본
    });

    test('모험가 지도 +40%, 기사단 휘장은 모험가에게 안 붙는다', () {
      final s = sessionWith(['adventurer_map', 'knight_crest']);
      expect(s.payOf(adventurer()), 112);
    });

    test('굵은 장갑: 빗나감이 보통이 된다', () {
      final s = sessionWith(['thick_gloves']);
      final t = s.judgeTiming(Duration.zero)!; // 왼쪽 끝 = 원래 빗나감
      expect(t.grade, TimingGrade.normal);
      expect(t.bonus, 0);
    });

    test('풀무: 실패 2번이면 열기 게이지가 찬다', () {
      final s = sessionWith(['bellows'], rolls: [70]);
      expect(s.heatMax, 2);
      s.hammer();
      expect(s.isHeatFull, isFalse);
      s.hammer();
      expect(s.isHeatFull, isTrue);
    });

    test('동전 주머니: 납품할 때 +5골드', () {
      final s = sessionWith(
        ['coin_pouch'],
        orders: [adventurer(start: 5, target: 6)],
      );
      s.hammer(); // 성공 → 목표 도달
      expect(s.payoutNow, 85);
      s.deliver();
      expect(s.lastRecord!.goldChange, 85);
    });

    test('수습생의 메모: 좋음 구역이 30% 넓어지고 빗나감이 준다', () {
      final s = sessionWith(['apprentice_note']);
      expect(s.timing.zones.good, closeTo(0.195, 1e-9));
      expect(s.timing.zones.miss, closeTo(0.155, 1e-9));
    });
  });

  group('희귀', () {
    test('쇠사슬: 하락의 절반이 유지로', () {
      final s = sessionWith(['iron_chain']);
      expect(
        s.nextOdds,
        const EnhanceOdds(success: 55, keep: 29, down: 9, destroy: 7),
      );
    });

    test('담금질 기름: +4~+6을 노릴 때만 파괴 -3%p', () {
      final s = sessionWith(['quench_oil'], rolls: [0]);
      expect(s.nextOdds!.destroy, 4); // +6을 노림(확률표 7 - 3)
      expect(s.nextOdds!.keep, 23);
      s.hammer(); // +6
      expect(s.nextOdds!.destroy, 11); // +7을 노림: 그대로
    });

    test('수상한 계약서: 보수 +30%, 위약금 +50%', () {
      final s = sessionWith(['shady_contract']);
      expect(s.payOf(adventurer()), 104);
      expect(s.penaltyOf(adventurer()), 60);
    });

    test('모래시계: 퍼펙트 구간에 머무는 시간이 2배', () {
      final s = sessionWith(['hourglass']);
      expect(s.timing.perfectSlowdown, isTrue);
      // 양 끝과 가운데는 그대로다.
      expect(HammerTiming.slowedPosition(0, 0.06), 0);
      expect(HammerTiming.slowedPosition(1, 0.06), closeTo(1, 1e-9));
      expect(HammerTiming.slowedPosition(0.5, 0.06), closeTo(0.5, 1e-9));
      // 편도를 1000칸으로 나눠, 표시가 퍼펙트 구간에 있는 칸 수를 센다.
      int inPerfect(bool slow) {
        var n = 0;
        for (var i = 0; i < 1000; i++) {
          final x = slow
              ? HammerTiming.slowedPosition(i / 1000, 0.06)
              : i / 1000;
          if ((x - 0.5).abs() <= 0.03) n++;
        }
        return n;
      }

      final ratio = inPerfect(true) / inPerfect(false);
      expect(ratio, closeTo(2 / 1.06, 0.05));
    });

    test('상인의 저울: 상점 값 -20%(사는 순간 자기 값은 그대로)', () {
      final s = sessionWith([]);
      final shop = CharmShop(catalog: catalog);
      expect(shop.priceOf(charm('merchant_scale'), s), 60);
      s.addCharm(charm('merchant_scale'));
      expect(shop.priceOf(charm('phoenix_ash'), s), 120);
      expect(shop.priceOf(charm('charcoal'), s), 24);
    });

    test('비밀 금고: 하루 정산 때 5% 이자(최대 30), 하루 한 번만', () {
      final s = sessionWith(['secret_vault']);
      expect(s.settleDay(), 25);
      expect(s.gold, 525);
      expect(s.settleDay(), 25); // 같은 날 다시 불러도
      expect(s.gold, 525); // 한 번만 받는다
      expect(s.interestOn(1), 25);

      final rich = sessionWith(['secret_vault'], startGold: 2000);
      expect(rich.settleDay(), 30);
    });

    test('단골 명함: 하루 손님 +1명', () {
      final s = sessionWith(['regular_card']);
      expect(s.customersToday, 4);
      expect(sessionWith([]).customersToday, 3);
    });
  });

  group('에픽', () {
    test('흑철 모루: 비용 +2골드, 성공 +5%p', () {
      final s = sessionWith(['black_anvil']);
      expect(s.nextCost, 8);
      expect(s.nextOdds!.success, 60);
    });

    test('불붙은 숯: 퍼펙트 2연속이면 다음 시도 파괴 0%, 한 번 쓰면 사라진다(24단계 3 → 2)', () {
      final s = sessionWith(['burning_coal'], rolls: [60]);
      expect(s.charms.armShieldIfEarned(1), isFalse);
      expect(s.charms.armShieldIfEarned(2), isTrue);
      expect(s.nextOdds!.destroy, 0);
      expect(s.nextOdds!.keep, 27);
      s.hammer(); // 유지
      expect(s.nextOdds!.destroy, 7);
    });

    test('왕의 서약: 왕실 주문이 아니면 보수·위약금이 그대로', () {
      final s = sessionWith(['royal_oath']);
      expect(s.payOf(adventurer()), 80);
      expect(s.penaltyOf(adventurer()), 40);
    });

    test('연금술사의 돌: 파괴되면 단계 × 10골드(위약금은 그대로)', () {
      final s = sessionWith(['alchemist_stone'], rolls: [99]);
      s.hammer(); // +5에서 파괴
      expect(s.lastResult!.isDestroyed, isTrue);
      expect(s.lastRecord!.goldChange, -40 + 50);
      expect(s.lastCharmNote, contains('연금술사의 돌'));
    });
  });

  group('전설', () {
    test('용의 숨결: 열기 게이지가 차면 다음 시도는 반드시 성공', () {
      final s = sessionWith(['dragon_breath'], rolls: [70, 70, 70, 99]);
      s.hammer();
      s.hammer();
      s.hammer();
      expect(s.isHeatFull, isTrue);
      expect(s.nextOdds, EnhanceOdds.guaranteed);
      s.hammer(); // 굴림 99여도
      expect(s.lastResult!.outcome, EnhanceOutcome.success);
      expect(s.lastCharmNote, contains('용의 숨결'));
    });

    test('용의 숨결: +10을 노리는 시도는 빼고', () {
      final s = sessionWith(
        ['dragon_breath'],
        rolls: [99, 99, 99],
        orders: [adventurer(start: 9, target: 10)],
      );
      // +9에서는 99 = 파괴라, 열기를 채울 수 없으니 엔진에 직접 채운다.
      s.engine.restoreHeat(3);
      expect(s.isHeatFull, isTrue);
      expect(s.nextOdds, isNot(EnhanceOdds.guaranteed));
    });

    test('시간의 모래: 파괴를 되돌리면 주문·골드·단계가 돌아오고, 판당 1번', () {
      final s = sessionWith(['sands_of_time'], rolls: [99]);
      expect(s.canUndo, isFalse);
      s.hammer(); // 파괴
      expect(s.order, isNull);
      expect(s.canUndo, isTrue);
      expect(s.undoLast(), isTrue);
      expect(s.order, isNotNull);
      expect(s.level, 5);
      expect(s.hasWeapon, isTrue);
      expect(s.gold, 500);
      expect(s.records, isEmpty);
      s.hammer(); // 또 파괴
      expect(s.canUndo, isFalse); // 이미 썼다
    });

    test('시간의 모래: 다른 행동을 하면 되돌릴 수 없다', () {
      final s = sessionWith(
        ['sands_of_time'],
        rolls: [0],
        orders: [adventurer(start: 5, target: 6)],
      );
      s.hammer();
      expect(s.canUndo, isTrue);
      s.deliver();
      expect(s.canUndo, isFalse);
    });

    test('도박왕의 반지: 실패하면 20% 확률로 파괴, 파괴 없는 단계는 그대로', () {
      final s = sessionWith(['gambler_ring'], rolls: [60], charmRolls: [0]);
      s.hammer(); // 유지 → 반지 굴림 0 → 파괴
      expect(s.lastResult!.isDestroyed, isTrue);

      final safe = sessionWith(
        ['gambler_ring'],
        rolls: [99],
        charmRolls: [0],
        orders: [adventurer(start: 2, target: 5)],
      );
      safe.hammer(); // +2: 파괴 없는 단계라 유지 그대로
      expect(safe.lastResult!.outcome, EnhanceOutcome.keep);
    });

    test('별똥별: 매일 +8 이상을 노리는 첫 시도는 반드시 성공(24단계)', () {
      // +6을 노리는 시도에는 쓰이지 않는다(예전에는 +0 → +1 같은 첫 시도에 쓰여 약했다).
      final low = sessionWith(['shooting_star']);
      expect(low.nextOdds, isNot(EnhanceOdds.guaranteed));
      final s = sessionWith(
        ['shooting_star'],
        rolls: [99, 99],
        orders: [adventurer(start: 7, target: 9)],
      );
      expect(s.nextOdds, EnhanceOdds.guaranteed);
      s.hammer();
      expect(s.lastResult!.outcome, EnhanceOutcome.success);
      expect(s.nextOdds, isNot(EnhanceOdds.guaranteed));
    });
  });
}
