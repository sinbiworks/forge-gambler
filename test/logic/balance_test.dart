// 밸런스(24단계) 지킴이 테스트: 실제 게임 규칙으로 판을 돌려 클리어율이 목표 근처인지 본다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/balance_test.dart`
//
// 자세한 숫자는 `dart run tool/run_sim.dart`로 본다(1만 판). 여기서는 빠르게 1500판만 돌려,
// 나중에 확률표·부적·임대료를 고치다가 클리어율이 크게 벗어나면 알려 주는 용도다.
// 목표: "보통" 실력 첫 클리어 20~30%(기획안). 판 수가 적어 흔들리니 조금 넓게 본다.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/run_state.dart';

import '../../tool/run_sim.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final table = EnhanceTable.fromJson(
    readJson('assets/data/enhance_table.json'),
  );
  final catalog = CharmCatalog.fromJson(
    readJson('assets/data/charms.json'),
    readJson('assets/data/curses.json'),
    readJson('assets/data/events.json'),
  );

  double clearRate(Skill skill, {RunMode mode = RunMode.normal}) {
    const runs = 1500;
    return simulate(table, catalog, mode, skill, runs, 2024).cleared / runs;
  }

  test('보통 실력의 일반 모드 클리어율은 목표(20~30%) 근처', () {
    final rate = clearRate(skills[1]);
    expect(rate, inInclusiveRange(0.20, 0.34), reason: '클리어율 $rate');
  });

  test('왕실 특수 규칙 4가지의 성공률이 서로 비슷하다(차이 12%p 안)', () {
    // 규칙마다 1천 번쯤 해 보도록 6000판. 조정 전에는 차이가 약 30%p였다.
    final stats = simulate(
      table,
      catalog,
      RunMode.normal,
      skills[1],
      6000,
      2024,
    );
    final rates = {for (final r in RoyalRule.values) r: stats.royalRate(r)};
    final sorted = rates.values.toList()..sort();
    expect(sorted.last - sorted.first, lessThan(0.12), reason: '$rates');
  });

  test('실력이 좋을수록 더 자주 깬다(초보 < 숙련)', () {
    expect(clearRate(skills[0]), lessThan(clearRate(skills[2])));
  });

  test('하드 모드는 일반 모드보다 어렵다', () {
    expect(
      clearRate(skills[1], mode: RunMode.hard),
      lessThan(clearRate(skills[1])),
    );
  });
}
