// 도감(21단계) 규칙 테스트.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/codex_test.dart`

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/weapon.dart';
import 'package:forge_gambler/meta/codex.dart';
import 'package:forge_gambler/meta/profile.dart';

/// 끝난 손님 기록 한 줄을 만든다.
OrderRecord rec(
  CustomerKind kind,
  WeaponKind weapon,
  OrderOutcome outcome,
  int level,
) => OrderRecord(
  day: 1,
  order: Order(kind: kind, weapon: weapon, startLevel: 0, target: 10),
  outcome: outcome,
  level: level,
  goldChange: 0,
);

void main() {
  test('납품한 무기는 최고 단계를 남기고, 파괴는 무기 칸을 채우지 않는다', () {
    final c = Codex();
    final u = c.record(
      records: [
        rec(CustomerKind.villager, WeaponKind.sword, OrderOutcome.delivered, 4),
        rec(CustomerKind.villager, WeaponKind.sword, OrderOutcome.delivered, 3),
        rec(CustomerKind.adventurer, WeaponKind.axe, OrderOutcome.destroyed, 6),
      ],
    );
    expect(c.bestDelivered(WeaponKind.sword), 4);
    expect(c.bestDelivered(WeaponKind.axe), isNull);
    expect(u.newWeapons, [WeaponKind.sword]);
    // 파괴한 손님도 만난 손님이다.
    expect(u.newCustomers, [CustomerKind.villager, CustomerKind.adventurer]);
    expect(c.customerCount(CustomerKind.villager), 2);
    expect(u.fameBonus, 0);
  });

  test('+10을 처음 납품하면 전설 등록과 명성 보너스, 두 번째는 보너스 없음', () {
    final c = Codex();
    final first = c.record(
      records: [
        rec(CustomerKind.knight, WeaponKind.mace, OrderOutcome.delivered, 10),
      ],
    );
    expect(c.isLegend(WeaponKind.mace), isTrue);
    expect(first.newLegends, [WeaponKind.mace]);
    expect(first.fameBonus, CodexRules.legendBonus);
    expect(first.summary(), contains('전설의 철퇴'));

    final again = c.record(
      records: [
        rec(CustomerKind.knight, WeaponKind.mace, OrderOutcome.delivered, 10),
      ],
    );
    expect(again.newLegends, isEmpty);
    expect(again.fameBonus, 0);
  });

  test('무기 5종 전설을 다 모으면 다 모은 보너스를 한 번 더 받는다', () {
    final c = Codex();
    c.record(
      records: [
        for (final w in WeaponKind.values.skip(1))
          rec(CustomerKind.royal, w, OrderOutcome.delivered, 10),
      ],
    );
    final last = c.record(
      records: [
        rec(CustomerKind.royal, WeaponKind.sword, OrderOutcome.delivered, 10),
      ],
    );
    expect(last.completedLegends, isTrue);
    expect(last.fameBonus, CodexRules.legendBonus + CodexRules.allLegendsBonus);
    expect(c.legendCount, 5);
  });

  test('부적·사건은 처음 본 것만 새로 센다', () {
    final c = Codex();
    final u = c.record(
      records: const [],
      charmIds: ['cat_paw', 'cat_paw', 'lucky_coin'],
      eventIds: ['fire'],
    );
    expect(u.newCharms, 2);
    expect(u.newEvents, 1);
    final again = c.record(records: const [], charmIds: ['cat_paw']);
    expect(again.isEmpty, isTrue);
  });

  test('저장하고 되살리면 같은 도감, 모르는 이름은 건너뛴다', () {
    final c = Codex()
      ..record(
        records: [
          rec(
            CustomerKind.knight,
            WeaponKind.shield,
            OrderOutcome.delivered,
            8,
          ),
        ],
        charmIds: ['cat_paw'],
        eventIds: ['market'],
      );
    final save = c.toSave();
    (save['weapons'] as Map)['spear'] = 5; // 없는 무기 종류
    final d = Codex()..loadSave(save);
    expect(d.bestDelivered(WeaponKind.shield), 8);
    expect(d.hasMet(CustomerKind.knight), isTrue);
    expect(d.hasCharm('cat_paw'), isTrue);
    expect(d.hasEvent('market'), isTrue);

    // 옛 저장 파일(도감 없음)도 그대로 읽힌다.
    final p = Profile()..loadSave({'version': 1, 'fame': 3});
    expect(p.codex.legendCount, 0);
    expect(p.fame, 3);
  });
}
