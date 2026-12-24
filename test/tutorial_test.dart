// 튜토리얼(23단계) 테스트: 첫 판 첫날 손님 셋이 한 줄씩 가르치고, 한 번 보면 끝난다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/tutorial_test.dart`

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/day_event.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/tutorial.dart';
import 'package:forge_gambler/meta/profile.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/ui/screens/settings_screen.dart';
import 'package:material_ui/material_ui.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final full = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
  readJson('assets/data/events.json'),
);

final table = EnhanceTable.fromJson(readJson('assets/data/enhance_table.json'));

/// 사건 카드가 나오지 않는(사건 목록이 빈) 판. 1일째, 동네 주민 다섯 명.
RunState newRun({bool tutorial = true}) {
  final catalog = CharmCatalog(
    charms: full.charms,
    slots: full.slots,
    curses: full.curses,
    events: EventCatalog.empty,
  );
  final run = RunState()
    ..charmCatalog = catalog
    ..tutorial = tutorial;
  run.session = ForgeSession(
    EnhanceEngine(table),
    startGold: 200,
    customers: ScriptedCustomers([
      for (var i = 0; i < 5; i++)
        Order(kind: CustomerKind.villager, startLevel: 0, target: 3),
    ]),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  return run;
}

String bubbleText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byKey(const ValueKey('tutorial-bubble')),
        matching: find.byType(Text),
      ),
    )
    .data!;

void main() {
  group('튜토리얼 규칙', () {
    test('기획안대로 모두 합쳐 3줄이고, 한 줄은 짧다', () {
      expect(Tutorial.lines, hasLength(3));
      for (final line in Tutorial.lines) {
        expect(line.length, lessThanOrEqualTo(40), reason: line);
      }
    });

    test('1일째 1~3번 손님만 한 줄씩 말한다', () {
      for (var n = 1; n <= 3; n++) {
        expect(
          Tutorial.lineFor(active: true, today: 1, customerNumber: n),
          Tutorial.lines[n - 1],
        );
      }
      expect(Tutorial.lineFor(active: true, today: 1, customerNumber: 0), null);
      expect(Tutorial.lineFor(active: true, today: 1, customerNumber: 4), null);
      expect(Tutorial.lineFor(active: true, today: 2, customerNumber: 1), null);
      expect(
        Tutorial.lineFor(active: false, today: 1, customerNumber: 1),
        null,
      );
    });

    test('판 정보: 손님이 카운터에 있을 때 그 손님의 줄을 돌려준다', () {
      final run = newRun();
      run.session!.startDay(1);
      expect(run.tutorialLine, Tutorial.lines[0]);
      run.session!.rejectOffer();
      expect(run.tutorialLine, Tutorial.lines[1]);
      // 튜토리얼 판이 아니면 아무 말도 하지 않는다.
      final plain = newRun(tutorial: false);
      plain.session!.startDay(1);
      expect(plain.tutorialLine, null);
    });

    test('판을 저장했다가 되살려도 튜토리얼 판인지가 남는다', () {
      final run = newRun();
      run.session!.startDay(1);
      final json = jsonDecode(jsonEncode(RunSave.encode(run)!));
      final back = RunSave.decode(
        (json as Map).cast(),
        table: table,
        catalog: full,
      )!;
      expect(back.tutorial, isTrue);
      // 옛 저장 파일(값 없음)은 튜토리얼 없이 읽는다.
      final old = Map<String, Object?>.from(json)..remove('tutorial');
      expect(
        RunSave.decode(old, table: table, catalog: full)!.tutorial,
        isFalse,
      );
    });

    test('명성 기록: 본 것을 저장하고, 옛 파일은 판을 끝냈으면 본 것으로 친다', () {
      final p = Profile();
      expect(p.wantsTutorial, isTrue);
      p.markTutorialDone();
      final back = Profile()..loadSave(jsonDecode(jsonEncode(p.toSave())));
      expect(back.tutorialDone, isTrue);
      back.resetTutorial();
      expect(back.wantsTutorial, isTrue);

      final veteran = Profile()
        ..loadSave({'version': Profile.version, 'runsFinished': 2});
      expect(veteran.tutorialDone, isTrue);
      final newbie = Profile()..loadSave({'version': Profile.version});
      expect(newbie.tutorialDone, isFalse);
    });
  });

  group('튜토리얼 화면', () {
    setUp(() => AutoSave.instance.resetForTest());

    testWidgets('첫 손님 말풍선이 뜨고, 거절하면 다음 손님이 다음 줄을 말한다', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: ForgeScreen(run: newRun(), clock: () => Duration.zero),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('tutorial-bubble')), findsOneWidget);
      expect(bubbleText(tester), Tutorial.lines[0]);

      await tester.tap(find.byKey(const ValueKey('reject')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(bubbleText(tester), Tutorial.lines[1]);
    });

    testWidgets('튜토리얼 판이 아니면 말풍선이 없다', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: ForgeScreen(
            run: newRun(tutorial: false),
            clock: () => Duration.zero,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('tutorial-bubble')), findsNothing);
    });

    testWidgets('설정의 [다시 보기]를 누르면 다음 새 판에서 다시 가르친다', (tester) async {
      final profile = AutoSave.instance.profile..markTutorialDone();
      await tester.pumpWidget(const MaterialApp(home: SettingsScreen()));
      await tester.pump();
      expect(find.text('다시 보기'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('setting-tutorial')));
      await tester.pump();
      expect(profile.wantsTutorial, isTrue);
      expect(find.text('다음 새 판에서 나와요'), findsOneWidget);
    });
  });
}
