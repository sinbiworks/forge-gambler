// 실제 게임 규칙으로 한 판을 끝까지 돌려 보는 판 시뮬레이터(24단계 밸런스 조정용).
//
// tool/simulate.dart는 확률표만 빌린 단순한 판 모델이라, 부적·아침 사건·왕실 규칙의
// 실제 계산·임대료가 다 들어간 클리어율은 알 수 없었다. 이 도구는 화면만 빼고
// 게임과 똑같은 코드(RunState, ForgeSession, CharmShop)를 그대로 부른다.
// 그래서 assets/data의 값(확률표, 부적, 제약, 사건)이나 run_plan.dart의 임대료를
// 고치고 다시 돌리면, 실제 게임의 클리어율이 어떻게 바뀌는지 바로 볼 수 있다.
//
// 실행 위치: 레포 맨 위 폴더(pubspec.yaml이 있는 곳)
//   dart run tool/run_sim.dart                       # 일반 모드, 세 가지 실력, 1만 판씩
//   dart run tool/run_sim.dart --mode hard           # 하드 모드
//   dart run tool/run_sim.dart --runs 3000 --seed 7  # 판 수와 운 바꾸기
//
// 가상 플레이어(봇)의 행동 규칙:
// - 손님 주문은 모두 받는다. 목표에 닿으면 바로 납품한다(팁 욕심 없음).
//   돈이 모자라 더 두드릴 수 없으면 포기한다.
// - 망치 타이밍은 실력마다 가운데에서 빗나가는 정도가 다르다(아래 [Skill]).
// - 고르는 아침 사건은 고를 수 있는 첫 선택지를 고른다.
// - 하루가 끝나면 상점에서, 내일 임대료 + 여윳돈을 남기고 살 수 있는 부적을
//   비싼 것부터 산다(칸이 꽉 차면 그만). 하드 모드는 제약이 따라붙는다.
// - 떠돌이 상인: 가진 부적이 있으면 첫 부적을 강화한다(하트를 내지 않는 쪽).
// - 명성 상점 영구 강화와 해금은 없다(처음 하는 사람의 첫 클리어를 보려고).
//
// 명령줄 도구라서 결과를 print로 화면에 찍는다.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:forge_gambler/logic/charm.dart';
import 'package:forge_gambler/logic/customer.dart';
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/forge_session.dart';
import 'package:forge_gambler/logic/run_state.dart';

/// 망치 타이밍 실력.
///
/// 사람이 누르는 자리는 가운데(0.5)를 노리지만 조금씩 빗나간다. 그 빗나감을
/// 표준편차 [spread]인 정규분포로 본다(게이지 폭 1.0 기준). 게이지가 빠를수록
/// (목표 단계가 높을수록) 더 크게 빗나가게, 왕복 시간에 맞춰 늘린다.
/// 이렇게 하면 판정 창 절반(왕실 규칙)·미끄러운 손잡이(제약)·수습생의 메모(부적)처럼
/// 구역 폭을 바꾸는 효과가 실제 게임처럼 반영된다.
class Skill {
  const Skill(this.name, this.spread);
  final String name;
  final double spread;

  /// 이번 시도에 누를 자리(0~1).
  double aim(Random r, Duration period) {
    final speed = sqrt(1200 / period.inMilliseconds);
    final x = 0.5 + _gauss(r) * spread * speed;
    return x.clamp(0.0, 1.0);
  }
}

double _gauss(Random r) {
  // 박스-뮬러 방법: 고르게 뽑은 수 두 개로 정규분포 값을 만든다.
  final u = 1.0 - r.nextDouble();
  final v = r.nextDouble();
  return sqrt(-2 * log(u)) * cos(2 * pi * v);
}

/// 세 가지 실력. 기본 게이지(1.2초)에서 퍼펙트·좋음·보통·빗나감 비율은 대략
/// 초보 7/35/23/35, 보통 11/48/24/17, 숙련 18/66/14/2.
/// "보통"을 몇 판 해 본 사람으로 보고, 기획 목표(첫 클리어 20~30%)는 이 줄로 맞춘다.
const skills = [Skill('초보', 0.32), Skill('보통', 0.22), Skill('숙련', 0.13)];

/// 게이지 위 자리 [target]에 표시가 오는 시각(처음 가는 길, 0 → 1)을 찾는다.
/// 모래시계(퍼펙트 구간에서 느려짐)가 있으면 자리가 곧게 가지 않아서 반씩 좁혀 찾는다.
Duration _whenAt(ForgeSession s, double target) {
  final half = s.gaugePeriod.inMicroseconds ~/ 2;
  var lo = 0, hi = half;
  for (var k = 0; k < 30; k++) {
    final mid = (lo + hi) ~/ 2;
    if (s.markerAt(Duration(microseconds: mid)) < target) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return Duration(microseconds: hi);
}

void main(List<String> args) {
  final o = _parseArgs(args);
  Map<String, dynamic> read(String p) =>
      jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
  final table = EnhanceTable.fromJson(read(o.table));
  final catalog = CharmCatalog.fromJson(
    read('assets/data/charms.json'),
    read('assets/data/curses.json'),
    read('assets/data/events.json'),
  );

  print('대장간 도박사 판 시뮬레이터 (실제 게임 규칙)');
  print('${o.mode.label} · 실력별 ${o.runs}판 · 시드 ${o.seed}');
  print('');
  print('실력   클리어   왕실 실패  폐업   임대료  골드 바닥  평균 파괴  판 끝 골드');
  for (final skill in skills) {
    final s = simulate(table, catalog, o.mode, skill, o.runs, o.seed);
    String p(int n) => '${(n / o.runs * 100).toStringAsFixed(1)}%'.padLeft(6);
    print(
      '${skill.name.padRight(4)} ${p(s.cleared)}   ${p(s.royalFailed)}  '
      '${p(s.closed)} ${p(s.evicted)}  ${p(s.broke)}   '
      '${(s.destroys / o.runs).toStringAsFixed(2).padLeft(6)}   '
      '${(s.endGold / o.runs).toStringAsFixed(0).padLeft(6)}',
    );
    print(
      '     왕실 규칙별 성공률: '
      '${RoyalRule.values.map((r) => '${r.label} ${(s.royalRate(r) * 100).toStringAsFixed(1)}%').join(' · ')}',
    );
  }
}

/// 한 실력으로 여러 판을 돌린 결과.
class SimStats {
  int cleared = 0;
  int royalFailed = 0;
  int closed = 0; // 평판 0으로 폐업
  int evicted = 0; // 임대료를 못 냄
  int broke = 0; // 골드가 바닥나 더 영업할 수 없음
  int destroys = 0;
  int endGold = 0;

  /// 왕실 특수 규칙별로 끝까지 해 본 횟수와 납품한 횟수.
  final Map<RoyalRule, int> royalTried = {};
  final Map<RoyalRule, int> royalDelivered = {};

  /// 규칙 [r]이 붙은 왕실 주문을 납품한 비율(0~1). 한 번도 안 나왔으면 0.
  double royalRate(RoyalRule r) =>
      (royalDelivered[r] ?? 0) / max(1, royalTried[r] ?? 0);
}

SimStats simulate(
  EnhanceTable table,
  CharmCatalog catalog,
  RunMode mode,
  Skill skill,
  int runs,
  int seed,
) {
  final stats = SimStats();
  final rng = Random(seed);
  for (var i = 0; i < runs; i++) {
    final end = playRun(table, catalog, mode, skill, rng);
    switch (end) {
      case RunEnd.cleared:
        stats.cleared++;
      case RunEnd.royalFailed:
        stats.royalFailed++;
      case RunEnd.closed:
        stats.closed++;
      case RunEnd.evicted:
        stats.evicted++;
      case RunEnd.broke:
        stats.broke++;
    }
    stats.destroys += _lastDestroys;
    stats.endGold += _lastGold;
    // 왕실 주문까지 간 판이면 어떤 규칙이었고 해냈는지 적는다.
    final royal = lastRun?.session?.royalRecord;
    final rule = royal?.order.royalRule;
    if (royal != null && rule != null) {
      stats.royalTried.update(rule, (n) => n + 1, ifAbsent: () => 1);
      if (royal.outcome == OrderOutcome.delivered) {
        stats.royalDelivered.update(rule, (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }
  return stats;
}

enum RunEnd { cleared, royalFailed, closed, evicted, broke }

int _lastDestroys = 0;
int _lastGold = 0;
RunState? lastRun;

/// --no-shop: 부적을 사지 않는 봇(부적이 클리어율에 주는 몫을 보려고).
bool noShop = false;

/// 실험용: 판을 이 부적 하나를 끼운 채로 시작한다(부적 하나의 값어치를 재려고).
Charm? startCharm;

/// 실험용: 판을 이 제약 하나를 단 채로 시작한다(제약 하나의 무게를 재려고).
Curse? startCurse;

/// 한 판을 끝까지 돌린다. 화면이 하는 순서(영업 화면 → 하루 정산 → 상인 → 상점 →
/// 다음 날)를 그대로 따른다.
RunEnd playRun(
  EnhanceTable table,
  CharmCatalog catalog,
  RunMode mode,
  Skill skill,
  Random rng,
) {
  final run = RunState(mode: mode)..charmCatalog = catalog;
  final session = ForgeSession(
    EnhanceEngine(table, random: rng),
    customers: CustomerGenerator(random: rng),
    charms: CharmLoadout(slots: catalog.slots),
    plan: run.plan,
  );
  run.session = session;
  lastRun = run;
  if (startCharm case final c?) session.addCharm(c);
  if (startCurse case final c?) session.addCurse(c);

  RunEnd finish(RunEnd end) {
    _lastDestroys = session.records
        .where((r) => r.outcome == OrderOutcome.destroyed)
        .length;
    _lastGold = session.gold;
    return end;
  }

  while (true) {
    // ── 아침: 사건 카드와 손님 ──
    run.prepareDay(random: rng);
    if (run.eventNeedsChoice) {
      final e = run.eventToday!;
      for (var k = 0; k < e.options.length; k++) {
        if (run.chooseEvent(k)) break;
      }
    }
    run.dismissEventCard();
    session.startDay(run.day);

    // ── 영업 ──
    while (!session.isDayDone) {
      if (session.offer != null) {
        session.acceptOffer();
        continue;
      }
      if (session.order == null) {
        // 주문이 끝났다: 화면의 [다음 손님] 버튼처럼 다음 손님을 부른다.
        if (session.isBroke) break;
        session.callNextCustomer();
        if (session.offer == null) break; // 손님이 더 오지 않는다
        continue;
      }
      if (session.isAtDecision) {
        session.deliver();
      } else if (session.canHammer) {
        // 화면과 같은 길: 누른 시각으로 판정(부적·제약·왕실 규칙 반영) → 내리치기.
        final at = skill.aim(rng, session.gaugePeriod);
        final t = session.judgeTiming(_whenAt(session, at));
        if (t != null) session.strike(t);
      } else {
        session.giveUp(); // 돈이 모자라 더 두드릴 수 없음
      }
      if (session.isClosed) return finish(RunEnd.closed);
    }
    if (session.isBroke && !session.isDayDone) return finish(RunEnd.broke);

    // ── 하루 정산(임대료) ──
    run.closeDay();
    if (run.isEvicted) return finish(RunEnd.evicted);
    if (run.isLastDay) {
      final outcome = run.finishRun();
      return finish(outcome.success ? RunEnd.cleared : RunEnd.royalFailed);
    }

    // ── 떠돌이 상인 ──
    if (run.merchantHere && session.charms.charms.isNotEmpty) {
      run.empowerAtMerchant(0);
    }

    // ── 상점: 내일 임대료 + 여윳돈을 남기고 비싼 부적부터 ──
    final reserve = (run.rentTomorrow ?? 0) + 40;
    final stock = [...run.shopStock()]
      ..sort((a, b) => b.rarity.price.compareTo(a.rarity.price));
    for (final c in noShop ? const <Charm>[] : stock) {
      if (session.gold - c.rarity.price < reserve) continue;
      run.buyCharm(c);
    }
    run.nextDay();
  }
}

class _Options {
  int runs = 10000;
  int seed = 42;
  RunMode mode = RunMode.normal;
  bool shop = true;
  String table = 'assets/data/enhance_table.json';
}

_Options _parseArgs(List<String> args) {
  final o = _Options();
  for (var i = 0; i < args.length; i++) {
    final value = i + 1 < args.length ? args[i + 1] : null;
    switch (args[i]) {
      case '--runs':
        o.runs = int.parse(value!);
        i++;
      case '--seed':
        o.seed = int.parse(value!);
        i++;
      case '--table':
        o.table = value!;
        i++;
      case '--no-shop':
        o.shop = false;
        noShop = true;
      case '--mode':
        o.mode = RunMode.values.byName(value!);
        i++;
      default:
        stderr.writeln(
          '사용법: dart run tool/run_sim.dart [--runs N] [--seed N] '
          '[--mode normal|hard]',
        );
        exit(64);
    }
  }
  return o;
}
