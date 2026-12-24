// 매일 임대료(19단계) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/rent_test.dart`
//
// 규칙: 하루 정산 때 대장간 임대료를 낸다. 일반·하드 모드 40 → 70 → 120 → 170 → 210골드
// (24단계 밸런스 조정), 무한 모드는 5일째 210부터 하루 50골드씩 오른다. 가진 골드가 모자라면 쫓겨나고 판은 실패다.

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

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final table = EnhanceTable.fromJson(readJson('assets/data/enhance_table.json'));
final catalog = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
);

Order villager() =>
    Order(kind: CustomerKind.villager, startLevel: 0, target: 3);

/// [mode] 판에 골드 [gold]로 1일째 영업을 연 판 정보.
RunState runWith({RunMode mode = RunMode.normal, int gold = 500}) {
  final run = RunState(mode: mode)..charmCatalog = catalog;
  final s = ForgeSession(
    EnhanceEngine(table),
    startGold: gold,
    customers: ScriptedCustomers([for (var i = 0; i < 40; i++) villager()]),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  run.session = s;
  s.startDay(1);
  return run;
}

/// 오늘을 마감하고(임대료 포함) 다음 날 영업을 연다.
void closeAndNext(RunState run) {
  run.closeDay();
  run.nextDay();
  run.session!.startDay(run.day);
}

void main() {
  group('임대료 표', () {
    test('일반·하드 모드는 40 → 70 → 120 → 170 → 210골드', () {
      expect(
        [for (var d = 1; d <= 5; d++) RunPlan.standard.dayPlan(d).rent],
        [40, 70, 120, 170, 210],
      );
      expect(RunState(mode: RunMode.hard).rentToday, 40);
    });

    test('무한 모드는 1~4일째가 같고, 5일째 210부터 하루 50씩 오른다', () {
      expect(
        [for (var d = 1; d <= 8; d++) RunPlan.endless.dayPlan(d).rent],
        [40, 70, 120, 170, 210, 260, 310, 360],
      );
    });

    test('내일 임대료는 마지막 날에는 없다', () {
      final run = RunState();
      expect(run.rentTomorrow, 70);
      run.day = 5;
      expect(run.rentTomorrow, isNull);
      expect(RunState(mode: RunMode.endless)..day = 5, isA<RunState>());
      expect((RunState(mode: RunMode.endless)..day = 5).rentTomorrow, 260);
    });
  });

  group('하루 정산 때 내기', () {
    test('골드가 넉넉하면 임대료를 내고, 같은 날 두 번은 내지 않는다', () {
      final run = runWith(gold: 500);
      run.closeDay();
      expect(run.gold, 460);
      expect(run.session!.rentOn(1), 40);
      run.closeDay();
      expect(run.gold, 460);
      expect(run.isEvicted, isFalse);
    });

    test('날마다 오른 임대료를 낸다: 600 - (40+70+120+170) = 200', () {
      final run = runWith(gold: 600);
      for (var d = 1; d <= 4; d++) {
        closeAndNext(run);
      }
      expect(run.day, 5);
      expect(run.gold, 200);
    });

    test('딱 맞는 골드면 낼 수 있다(0골드가 남는다)', () {
      final run = runWith(gold: 40);
      run.closeDay();
      expect(run.gold, 0);
      expect(run.isEvicted, isFalse);
    });

    test('모자라면 한 푼도 내지 않고 쫓겨난다: 다음 날로 못 가고 판은 실패', () {
      final run = runWith(gold: 39);
      run.closeDay();
      expect(run.gold, 39);
      expect(run.isEvicted, isTrue);
      expect(run.session!.rentUnpaidOn(1), 40);
      expect(run.session!.rentOn(1), 0);
      run.nextDay();
      expect(run.day, 1, reason: '쫓겨나면 다음 날로 넘어가지 않는다');
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      expect(outcome.reason, contains('1일째 임대료 40골드'));
      expect(run.reputation, RunState.startReputation, reason: '평판은 그대로');
    });

    test('세금 징수관을 낸 뒤 남은 골드로 임대료를 낸다', () {
      final run = runWith(gold: 500);
      run.session!.addCurse(catalog.curseById('tax_collector')!);
      run.closeDay();
      expect(run.session!.taxOn(1), 50);
      expect(run.gold, 410); // 500 - 50 - 40
    });
  });

  test('왕실 주문에 실패한 뒤 임대료를 못 내면, 결과 까닭에 왕실 주문 실패가 먼저 나온다', () {
    final run = RunState()..charmCatalog = catalog;
    final s = ForgeSession(
      EnhanceEngine(table),
      startGold: 300,
      customers: ScriptedCustomers([
        villager(),
      ], royalOrder: Order(kind: CustomerKind.royal, startLevel: 0, target: 8)),
      charms: CharmLoadout(slots: catalog.slots),
      plan: run.plan,
    );
    run.session = s;
    run.day = 5;
    s.startDay(5);
    // 5일째 손님 둘은 돌려보내고(벌칙은 상관없다) 왕실 주문을 받아 바로 포기한다.
    while (s.offer != null && !s.offer!.isRoyal) {
      s.rejectOffer();
    }
    expect(s.offer!.isRoyal, isTrue);
    s.acceptOffer();
    s.giveUp(); // 위약금 절반
    s.changeGold(-s.gold); // 임대료를 낼 골드가 없다
    run.closeDay();
    expect(run.isEvicted, isTrue);
    final outcome = run.finishRun();
    expect(outcome.success, isFalse);
    expect(outcome.reason, startsWith('왕실 주문을 끝내지 못했어요'));
    expect(outcome.reason, contains('임대료'));
  });

  test('저장했다가 되살려도 낸 임대료와 쫓겨난 것이 남는다', () {
    final paid = runWith(gold: 500)..closeDay();
    final a = RunSave.decode(
      jsonDecode(jsonEncode(RunSave.encode(paid))) as Map<String, Object?>,
      table: table,
      catalog: catalog,
    )!;
    expect(a.session!.rentOn(1), 40);
    expect(a.isEvicted, isFalse);

    final broke = runWith(gold: 10)..closeDay();
    final b = RunSave.decode(
      jsonDecode(jsonEncode(RunSave.encode(broke))) as Map<String, Object?>,
      table: table,
      catalog: catalog,
    )!;
    expect(b.isEvicted, isTrue);
    expect(b.finishRun().success, isFalse);
  });
}
