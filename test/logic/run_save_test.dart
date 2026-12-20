// 자동 저장 테스트(14단계): 판을 저장하고 되살렸을 때 같은 자리인지, 저장소가 잘 쓰는지.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/run_save_test.dart`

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
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/logic/weapon.dart';
import 'package:forge_gambler/save/auto_save.dart';
import 'package:forge_gambler/save/save_store.dart';
import 'package:forge_gambler/settings/app_settings.dart';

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

const knightAxe = Order(
  kind: CustomerKind.knight,
  weapon: WeaponKind.axe,
  startLevel: 5,
  target: 7,
);

/// 2일째 영업 중인 판: 부적 3장(하나는 강화), 기록 몇 줄, 주문 진행 중.
RunState playedRun({List<int> rolls = const [0]}) {
  final run = RunState()..charmCatalog = catalog;
  final s = ForgeSession(
    EnhanceEngine(table, random: FixedRandom(rolls)),
    startGold: 500,
    customers: ScriptedCustomers([knightAxe]),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  run.session = s;
  s.startDay(1);
  s.rejectOffer(); // 공짜 거절
  s.rejectOffer(); // 평판 -1
  s.acceptOffer();
  s.hammer(); // +5 → +6
  s.hammer(); // +6 → +7
  s.deliver();
  s.settleDay();
  run.nextDay();
  s.startDay(2);
  expect(run.buyCharm(catalog.byId('charcoal')!), BuyResult.bought);
  s.addCharm(catalog.byId('cold_bucket')!);
  s.addCharm(catalog.byId('gambler_dice')!);
  expect(s.empowerCharmAt(1), isTrue); // 식은 물통 강화
  s.acceptOffer();
  s.hammer();
  return run;
}

/// JSON 글자로 바꿨다가(파일에 쓰는 것과 같게) 되살린다.
RunState roundTrip(RunState run) {
  final text = jsonEncode(RunSave.encode(run));
  final back = RunSave.decode(
    (jsonDecode(text) as Map).cast(),
    table: table,
    catalog: catalog,
  );
  expect(back, isNotNull);
  return back!;
}

void main() {
  group('판 저장과 되살리기', () {
    test('골드·날·단계·주문·기록·평판이 그대로 돌아온다', () {
      final run = playedRun();
      final s = run.session!;
      final back = roundTrip(run);
      final b = back.session!;
      expect(back.mode, run.mode);
      expect(back.day, 2);
      expect(b.day, 2);
      expect(b.gold, s.gold);
      expect(b.level, s.level);
      expect(b.hasWeapon, s.hasWeapon);
      expect(b.hammerCount, s.hammerCount);
      expect(b.bestLevel, s.bestLevel);
      expect(back.reputation, 2);
      expect(b.order!.toSave(), s.order!.toSave());
      expect(b.offer, isNull);
      expect(b.records.map((r) => r.toSave()).toList(), [
        for (final r in s.records) r.toSave(),
      ]);
      expect(b.records[1].reputationChange, -1);
      expect(b.isDaySettled, isFalse, reason: '2일째는 아직 마감 전');
      expect(b.interestOn(1), s.interestOn(1));
    });

    test('부적과 강화, 쓴 기록, 산 값이 돌아온다', () {
      final run = playedRun();
      final s = run.session!;
      final back = roundTrip(run);
      final b = back.session!;
      expect(
        b.charms.charms.map((c) => c.id),
        s.charms.charms.map((c) => c.id),
      );
      expect(b.charms.charms[1].empowered, isTrue);
      expect(b.charms.charms[1].text, s.charms.charms[1].text);
      expect(b.charms.dice, s.charms.dice, reason: '미리 굴린 주사위 눈도 그대로');
      expect(b.nextOdds, s.nextOdds);
      expect(b.nextCost, s.nextCost);
      // 산 값의 절반으로 판다(10단계 규칙이 저장 뒤에도 지켜진다).
      expect(back.sellCharm(0), run.sellCharm(0));
    });

    test('왕실 주문 특수 규칙도 저장된다', () {
      const royal = Order(
        kind: CustomerKind.royal,
        weapon: WeaponKind.shield,
        startLevel: 1,
        target: 8,
        royalRule: RoyalRule.halfWindow,
      );
      expect(Order.fromSave(royal.toSave()).royalRule, RoyalRule.halfWindow);
      expect(Order.fromSave(royal.toSave()).isRoyal, isTrue);
    });

    test('파괴는 결과가 나온 뒤에 저장되므로 되살려도 파괴된 채다', () {
      final run = RunState()..charmCatalog = catalog;
      final s = ForgeSession(
        EnhanceEngine(table, random: FixedRandom([99])),
        startGold: 500,
        customers: ScriptedCustomers([
          const Order(kind: CustomerKind.adventurer, startLevel: 5, target: 9),
        ]),
        charms: CharmLoadout(slots: catalog.slots),
      );
      run.session = s;
      s.startDay(1);
      s.acceptOffer();
      expect(s.hammer()!.isDestroyed, isTrue);
      final b = roundTrip(run).session!;
      expect(b.hasWeapon, isFalse);
      expect(b.order, isNull);
      expect(b.lastRecord!.outcome, OrderOutcome.destroyed);
      expect(b.reputation, 2);
      expect(b.gold, s.gold);
    });

    test('하루 정산을 마친 날은 그 표시가 남는다(다시 켜면 하루 정산 화면으로)', () {
      final run = playedRun();
      final s = run.session!;
      s.giveUp();
      s.callNextCustomer();
      while (s.offer != null) {
        s.reputation = 3;
        s.rejectOffer();
      }
      expect(s.isDayDone, isTrue);
      s.settleDay();
      final b = roundTrip(run).session!;
      expect(b.isDaySettled, isTrue);
      expect(b.isDayDone, isTrue);
    });

    test('떠돌이 상인을 이미 만났거나 내놓은 부적이 그대로다', () {
      final run = playedRun();
      run.day = 3;
      run.session!.startDay(3);
      final offers = run.merchantOffers();
      final back = roundTrip(run);
      expect(back.merchantHere, isTrue);
      expect(back.merchantOffers().map((c) => c.id), offers.map((c) => c.id));
      run.leaveMerchant();
      expect(roundTrip(run).merchantHere, isFalse);
    });

    test('영업을 열기 전 판은 저장할 것이 없다', () {
      expect(RunSave.encode(RunState()), isNull);
    });

    test('다른 버전이나 깨진 값은 되살리지 않는다(앱이 멈추지 않는다)', () {
      final json = RunSave.encode(playedRun())!;
      expect(
        RunSave.decode(
          {...json, 'version': 999},
          table: table,
          catalog: catalog,
        ),
        isNull,
      );
      expect(
        RunSave.decode(
          {...json, 'mode': '없는 모드'},
          table: table,
          catalog: catalog,
        ),
        isNull,
      );
      expect(
        RunSave.decode(
          {'version': RunSave.version},
          table: table,
          catalog: catalog,
        ),
        isNull,
      );
    });

    test('목록에서 빠진 부적 id는 건너뛴다', () {
      final json = RunSave.encode(playedRun())!;
      final session = (json['session'] as Map).cast<String, Object?>();
      final charms = (session['charms'] as Map).cast<String, Object?>();
      final list = [
        ...(charms['charms'] as List),
        {'id': '없어진_부적', 'empowered': false},
      ];
      final b = RunSave.decode(
        {
          ...json,
          'session': {
            ...session,
            'charms': {...charms, 'charms': list},
          },
        },
        table: table,
        catalog: catalog,
      )!.session!;
      expect(b.charms.charms.length, 3);
    });
  });

  group('저장소', () {
    test('파일 저장소: 쓰고, 읽고, 지운다(임시 파일 없이)', () async {
      final dir = Directory.systemTemp.createTempSync('forge_save_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      final store = FileSaveStore(folder: () async => dir);
      expect(await store.read('a'), isNull);
      await store.write('a', '{"x":1}');
      await store.write('a', '{"x":2}');
      expect(await store.read('a'), '{"x":2}');
      expect(dir.listSync().map((f) => f.path.split('/').last), [
        'a.json',
      ], reason: '.tmp 파일이 남지 않는다');
      await store.delete('a');
      expect(await store.read('a'), isNull);
      await store.delete('a'); // 없어도 괜찮다
    });

    test('자동 저장: 저장한 판을 불러오고, 지우면 사라진다', () async {
      final store = MemorySaveStore();
      await AutoSave.instance.resetForTest(store);
      final run = playedRun();
      AutoSave.instance.save(run);
      await AutoSave.instance.flush();
      await Future<void>.delayed(Duration.zero);
      expect(AutoSave.instance.savedRun.value?.dayLabel, '2/5일');
      final back = await AutoSave.instance.loadRun(
        table: table,
        catalog: catalog,
      );
      expect(back!.session!.gold, run.session!.gold);
      await AutoSave.instance.clear();
      await Future<void>.delayed(Duration.zero);
      expect(AutoSave.instance.savedRun.value, isNull);
      expect(await store.read(AutoSave.runKey), isNull);
      expect(
        await AutoSave.instance.loadRun(table: table, catalog: catalog),
        isNull,
      );
    });

    test('자동 저장: 앱을 다시 켜면(init) 저장된 판 요약과 설정을 읽는다', () async {
      final store = MemorySaveStore();
      await AutoSave.instance.resetForTest(store);
      AutoSave.instance.save(playedRun());
      await AutoSave.instance.flush();
      await AutoSave.instance.init();
      AppSettings.instance.soundOn = false; // 바꾸면 바로 저장
      await Future<void>.delayed(Duration.zero);
      // 앱을 끈 것처럼: 메모리의 설정을 처음 값으로 돌린다(다른 저장소에 써서 원래 파일은 그대로).
      await AutoSave.instance.resetForTest(MemorySaveStore());
      AppSettings.instance.reset();
      expect(AppSettings.instance.soundOn, isTrue);

      // 앱을 다시 켠 것처럼: 요약을 지우고 init을 다시 부른다.
      await AutoSave.instance.resetForTest(store);
      await AutoSave.instance.init();
      expect(AutoSave.instance.savedRun.value?.modeLabel, '일반 모드');
      expect(AutoSave.instance.savedRun.value?.dayLabel, '2/5일');
      expect(AppSettings.instance.soundOn, isFalse);
      AppSettings.instance.reset();
      await AutoSave.instance.resetForTest();
    });

    test('자동 저장: 깨진 파일은 불러오지 않고 지운다', () async {
      final store = MemorySaveStore();
      await AutoSave.instance.resetForTest(store);
      await store.write(AutoSave.runKey, '{깨진 글자');
      expect(
        await AutoSave.instance.loadRun(table: table, catalog: catalog),
        isNull,
      );
      expect(await store.read(AutoSave.runKey), isNull);
      await AutoSave.instance.resetForTest();
    });
  });
}
