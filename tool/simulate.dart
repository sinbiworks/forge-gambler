// 밸런스 시뮬레이터: 화면 없이 강화를 수천 번 돌려 평균 결과를 보여 준다.
//
// 실행 위치: 레포 맨 위 폴더(pubspec.yaml이 있는 곳)
//   dart run tool/simulate.dart                 # 기본: 1만 번, 시드 42
//   dart run tool/simulate.dart --runs 50000    # 더 많이 돌리기
//   dart run tool/simulate.dart --seed 7        # 다른 운으로 돌리기
//   dart run tool/simulate.dart --bonus 4       # 매 시도 타이밍 보정 +4%p로 가정
//   dart run tool/simulate.dart --table 경로.json  # 다른 확률표로 비교
//
// 확률표 JSON(assets/data/enhance_table.json)만 고치고 다시 돌리면
// 밸런스가 어떻게 바뀌는지 숫자로 바로 비교할 수 있다.

// 명령줄 도구라서 결과를 print로 화면에 찍는다.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:forge_gambler/logic/customer.dart' show RoyalRule;
import 'package:forge_gambler/logic/enhance_engine.dart';
import 'package:forge_gambler/logic/enhance_table.dart';
import 'package:forge_gambler/logic/run_plan.dart';

void main(List<String> args) {
  final options = _parseArgs(args);
  final table = EnhanceTable.fromJson(
    jsonDecode(File(options.tablePath).readAsStringSync())
        as Map<String, dynamic>,
  );

  print('대장간 도박사 밸런스 시뮬레이터');
  print(
    '확률표: ${options.tablePath} · 반복 ${options.runs}번 · 시드 ${options.seed}'
    ' · 타이밍 보정 ${_signed(options.bonus)}%p',
  );
  print('');

  _printTargetTable(table, options);
  _printTimingTable(table, options);
  _printRunModel(table, options);
}

// ---------------------------------------------------------------------------
// 1. 목표 단계별: +0에서 시작해 목표까지 두드리면 어떻게 되나
// ---------------------------------------------------------------------------

void _printTargetTable(EnhanceTable table, _Options options) {
  print('[1] +0에서 목표 단계까지 두드릴 때 (목표에 닿거나 파괴되면 멈춤)');
  print('목표   도달률   파괴율   평균 망치질   평균 골드   열기 보너스 비율');
  for (var target = 1; target <= table.maxLevel; target++) {
    final engine = EnhanceEngine(table, seed: options.seed + target);
    final stats = _OrderStats();
    for (var i = 0; i < options.runs; i++) {
      engine.resetHeat();
      stats.add(
        _forge(engine, startLevel: 0, target: target, bonus: options.bonus),
      );
    }
    print(
      '+${target.toString().padRight(4)} '
      '${_pct(stats.reachRate).padLeft(6)}   '
      '${_pct(stats.destroyRate).padLeft(6)}   '
      '${stats.avgAttempts.toStringAsFixed(1).padLeft(9)}   '
      '${stats.avgGold.toStringAsFixed(1).padLeft(9)}   '
      '${_pct(stats.heatShare).padLeft(8)}',
    );
  }
  print('');
}

// ---------------------------------------------------------------------------
// 2. 망치 타이밍 실력에 따라 도달률이 얼마나 달라지나
// ---------------------------------------------------------------------------

void _printTimingTable(EnhanceTable table, _Options options) {
  // 0: 보통 판정만, +4: 좋음 위주, +8: 퍼펙트, +12: 퍼펙트 연속 최대
  const bonuses = [-3, 0, 4, 8, 12];
  const targets = [5, 6, 7, 8, 9, 10];
  print('[2] 타이밍 보정별 도달률 (+0에서 시작, 매 시도 같은 보정이라고 가정)');
  print('목표  ${bonuses.map((b) => '${_signed(b)}%p'.padLeft(7)).join(' ')}');
  for (final target in targets) {
    final cells = <String>[];
    for (final bonus in bonuses) {
      final engine = EnhanceEngine(table, seed: options.seed * 31 + target);
      final stats = _OrderStats();
      for (var i = 0; i < options.runs; i++) {
        engine.resetHeat();
        stats.add(_forge(engine, startLevel: 0, target: target, bonus: bonus));
      }
      cells.add(_pct(stats.reachRate).padLeft(7));
    }
    print('+${target.toString().padRight(4)}${cells.join(' ')}');
  }
  print('');
}

// ---------------------------------------------------------------------------
// 3. 임시 판 모델: 5일 영업 한 판을 아주 단순하게 흉내 낸다
// ---------------------------------------------------------------------------
//
// 손님, 납품, 상점은 4~5단계 이후에 제대로 만든다. 여기서는 확률표가
// 한 판 단위로 어떤 느낌인지 미리 보려고 기획안 표의 숫자만 빌려 왔다.
// 가정:
// - 1~2일차 손님 3명: 동네 주민(+3~+4)과 모험가(+5~+6) 반반
// - 3~4일차 손님 3명: 주민, 모험가, 기사(+7) 각 1/3
// - 5일차: 3~4일차 손님 2명 뒤 왕실 주문(+8). 특수 규칙 4가지 중 하나가 무작위로 붙는다(12단계):
//   하락 대신 파괴는 게임처럼 +7부터 확률을 바꾸고, 판정 창 절반은 타이밍 보정 -9%p
//   (폭 -4%p에 빗나감 감점까지), 퍼펙트가 아니면 -10%p는 보정이 +8 미만이면 -10%p로 어림한다.
//   비용 3배는 골드만 바뀐다. 이 모델은 골드 부족을 보지 않아 비용 규칙이 실제보다 쉽게 나온다.
//   규칙별 실제 성공률은 tool/run_sim.dart로 본다.
// - 무기는 +0~+2로 맡겨진다. 목표에 닿으면 바로 납품(팁 노리지 않음)
// - 거절, 포기, 부적, 골드 부족은 없음. 평판 하트 3개에서 파괴마다 -1
// - 왕실 주문 성공이면 판 클리어, 실패하면 판 종료
// - 19단계: 골드 100으로 시작해 하루 끝마다 임대료(run_plan.dart의 30·50·80·120·170)를 낸다.
//   못 내면 쫓겨나 판 실패

class _Customer {
  const _Customer(
    this.name,
    this.minTarget,
    this.maxTarget,
    this.reward,
    this.penalty,
  );
  final String name;
  final int minTarget;
  final int maxTarget;
  final int reward;
  final int penalty;
}

const _villager = _Customer('동네 주민', 3, 4, 30, 10);
const _adventurer = _Customer('모험가', 5, 6, 80, 40);
const _knight = _Customer('기사', 7, 7, 160, 100);
const _royal = _Customer('왕실 주문', 8, 8, 400, 200);

void _printRunModel(EnhanceTable table, _Options options) {
  final rng = Random(options.seed);
  final engine = EnhanceEngine(table, random: rng);

  var cleared = 0;
  var bankrupt = 0; // 평판 0으로 폐업
  var royalFailed = 0;
  var evicted = 0; // 임대료를 못 내 쫓겨남(19단계)
  var totalGold = 0;
  // 명성(16단계 FameRules와 같은 셈): 번 골드 10% + 최고 납품 ×3 + 남은 하트 ×5.
  var fameCleared = 0, fameClosed = 0, fameOther = 0;
  var nOther = 0;
  var totalAttempts = 0;
  var totalDestroys = 0;
  final dayReached = List<int>.filled(6, 0);
  // 규칙별 [성공, 실패] 횟수.
  final royalByRule = List.generate(4, (_) => [0, 0]);

  for (var run = 0; run < options.runs; run++) {
    engine.resetHeat();
    var reputation = 3;
    var gold = 0; // 번 골드(순이익). 가진 골드는 시작 골드 100 + gold.
    const startGold = 100;
    var attempts = 0;
    var closed = false;
    var best = 0; // 가장 높게 납품한 단계
    var clearedThis = false;
    var evictedThis = false;

    for (var day = 1; day <= 5 && !closed; day++) {
      dayReached[day]++;
      final customers = <_Customer>[];
      if (day <= 2) {
        for (var i = 0; i < 3; i++) {
          customers.add(rng.nextBool() ? _villager : _adventurer);
        }
      } else {
        const pool = [_villager, _adventurer, _knight];
        final count = day == 5 ? 2 : 3;
        for (var i = 0; i < count; i++) {
          customers.add(pool[rng.nextInt(pool.length)]);
        }
        if (day == 5) customers.add(_royal);
      }

      for (final customer in customers) {
        final target =
            customer.minTarget +
            rng.nextInt(customer.maxTarget - customer.minTarget + 1);
        final isRoyalCustomer = identical(customer, _royal);
        // 왕실 특수 규칙(0: 하락 대신 파괴, 1: 판정 창 절반, 2: 비용 3배, 3: 퍼펙트만).
        final rule = isRoyalCustomer ? rng.nextInt(4) : -1;
        var bonus = options.bonus;
        if (rule == 1) bonus -= 9;
        if (rule == 3 && options.bonus < 8) bonus -= 10;
        final result = _forge(
          engine,
          startLevel: rng.nextInt(3),
          target: target,
          bonus: bonus,
          downToDestroy: rule == 0,
        );
        gold -= rule == 2 ? result.gold * RoyalRule.costFactor : result.gold;
        if (isRoyalCustomer) royalByRule[rule][result.reached ? 0 : 1]++;
        attempts += result.attempts;

        final isRoyal = identical(customer, _royal);
        if (result.reached) {
          gold += customer.reward;
          best = max(best, target);
          if (isRoyal) {
            cleared++;
            clearedThis = true;
            reputation = min(3, reputation + 1);
          }
        } else {
          totalDestroys++;
          gold -= customer.penalty;
          reputation--;
          if (isRoyal) {
            royalFailed++;
          } else if (reputation <= 0) {
            bankrupt++;
            closed = true;
            break;
          }
        }
      }
      // 하루 정산: 임대료를 낸다. 모자라면 쫓겨나 판이 실패로 끝난다(19단계).
      if (!closed) {
        final rent = RunPlan.standard.dayPlan(day).rent;
        if (startGold + gold < rent) {
          evicted++;
          evictedThis = true;
          closed = true;
          if (clearedThis) {
            cleared--; // 왕실 주문을 넘겼어도 임대료를 못 내면 실패
            clearedThis = false;
          }
        } else {
          gold -= rent;
        }
      }
    }

    totalGold += gold;
    totalAttempts += attempts;
    final fame =
        (max(0, gold) * 0.1).floor() +
        best * 3 +
        max(0, reputation) * 5; // FameRules.clearBonus는 0
    if (clearedThis) {
      fameCleared += fame;
    } else if (closed && !evictedThis) {
      fameClosed += fame;
    } else {
      fameOther += fame;
      nOther++;
    }
  }

  final n = options.runs;
  print('[3] 판 모델 (5일 영업, 손님 15명, 바로 납품, 부적 없음, 왕실 특수 규칙 있음)');
  print('판 클리어율      ${_pct(cleared / n)}   (기획 목표: 첫 클리어 20~30%)');
  print('왕실 주문 실패   ${_pct(royalFailed / n)}');
  const ruleNames = ['하락 대신 파괴', '판정 창 절반', '시도 비용 3배', '퍼펙트만'];
  for (var r = 0; r < 4; r++) {
    final tried = royalByRule[r][0] + royalByRule[r][1];
    if (tried == 0) continue;
    print(
      '  왕실 규칙 ${ruleNames[r].padRight(8)} 성공률 '
      '${_pct(royalByRule[r][0] / tried)} ($tried번)',
    );
  }
  print('중간 폐업        ${_pct(bankrupt / n)}');
  print('임대료로 쫓겨남  ${_pct(evicted / n)}   (19단계 매일 임대료)');
  String avg(int sum, int count) =>
      count == 0 ? '-' : (sum / count).toStringAsFixed(0);
  print(
    '판당 명성         클리어 ${avg(fameCleared, cleared)} · '
    '중간 폐업 ${avg(fameClosed, bankrupt)} · 왕실 실패 ${avg(fameOther, nOther)}'
    '   (기획 기준: 클리어 60~120, 폐업 15~40)',
  );
  print('5일차까지 간 판  ${_pct(dayReached[5] / n)}');
  print('판당 평균 파괴   ${(totalDestroys / n).toStringAsFixed(2)}번');
  print('판당 평균 망치질 ${(totalAttempts / n).toStringAsFixed(1)}번');
  print(
    '판당 평균 순이익 ${(totalGold / n).toStringAsFixed(0)}골드 '
    '(보수 - 위약금 - 시도 비용)',
  );
}

// ---------------------------------------------------------------------------
// 공통: 한 주문을 목표까지 두드리기
// ---------------------------------------------------------------------------

class _ForgeResult {
  const _ForgeResult(this.reached, this.attempts, this.gold, this.heatAttempts);
  final bool reached;
  final int attempts;
  final int gold;
  final int heatAttempts;
}

/// [startLevel]부터 [target]에 닿거나 파괴될 때까지 두드린다.
_ForgeResult _forge(
  EnhanceEngine engine, {
  required int startLevel,
  required int target,
  required int bonus,
  bool downToDestroy = false,
}) {
  var level = startLevel;
  var attempts = 0;
  var gold = 0;
  var heatAttempts = 0;
  while (level < target) {
    final r = engine.attempt(
      level,
      bonus: bonus,
      // 왕실 "하락 대신 파괴": +7부터 하락 확률을 통째로 파괴로 옮긴다(게임과 같은 계산).
      adjust: downToDestroy && level >= RoyalRule.destroyFromLevel
          ? (o) => EnhanceOdds(
              success: o.success,
              keep: o.keep,
              down: 0,
              destroy: o.destroy + o.down,
            )
          : null,
    );
    attempts++;
    gold += r.cost;
    if (r.heatBonusUsed) heatAttempts++;
    if (r.isDestroyed) return _ForgeResult(false, attempts, gold, heatAttempts);
    level = r.toLevel;
  }
  return _ForgeResult(true, attempts, gold, heatAttempts);
}

class _OrderStats {
  int count = 0;
  int reached = 0;
  int attempts = 0;
  int gold = 0;
  int heatAttempts = 0;

  void add(_ForgeResult r) {
    count++;
    if (r.reached) reached++;
    attempts += r.attempts;
    gold += r.gold;
    heatAttempts += r.heatAttempts;
  }

  double get reachRate => reached / count;
  double get destroyRate => 1 - reachRate;
  double get avgAttempts => attempts / count;
  double get avgGold => gold / count;
  double get heatShare => attempts == 0 ? 0 : heatAttempts / attempts;
}

// ---------------------------------------------------------------------------
// 명령줄 옵션
// ---------------------------------------------------------------------------

class _Options {
  int runs = 10000;
  int seed = 42;
  int bonus = 0;
  String tablePath = 'assets/data/enhance_table.json';
}

_Options _parseArgs(List<String> args) {
  final o = _Options();
  for (var i = 0; i < args.length; i++) {
    final key = args[i];
    final value = i + 1 < args.length ? args[i + 1] : null;
    switch (key) {
      case '--runs':
        o.runs = int.parse(value!);
        i++;
      case '--seed':
        o.seed = int.parse(value!);
        i++;
      case '--bonus':
        o.bonus = int.parse(value!);
        i++;
      case '--table':
        o.tablePath = value!;
        i++;
      case '-h' || '--help':
        print(
          '사용법: dart run tool/simulate.dart '
          '[--runs 10000] [--seed 42] [--bonus 0] [--table 경로.json]',
        );
        exit(0);
      default:
        stderr.writeln('모르는 옵션: $key (--help로 사용법 보기)');
        exit(64);
    }
  }
  if (o.runs <= 0) {
    stderr.writeln('--runs는 1 이상이어야 해요.');
    exit(64);
  }
  return o;
}

String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';
String _signed(int v) => v > 0 ? '+$v' : '$v';
