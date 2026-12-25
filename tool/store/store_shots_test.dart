// 26단계: 스토어 등록용 화면 캡처를 만드는 도구(일반 테스트에서는 건너뜀).
//
// 실제 게임 화면 위젯을 1080×1920(9:16, 구글 플레이 휴대전화 스크린샷 규격)으로
// 그려서 PNG로 저장한다. 그림은 모두 게임이 코드로 그린 것이라 저작권 걱정이 없다.
//
// 실행 위치: 레포 맨 위 폴더 (리눅스·WSL 터미널)
//   flutter test tool/store/store_shots_test.dart \
//     --dart-define=STORE_SHOTS=true \
//     --dart-define=STORE_FONT=/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc
//
// - STORE_FONT: 한글이 들어 있는 글꼴 파일 경로. 테스트 화면은 기본으로 네모 글꼴을
//   쓰기 때문에, 캡처할 때만 이 글꼴을 빌려 글자를 그린다(앱에는 넣지 않음).
// - 결과: docs/store/screenshots/01_title.png … 04_codex.png
//
// 폰에서 직접 찍은 캡처가 있으면 그쪽이 기기 글꼴 그대로라 더 좋다. 이 도구는 초안용이다.

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/weapon.dart';
import 'package:forge_gambler/nav/routes.dart';
import 'package:forge_gambler/ui/forge_screen.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/ui/palette.dart';
import 'package:forge_gambler/ui/screens/codex_screen.dart';
import 'package:forge_gambler/ui/screens/shop_screen.dart';
import 'package:material_ui/material_ui.dart';

const _on = bool.fromEnvironment('STORE_SHOTS');
const _font = String.fromEnvironment('STORE_FONT');
const _outDir = 'docs/store/screenshots';

Map<String, dynamic> _json(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// 캡처할 때만 쓰는 한글 글꼴을 앱이 쓰는 글꼴 이름(Roboto) 자리에 넣는다.
Future<void> _loadFont() async {
  final bytes = File(_font).readAsBytesSync();
  final loader = FontLoader('Roboto')
    ..addFont(Future.value(ByteData.view(bytes.buffer)));
  await loader.load();
}

/// 화면 하나를 그려서 PNG로 저장한다.
Future<void> _shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('shot')),
  );
  await tester.runAsync(() async {
    // 밀도 3배로 그려서 1080×1920 픽셀 그림을 만든다.
    final image = await boundary.toImage(pixelRatio: 3);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory(_outDir).createSync(recursive: true);
    File('$_outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

/// 1080×1920 화면(논리 크기 360×640, 밀도 3)으로 위젯을 띄운다.
Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('shot'),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Roboto',
          scaffoldBackgroundColor: Palette.nightDeep,
        ),
        home: home,
      ),
    ),
  );
}

/// 파일 읽기가 끝나도록 진짜 시간을 조금씩 흘린다.
Future<void> _settle(WidgetTester tester, {String? untilText}) async {
  for (var i = 0; i < 80; i++) {
    if (i > 10 &&
        (untilText == null || find.text(untilText).evaluate().isNotEmpty)) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

ForgeSession _session(
  Order order,
  List<String> charms,
  CharmCatalog catalog, {
  int gold = 100,
}) {
  final s = ForgeSession(
    EnhanceEngine(
      EnhanceTable.fromJson(_json('assets/data/enhance_table.json')),
      seed: 7,
    ),
    startGold: gold,
    customers: ScriptedCustomers([order]),
    charms: CharmLoadout(random: Random(3)),
  );
  for (final id in charms) {
    s.addCharm(catalog.byId(id)!);
  }
  return s;
}

void main() {
  setUp(() => rootBundle.clear());
  final catalog = CharmCatalog.fromJson(
    _json('assets/data/charms.json'),
    _json('assets/data/curses.json'),
  );

  testWidgets('스토어 스크린샷', skip: !_on || _font.isEmpty, (tester) async {
    await tester.runAsync(_loadFont);

    // 1) 타이틀
    await _pump(
      tester,
      Builder(
        builder: (context) => Navigator(
          onGenerateRoute: (s) =>
              Routes.onGenerateRoute(const RouteSettings(name: Routes.title)),
        ),
      ),
    );
    await _settle(tester);
    await tester.pump(const Duration(milliseconds: 800));
    await _shoot(tester, '01_title');

    // 2) 영업: 기사 주문, +6 무기, 부적 3장. 다음 시도가 +7이라 긴장 연출이 켜진다.
    final run = RunState()..charmCatalog = catalog;
    run.session = _session(
      const Order(kind: CustomerKind.knight, startLevel: 6, target: 8),
      ['cat_paw', 'gambler_dice', 'red_moon'],
      catalog,
      gold: 340,
    );
    await _pump(
      tester,
      ForgeScreen(run: run, session: run.session, clock: () => Duration.zero),
    );
    await _settle(tester, untilText: '받기');
    if (find.byKey(const ValueKey('event-close')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('event-close')));
    }
    await tester.pump();
    await tester.tap(find.text('받기'));
    await tester.pump(const Duration(milliseconds: 600));
    await _shoot(tester, '02_forge');

    // 3) 부적 상점
    final shopRun = RunState()
      ..charmCatalog = catalog
      ..session = _session(
        const Order(kind: CustomerKind.villager, startLevel: 0, target: 3),
        ['cat_paw'],
        catalog,
        gold: 260,
      );
    await _pump(tester, ShopScreen(run: shopRun));
    await _settle(tester);
    await _shoot(tester, '03_shop');

    // 4) 도감: 몇 판 한 사람처럼 무기 3종과 부적 14종을 채운 뒤 부적 탭을 찍는다.
    OrderRecord rec(WeaponKind w, int level) => OrderRecord(
      day: 1,
      order: Order(
        kind: CustomerKind.knight,
        weapon: w,
        startLevel: 0,
        target: level,
      ),
      outcome: OrderOutcome.delivered,
      level: level,
      goldChange: 0,
    );
    AutoSave.instance.profile.codex.record(
      records: [
        rec(WeaponKind.sword, 10),
        rec(WeaponKind.axe, 8),
        rec(WeaponKind.hammer, 6),
      ],
      charmIds: const [
        'charcoal',
        'true_anvil',
        'cat_paw',
        'cold_bucket',
        'gambler_dice',
        'red_moon',
        'phoenix_ash',
        'lucky_horseshoe',
        'bellows',
        'forge_cat',
        'dragon_breath',
        'shooting_star',
        'hourglass',
        'golden_tongs',
      ],
    );
    await _pump(tester, const CodexScreen(initialTab: CodexTab.charms));
    await _settle(tester);
    await _shoot(tester, '04_codex');

    await tester.pumpWidget(const SizedBox());
  });
}
