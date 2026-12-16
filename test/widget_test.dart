import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/app.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:material_ui/material_ui.dart';

/// 정해 둔 순서대로 굴림 값을 내놓는 가짜 난수 생성기.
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

ForgeSession sessionWith(List<int> rolls) => ForgeSession(
  EnhanceEngine(
    EnhanceTable.fromJson(
      jsonDecode(File('assets/data/enhance_table.json').readAsStringSync())
          as Map<String, dynamic>,
    ),
    random: FixedRandom(rolls),
  ),
);

/// 영업 화면만 따로 띄운다. 갤럭시 S25+와 비슷한 세로 화면 크기로 맞춘다.
Future<void> pumpForge(WidgetTester tester, ForgeSession session) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: ForgeScreen(session: session)));
}

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  testWidgets('타이틀 화면에 게임 이름과 시작 버튼이 보인다', (tester) async {
    await tester.pumpWidget(const ForgeGamblerApp());
    // 배경 애니메이션이 계속 돌기 때문에 pumpAndSettle 대신 한 프레임만 진행한다.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('대장간 도박사'), findsOneWidget);
    expect(find.text('영업 시작'), findsOneWidget);
  });

  testWidgets('영업 시작을 누르면 확률표를 읽고 영업 화면이 열린다', (tester) async {
    await tester.pumpWidget(const ForgeGamblerApp());
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('영업 시작'));
    // 화면 전환 애니메이션과 확률표 읽기를 기다린다.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.byType(ForgeScreen), findsOneWidget);
    expect(find.text('망치'), findsOneWidget);
    expect(textOf(tester, 'gold'), '100');
    expect(textOf(tester, 'level'), '+0');
    expect(find.text('성공 95%'), findsOneWidget);
  });

  testWidgets('망치를 누르면 골드가 줄고 결과가 화면에 나온다', (tester) async {
    await pumpForge(tester, sessionWith([0, 99]));

    await tester.tap(find.text('망치'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'gold'), '98');
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'result'), '성공! +0 → +1');
    expect(find.text('성공 90%'), findsOneWidget); // +1의 확률로 바뀜

    await tester.tap(find.text('망치'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(textOf(tester, 'gold'), '96');
    expect(textOf(tester, 'level'), '+1');
    expect(textOf(tester, 'result'), '유지. +1 그대로');
  });

  testWidgets('파괴되면 잠깐 뒤 새 무기 받기 버튼이 나온다', (tester) async {
    // +0~+4 성공 다섯 번, +5에서 99는 파괴
    await pumpForge(tester, sessionWith([0, 0, 0, 0, 0, 99]));

    for (var i = 0; i < 6; i++) {
      await tester.tap(find.text('망치'));
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(textOf(tester, 'level'), '파괴');
    expect(textOf(tester, 'result'), '파괴! +5 무기가 부서졌어요');
    expect(find.text('새 무기 받기'), findsOneWidget);

    // 파괴 연출 1.2초 동안은 눌러도 반응하지 않는다.
    await tester.tap(find.text('새 무기 받기'));
    await tester.pump();
    expect(textOf(tester, 'level'), '파괴');

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.tap(find.text('새 무기 받기'));
    await tester.pump();
    expect(textOf(tester, 'level'), '+0');
    expect(find.text('망치'), findsOneWidget);
  });
}
