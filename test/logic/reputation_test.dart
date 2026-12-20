// 평판 테스트(13단계). 화면 없이 규칙만 확인한다.
//
// 기획안: 판을 하트 3개로 시작한다. 파괴나 포기로 실패하면 -1, 왕실 주문을 넘기면 +1.
// 하루 1번은 거절해도 벌칙이 없고, 두 번째 거절부터 평판 -1. 0이 되면 폐업, 판이 끝난다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/reputation_test.dart`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/weapon.dart';

final catalog = CharmCatalog.fromJson(
  jsonDecode(File('assets/data/charms.json').readAsStringSync())
      as Map<String, dynamic>,
);

final table = EnhanceTable.fromJson(
  jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// 정해 둔 순서대로 0~99 굴림 값을 내놓는 가짜 난수 생성기(99면 +5에서 파괴).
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

/// +5 무기를 맡기며 +10을 원하는 모험가. +5에서 굴림 99는 파괴(5%)다.
const risky = Order(
  kind: CustomerKind.adventurer,
  weapon: WeaponKind.sword,
  startLevel: 5,
  target: 10,
);

/// 1일째 영업을 연 상태(첫 손님이 카운터에 있다). [rolls]는 강화 굴림 값.
ForgeSession openSession({
  List<int> rolls = const [0],
  List<String> charms = const [],
  int days = 1,
}) {
  final s = ForgeSession(
    EnhanceEngine(table, random: FixedRandom(rolls)),
    startGold: 1000,
    customers: ScriptedCustomers([risky]),
    charms: CharmLoadout(slots: catalog.slots),
  );
  for (final id in charms) {
    expect(s.addCharm(catalog.byId(id)!), isTrue, reason: id);
  }
  s.startDay(days);
  return s;
}

/// 받은 주문을 +5에서 파괴시킨다.
void destroyNow(ForgeSession s) {
  s.acceptOffer();
  final r = s.hammer()!;
  expect(r.isDestroyed, isTrue);
}

void main() {
  group('평판이 주는 때', () {
    test('하트 3개로 시작한다', () {
      expect(openSession().reputation, 3);
      expect(RunState().reputation, 3);
    });

    test('파괴로 주문이 끝나면 -1, 기록에 남는다', () {
      final s = openSession(rolls: [99]);
      destroyNow(s);
      expect(s.reputation, 2);
      expect(s.lastRecord!.outcome, OrderOutcome.destroyed);
      expect(s.lastRecord!.reputationChange, -1);
    });

    test('포기하면 -1', () {
      final s = openSession()..acceptOffer();
      s.giveUp();
      expect(s.reputation, 2);
      expect(s.lastRecord!.reputationChange, -1);
    });

    test('납품은 평판을 바꾸지 않는다', () {
      const easy = Order(kind: CustomerKind.villager, startLevel: 0, target: 1);
      final s = ForgeSession(
        EnhanceEngine(table, random: FixedRandom([0])),
        customers: ScriptedCustomers([easy]),
      )..startDay(1);
      s.acceptOffer();
      s.hammer();
      s.deliver();
      expect(s.lastRecord!.outcome, OrderOutcome.delivered);
      expect(s.reputation, 3);
      expect(s.lastRecord!.reputationChange, 0);
    });

    test('고양이 발바닥이 파괴를 막으면 평판도 그대로다', () {
      final s = openSession(rolls: [99], charms: ['cat_paw']);
      s.acceptOffer();
      s.hammer();
      expect(s.order, isNotNull, reason: '하락으로 바뀌어 주문이 이어진다');
      expect(s.reputation, 3);
    });
  });

  group('거절', () {
    test('하루 첫 거절은 공짜, 두 번째부터 -1', () {
      final s = openSession();
      expect(s.freeRejectsLeft, 1);
      s.rejectOffer();
      expect(s.reputation, 3);
      expect(s.lastRecord!.reputationChange, 0);
      expect(s.freeRejectsLeft, 0);
      s.rejectOffer();
      expect(s.reputation, 2);
      expect(s.lastRecord!.reputationChange, -1);
    });

    test('공짜 거절은 날마다 다시 생긴다', () {
      final s = openSession();
      s.rejectOffer();
      s.rejectOffer();
      s.rejectOffer();
      expect(s.reputation, 1);
      expect(s.isDayDone, isTrue);
      s.startDay(2);
      expect(s.freeRejectsLeft, 1);
      s.rejectOffer();
      expect(s.reputation, 1, reason: '2일째 첫 거절은 공짜');
    });

    test('대장간 고양이: 하루 2번까지 공짜(기본 1번과 더하지 않고 큰 쪽)', () {
      final s = openSession(charms: ['forge_cat']);
      expect(s.freeRejectsPerDay, 2);
      s.rejectOffer();
      s.rejectOffer();
      expect(s.reputation, 3);
      s.rejectOffer();
      expect(s.reputation, 2);
    });

    test('강화한 대장간 고양이는 하루 3번까지 공짜', () {
      final s = openSession(charms: ['forge_cat']);
      expect(s.empowerCharmAt(0), isTrue);
      expect(s.freeRejectsPerDay, 3);
    });

    test('대장간 고양이 설명에서 "곧 열려요"가 빠졌다', () {
      final cat = catalog.byId('forge_cat')!;
      expect(cat.text, isNot(contains('곧 열려요')));
      expect(cat.empower().text, isNot(contains('곧 열려요')));
    });
  });

  group('폐업', () {
    test('하트가 0이 되면 손님이 더 오지 않는다', () {
      final s = openSession(rolls: [99]);
      s.reputation = 1;
      destroyNow(s);
      expect(s.reputation, 0);
      expect(s.isClosed, isTrue);
      s.callNextCustomer();
      expect(s.offer, isNull);
      expect(s.isDayDone, isFalse, reason: '마감이 아니라 폐업');
    });

    test('거절로 하트를 다 잃어도 폐업', () {
      final s = openSession();
      s.reputation = 1;
      s.rejectOffer(); // 공짜
      s.rejectOffer(); // -1 → 0
      expect(s.isClosed, isTrue);
      expect(s.offer, isNull);
    });

    test('평판은 0 아래로, 3 위로 가지 않는다', () {
      final s = openSession();
      expect(s.changeReputation(5), 0);
      expect(s.reputation, 3);
      s.reputation = 0;
      expect(s.changeReputation(-1), 0);
      expect(s.reputation, 0);
    });

    test('폐업한 판은 실패로 끝나고 까닭이 나온다', () {
      final run = RunState(session: openSession(rolls: [99]));
      run.reputation = 1;
      destroyNow(run.session!);
      expect(run.isClosed, isTrue);
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      expect(outcome.reason, RunState.closedReason);
    });
  });

  group('판 정보와 영업 상태가 같은 평판을 본다', () {
    test('영업 전에 바뀐 평판은 영업 상태를 끼울 때 옮겨 간다', () {
      final run = RunState()..reputation = 2;
      run.session = openSession();
      expect(run.session!.reputation, 2);
      run.session!.rejectOffer();
      run.session!.rejectOffer();
      expect(run.reputation, 1);
    });

    test('같은 영업 상태를 다시 끼워도(다음 날 영업 화면) 잃은 하트가 되살아나지 않는다', () {
      final s = openSession(rolls: [99]);
      final run = RunState(session: s);
      destroyNow(s);
      expect(run.reputation, 2);
      run.session = s;
      expect(run.reputation, 2);
    });

    test('왕실 주문 실패는 판 끝에서 한 번만 -1(주문이 끝날 때는 그대로)', () {
      const royal = Order(
        kind: CustomerKind.royal,
        weapon: WeaponKind.sword,
        startLevel: 0,
        target: 8,
        royalRule: RoyalRule.doubleCost,
      );
      final s = ForgeSession(
        EnhanceEngine(table, seed: 1),
        startGold: 2000,
        customers: ScriptedCustomers([risky], royalOrder: royal),
      )..startDay(5);
      final run = RunState(session: s);
      // 보통 손님 2명은 넘긴다(두 번째 거절의 -1은 되돌려 둔다).
      s.rejectOffer();
      s.rejectOffer();
      s.reputation = 3;
      expect(s.offer!.isRoyal, isTrue);
      s.acceptOffer();
      s.giveUp();
      expect(s.reputation, 3, reason: '왕실 주문 포기는 판 끝에서 센다');
      expect(s.lastRecord!.reputationChange, 0);
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      expect(run.reputation, 2);
      run.finishRun();
      expect(run.reputation, 2, reason: '두 번 불러도 한 번만');
    });
  });

  test('시간의 모래로 파괴를 되돌리면 잃은 평판도 돌아온다', () {
    final s = openSession(rolls: [99], charms: ['sands_of_time']);
    destroyNow(s);
    expect(s.reputation, 2);
    expect(s.undoLast(), isTrue);
    expect(s.reputation, 3);
    expect(s.order, isNotNull);
  });
}
