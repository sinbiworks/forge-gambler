// 명성 상점·해금·치장 화면 테스트(16단계).
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/fame_shop_test.dart`

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/meta/cosmetics.dart';
import 'package:forge_gambler/meta/upgrades.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/ui/screens/cosmetic_shop_screen.dart';
import 'package:forge_gambler/ui/screens/result_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'navigation_test.dart' show startApp, tapText, onTop, textOf;
import 'widget_test.dart' show sessionWith;

/// 명성 상점을 바로 띄운다.
Future<void> pumpShop(
  WidgetTester tester, {
  FameTab tab = FameTab.upgrades,
}) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.75;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: CosmeticShopScreen(initialTab: tab)),
  );
  await tester.pump();
}

/// 파일 읽기(부적 목록)가 끝나 [finder]가 보일 때까지 진짜 시간을 조금씩 흘린다.
Future<void> waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// [row] 줄 안의 버튼(사기·올리기·해금 또는 입히기)을 누른다.
Future<void> tapIn(WidgetTester tester, String row, String button) async {
  final f = find.descendant(
    of: find.byKey(ValueKey(row)),
    matching: find.byKey(ValueKey(button)),
  );
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await tester.pump();
  await tester.pump(); // 프로필 알림(다음 차례)까지
}

void main() {
  setUp(rootBundle.clear);
  setUp(() => AutoSave.instance.resetForTest());

  testWidgets('영구 강화를 올리면 명성이 줄고 단계 점이 찬다', (tester) async {
    AutoSave.instance.profile.fame = 120;
    await pumpShop(tester);
    expect(textOf(tester, 'fame'), '명성 120');

    await tapIn(tester, 'upgrade-vault', 'buy');
    expect(textOf(tester, 'fame'), '명성 70');
    expect(AutoSave.instance.profile.upgradeLevel(Upgrade.vault), 1);
    expect(find.textContaining('두둑한 금고  ●○○'), findsOneWidget);

    // 100이 모자라 두 번째 단계는 못 산다(버튼이 꺼져 있음).
    await tapIn(tester, 'upgrade-vault', 'buy');
    expect(AutoSave.instance.profile.upgradeLevel(Upgrade.vault), 1);
  });

  testWidgets('치장: 누르면 입혀 보고, 사면 바로 입힌다', (tester) async {
    AutoSave.instance.profile.fame = 300;
    await pumpShop(tester, tab: FameTab.cosmetics);
    expect(find.byKey(const ValueKey('cosmetic-preview')), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(const ValueKey('cosmetic-anvil_gold')),
    );
    await tester.tap(find.text('황금 모루'));
    await tester.pump();
    expect(textOf(tester, 'preview-label'), '입혀 보는 중: 황금 모루');
    expect(AutoSave.instance.profile.fame, 300); // 입혀 보기는 공짜

    await tapIn(tester, 'cosmetic-anvil_gold', 'buy');
    expect(AutoSave.instance.profile.fame, 50);
    expect(
      AutoSave.instance.profile.equippedId(CosmeticKind.anvil),
      'anvil_gold',
    );
    // 기본 모루로 되돌려 입힐 수 있다.
    await tapIn(tester, 'cosmetic-anvil_basic', 'done');
    expect(
      AutoSave.instance.profile.equippedId(CosmeticKind.anvil),
      'anvil_basic',
    );
  });

  testWidgets('해금 탭: 새 부적 25종이 잠겨 있고, 명성으로 연다', (tester) async {
    AutoSave.instance.profile.fame = 25;
    await pumpShop(tester, tab: FameTab.unlocks);
    await waitFor(tester, find.byKey(const ValueKey('unlock-count')));
    expect(textOf(tester, 'unlock-count'), startsWith('새 부적 0/25종'));

    // 일반 부적(20) 하나를 연다.
    final rows = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('unlock-') &&
          (w.key! as ValueKey<String>).value != 'unlock-count',
    );
    expect(rows, findsNWidgets(25));
    final first = AutoSave.instance.profile;
    // 일반 등급 줄을 찾아 해금한다.
    final common = find.textContaining('· 일반').first;
    final row = find.ancestor(of: common, matching: rows).first;
    final key = (tester.widget(row).key! as ValueKey<String>).value;
    await tapIn(tester, key, 'buy');
    expect(first.fame, 5);
    expect(first.unlockedCharms, hasLength(1));
    expect(textOf(tester, 'unlock-count'), startsWith('새 부적 1/25종'));
  });

  testWidgets('결과 화면: 판이 끝나면 명성을 받고, 명성 2배는 1번', (tester) async {
    final s = sessionWith([0], target: 1)..startDay(1);
    s.acceptOffer();
    s.hammer();
    s.deliver(); // 보수 80
    final run = RunState(session: s);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ResultScreen(args: ResultArgs(success: true, run: run)),
      ),
    );
    await tester.pump();
    // (80 - 망치 2)의 10% = 7, +1 × 3 = 3, 하트 3 × 5 = 15 → 25
    expect(textOf(tester, 'result-fame'), '명성 +25');
    expect(AutoSave.instance.profile.fame, 25);

    await tester.ensureVisible(find.byKey(const ValueKey('double-fame')));
    await tester.tap(find.byKey(const ValueKey('double-fame')));
    await tester.pump();
    await tester.pump();
    expect(textOf(tester, 'result-fame'), '명성 +50');
    expect(AutoSave.instance.profile.fame, 50);
    expect(find.byKey(const ValueKey('double-fame')), findsNothing);
  });

  testWidgets('영구 강화가 새 판에 적용되고, 시작 부적을 하나 고른다', (tester) async {
    final p = AutoSave.instance.profile..fame = 2000;
    p.buyUpgrade(Upgrade.trustedSign); // 하트 4
    p.buyUpgrade(Upgrade.vault); // 시작 골드 +20
    p.buyUpgrade(Upgrade.shelf); // 칸 6
    p.buyUpgrade(Upgrade.starterPick);
    await startApp(tester);
    await tapText(tester, '시작하기');
    await tapText(tester, '영업 시작');
    await tapText(tester, '일반 모드');
    await waitFor(tester, find.byKey(const ValueKey('starter-pick')));
    expect(find.byKey(const ValueKey('starter-pick')), findsOneWidget);
    final choice = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('starter-') &&
          (w.key! as ValueKey<String>).value != 'starter-pick',
    );
    expect(choice, findsNWidgets(3));
    await tester.tap(choice.first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final run = tester.widget<ForgeScreen>(onTop(ForgeScreen)).run!;
    final session = run.session!;
    expect(session.charms.charms, hasLength(1));
    expect(session.charms.slots, 6);
    expect(session.gold, 120);
    expect(run.maxReputation, 4);
    expect(textOf(tester, 'hearts'), '♥♥♥♥');
  });
}
