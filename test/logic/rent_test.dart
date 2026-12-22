// 매일 임대료(19단계) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/rent_test.dart`
//
// 규칙: 하루 정산 때 대장간 임대료를 낸다. 일반·하드 모드 30 → 50 → 80 → 120 → 170골드,
// 무한 모드는 5일째 170부터 하루 50골드씩 오른다. 가진 골드가 모자라면 쫓겨나고 판은 실패다.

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
    test('일반·하드 모드는 30 → 50 → 80 → 120 → 170골드', () {
      expect(
        [for (var d = 1; d <= 5; d++) RunPlan.standard.dayPlan(d).rent],
        [30, 50, 80, 120, 170],
      );
      expect(RunState(mode: RunMode.hard).rentToday, 30);
    });

    test('무한 모드는 1~4일째가 같고, 5일째 170부터 하루 50씩 오른다', () {
      expect(
        [for (var d = 1; d <= 8; d++) RunPlan.endless.dayPlan(d).rent],
        [30, 50, 80, 120, 170, 220, 270, 320],
      );
    });

    test('내일 임대료는 마지막 날에는 없다', () {
      final run = RunState();
      expect(run.rentTomorrow, 50);
      run.day = 5;
      expect(run.rentTomorrow, isNull);
      expect(RunState(mode: RunMode.endless)..day = 5, isA<RunState>());
      expect((RunState(mode: RunMode.endless)..day = 5).rentTomorrow, 220);
    });
  });

  group('하루 정산 때 내기', () {
    test('골드가 넉넉하면 임대료를 내고, 같은 날 두 번은 내지 않는다', () {
      final run = runWith(gold: 500);
      run.closeDay();
      expect(run.gold, 470);
      expect(run.session!.rentOn(1), 30);
      run.closeDay();
      expect(run.gold, 470);
      expect(run.isEvicted, isFalse);
    });

    test('날마다 오른 임대료를 낸다: 500 - (30+50+80+120) = 220', () {
      final run = runWith(gold: 500);
      for (var d = 1; d <= 4; d++) {
        closeAndNext(run);
      }
      expect(run.day, 5);
      expect(run.gold, 220);
    });

    test('딱 맞는 골드면 낼 수 있다(0골드가 남는다)', () {
      final run = runWith(gold: 30);
      run.closeDay();
      expect(run.gold, 0);
      expect(run.isEvicted, isFalse);
    });

    test('모자라면 한 푼도 내지 않고 쫓겨난다: 다음 날로 못 가고 판은 실패', () {
      final run = runWith(gold: 29);
      run.closeDay();
      expect(run.gold, 29);
      expect(run.isEvicted, isTrue);
      expect(run.session!.rentUnpaidOn(1), 30);
      expect(run.session!.rentOn(1), 0);
      run.nextDay();
      expect(run.day, 1, reason: '쫓겨나면 다음 날로 넘어가지 않는다');
      final outcome = run.finishRun();
      expect(outcome.success, isFalse);
      expect(outcome.reason, contains('1일째 임대료 30골드'));
      expect(run.reputation, RunState.startReputation, reason: '평판은 그대로');
    });

    test('세금 징수관을 낸 뒤 남은 골드로 임대료를 낸다', () {
      final run = runWith(gold: 500);
      run.session!.addCurse(catalog.curseById('tax_collector')!);
      run.closeDay();
      expect(run.session!.taxOn(1), 50);
      expect(run.gold, 420); // 500 - 50 - 30
    });
  });

  test('저장했다가 되살려도 낸 임대료와 쫓겨난 것이 남는다', () {
    final paid = runWith(gold: 500)..closeDay();
    final a = RunSave.decode(
      jsonDecode(jsonEncode(RunSave.encode(paid))) as Map<String, Object?>,
      table: table,
      catalog: catalog,
    )!;
    expect(a.session!.rentOn(1), 30);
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
