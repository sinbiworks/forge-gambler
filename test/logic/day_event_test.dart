// 아침 사건 카드(20단계) 테스트. 화면 없이 규칙만 확인한다.
//
// 실행 위치: 레포 맨 위 폴더에서 `flutter test test/logic/day_event_test.dart`

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/day_event.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';
import 'package:forge_gambler/ui/event_card.dart';

Map<String, dynamic> readJson(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

final table = EnhanceTable.fromJson(readJson('assets/data/enhance_table.json'));
final full = CharmCatalog.fromJson(
  readJson('assets/data/charms.json'),
  readJson('assets/data/curses.json'),
  readJson('assets/data/events.json'),
);

/// 사건 [id] 하나만 들어 있는 부적 목록(그 사건이 반드시 뽑힌다).
CharmCatalog only(String id) => CharmCatalog(
  charms: full.charms,
  slots: full.slots,
  curses: full.curses,
  events: EventCatalog([full.events.byId(id)!]),
);

Order adventurer({int start = 5, int target = 8}) =>
    Order(kind: CustomerKind.adventurer, startLevel: start, target: target);

/// [catalog]로 골드 [gold] 판을 열고, [day]일째 아침을 준비한 판 정보.
RunState runWith(CharmCatalog catalog, {int gold = 500, int day = 2}) {
  final run = RunState()
    ..charmCatalog = catalog
    ..day = day;
  final s = ForgeSession(
    EnhanceEngine(table),
    startGold: gold,
    customers: ScriptedCustomers([for (var i = 0; i < 20; i++) adventurer()]),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  run.session = s;
  run.prepareDay(random: Random(1));
  s.startDay(day);
  return run;
}

void main() {
  group('사건 목록', () {
    test('events.json을 읽는다: 10종 넘게, id는 겹치지 않고, 그림이 다 있다', () {
      final events = full.events.events;
      expect(events.length, greaterThanOrEqualTo(10));
      for (final e in events) {
        expect(eventIcons.containsKey(e.icon), isTrue, reason: e.id);
        expect(e.weight, greaterThan(0), reason: e.id);
        if (e.hasChoice) expect(e.options.length, 2, reason: e.id);
      }
    });

    test('사건 그림은 모두 12×12 칸이고 정해진 색 글자만 쓴다', () {
      const letters = '.KSCTWYLORDBGPH';
      for (final entry in eventIcons.entries) {
        expect(entry.value.length, 12, reason: entry.key);
        for (final row in entry.value) {
          expect(row.length, 12, reason: '${entry.key}: $row');
          for (final ch in row.split('')) {
            expect(letters.contains(ch), isTrue, reason: '${entry.key}: $ch');
          }
        }
      }
    });

    test('1일째는 나쁜 사건·고르는 사건이 나오지 않는다', () {
      final rng = Random(7);
      for (var i = 0; i < 200; i++) {
        final e = full.events.draw(1, random: rng)!;
        expect(e.minDay, 1);
        expect(e.hasChoice, isFalse);
        expect(e.tone, isNot(EventTone.bad));
      }
    });

    test('이번 판에 나온 사건은 다른 사건이 남아 있으면 다시 뽑지 않는다', () {
      final rng = Random(3);
      final seen = <String>{};
      final able = full.events.events.where((e) => e.minDay <= 5).length;
      for (var i = 0; i < able; i++) {
        final e = full.events.draw(5, seen: seen, random: rng)!;
        expect(seen.add(e.id), isTrue, reason: '${e.id}가 다시 나왔어요');
      }
      // 다 본 뒤에는 다시 나온다.
      expect(full.events.draw(5, seen: seen, random: rng), isNotNull);
    });
  });

  group('하루 효과', () {
    test('하루에 한 번만 뽑고, 같은 날 다시 준비해도 같은 사건', () {
      final run = runWith(full);
      final first = run.eventToday;
      expect(first, isNotNull);
      run.prepareDay(random: Random(99));
      expect(run.eventToday, same(first));
    });

    test('장터 날: 손님 +1명, 보수 +20%', () {
      final run = runWith(only('market_day'));
      final s = run.session!;
      expect(s.totalCustomersToday, 4);
      expect(s.payOf(adventurer()), (adventurer().pay * 1.2).round());
    });

    test('대장간 화재: +6 이상을 노리는 시도에서 파괴 +5%p', () {
      final fire = runWith(only('fire'));
      final calm = runWith(only('quiet_morning'));
      for (final r in [fire, calm]) {
        r.session!.acceptOffer(); // +5에서 시작, 다음 시도는 +6
      }
      expect(
        fire.session!.nextOdds!.destroy,
        calm.session!.nextOdds!.destroy + 5,
      );
    });

    test('다음 날로 넘어가면 어제 사건 효과는 떨어진다', () {
      final run = runWith(only('market_day'));
      run.closeDay();
      run.nextDay();
      expect(run.session!.customersToday, 3);
    });

    test('고르지 않는 사건은 카드를 닫으면 끝', () {
      final run = runWith(only('quiet_morning'));
      expect(run.eventCardPending, isTrue);
      expect(run.eventNeedsChoice, isFalse);
      run.dismissEventCard();
      expect(run.eventCardPending, isFalse);
    });
  });

  group('고르는 사건', () {
    test('세금 징수관: 고르기 전에는 카드를 닫을 수 없다', () {
      final run = runWith(only('tax_collector'));
      expect(run.eventNeedsChoice, isTrue);
      run.dismissEventCard();
      expect(run.eventCardPending, isTrue);
    });

    test('세금 징수관 "세금 내기": 가진 골드의 10%를 낸다', () {
      final run = runWith(only('tax_collector'), gold: 505);
      expect(run.chooseEvent(0), isTrue);
      expect(run.gold, 455); // 505의 10% = 50(내림)
      expect(run.reputation, RunState.startReputation);
      expect(run.eventCardPending, isFalse);
      expect(run.chooseEvent(1), isFalse, reason: '두 번은 못 고른다');
    });

    test('세금 징수관 "버티기": 평판 하트 -1, 하트가 1개면 고를 수 없다', () {
      final run = runWith(only('tax_collector'));
      expect(run.chooseEvent(1), isTrue);
      expect(run.reputation, RunState.startReputation - 1);
      expect(run.gold, 500);

      final low = runWith(only('tax_collector'));
      low.reputation = 1;
      expect(low.eventOptionBlock(1), isNotNull);
      expect(low.chooseEvent(1), isFalse);
      expect(low.eventOptionBlock(0), isNull);
    });

    test('좀도둑 "경비 부르기"는 20골드, 모자라면 고를 수 없다. "그냥 두기"는 보수 -20%', () {
      final rich = runWith(only('thief'), gold: 100, day: 3);
      expect(rich.chooseEvent(0), isTrue);
      expect(rich.gold, 80);

      final poor = runWith(only('thief'), gold: 10, day: 3);
      expect(poor.eventOptionBlock(0), '골드가 모자라요');
      expect(poor.chooseEvent(1), isTrue);
      expect(
        poor.session!.payOf(adventurer()),
        (adventurer().pay * 0.8).round(),
      );
    });
  });

  test('저장했다가 되살려도 같은 사건, 고른 것, 효과가 남는다', () {
    RunState roundTrip(RunState run) => RunSave.decode(
      jsonDecode(jsonEncode(RunSave.encode(run))) as Map<String, Object?>,
      table: table,
      catalog: full,
    )!;

    final market = runWith(only('market_day'))..dismissEventCard();
    final a = roundTrip(market);
    expect(a.eventToday?.id, 'market_day');
    expect(a.eventCardPending, isFalse);
    expect(a.session!.customersToday, 4);

    final thief = runWith(only('thief'), gold: 10, day: 3)..chooseEvent(1);
    final b = roundTrip(thief);
    expect(b.eventChoiceToday?.label, '그냥 두기');
    expect(b.session!.payOf(adventurer()), (adventurer().pay * 0.8).round());

    // 고르기 전에 껐다 켜면 다시 골라야 한다(나쁜 사건을 피할 수 없다).
    final tax = runWith(only('tax_collector'));
    final c = roundTrip(tax);
    expect(c.eventToday?.id, 'tax_collector');
    expect(c.eventNeedsChoice, isTrue);
  });
}
