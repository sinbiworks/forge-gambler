// 영업 화면 하나의 상태: 골드, 모루 위 무기, 강화 단계, 마지막 결과.
//
// 화면(Flutter)과 떨어진 순수 Dart 코드라서, 버튼을 누르지 않고도
// 테스트에서 "골드가 모자라면 못 두드린다" 같은 규칙을 바로 확인할 수 있다.
// 화면은 이 객체에 "두드려 줘"라고 부탁하고, 바뀐 값을 그려 주기만 한다.
//
// 아직 없는 것(뒤 단계에서 붙인다):
// - 손님과 주문, 납품, 위약금, 평판: 4~5단계
// - 망치 타이밍 보정: 3단계 (지금은 항상 '보통' 판정, 보정 0%p)
// - 일차 진행과 부적: 8~10단계

import 'enhance_engine.dart';
import 'enhance_table.dart';

/// 망치를 두드릴 수 없는 이유. 화면에서 버튼 아래 안내 문구로 쓴다.
enum HammerBlock {
  /// 무기가 파괴되어 모루가 비었다.
  noWeapon('무기가 없어요'),

  /// 이미 가장 높은 단계(+10)다.
  maxLevel('최고 단계예요'),

  /// 시도 비용보다 골드가 적다.
  notEnoughGold('골드가 모자라요');

  const HammerBlock(this.message);

  final String message;
}

/// 영업 화면 한 판의 상태를 들고 있는 객체.
class ForgeSession {
  /// [startGold]: 영업을 시작할 때 가진 골드.
  /// 기획안에는 시작 골드가 정해져 있지 않아서 100으로 정했다(밸런스 단계에서 다시 본다).
  ForgeSession(
    this.engine, {
    this.startGold = defaultStartGold,
    this.weaponName = '철검',
  }) : _gold = startGold;

  /// 시작 골드 기본값.
  static const int defaultStartGold = 100;

  final EnhanceEngine engine;
  final int startGold;

  /// 모루 위 무기 이름. 손님이 생기면(4단계) 손님이 맡긴 무기로 바뀐다.
  final String weaponName;

  int _gold;
  int _level = 0;
  bool _hasWeapon = true;
  int _hammerCount = 0;
  int _bestLevel = 0;
  AttemptResult? _lastResult;

  EnhanceTable get table => engine.table;

  /// 지금 가진 골드.
  int get gold => _gold;

  /// 모루 위 무기의 강화 단계(+0~+10).
  int get level => _level;

  /// 모루 위에 무기가 있는지. 파괴되면 false.
  bool get hasWeapon => _hasWeapon;

  /// 이번 영업에서 두드린 횟수.
  int get hammerCount => _hammerCount;

  /// 이번 영업에서 닿아 본 가장 높은 단계.
  int get bestLevel => _bestLevel;

  /// 바로 전 망치질 결과. 아직 두드리지 않았으면 null.
  AttemptResult? get lastResult => _lastResult;

  /// 열기 게이지: 성공 못 한 시도가 몇 번 이어졌는지(0~3).
  /// 게이지 칸 수보다 크게 쌓여도 화면에는 가득 찬 상태로만 보이도록 자른다.
  int get heat => engine.failStreak.clamp(0, table.heatFailStreak);

  /// 열기 게이지가 가득 차서 다음 시도에 성공 +5%p가 붙는지.
  bool get isHeatFull => engine.isHeatFull;

  /// 다음 한 번의 시도 비용. 최고 단계면 0(두드릴 수 없음).
  int get nextCost => _level < table.maxLevel ? table.stepAt(_level).cost : 0;

  /// 다음 시도에 쓰일 확률(열기 게이지 보너스 포함). 화면의 확률 막대에 쓴다.
  /// 무기가 없거나 최고 단계면 null.
  EnhanceOdds? get nextOdds {
    if (!_hasWeapon || _level >= table.maxLevel) return null;
    return engine.previewOdds(_level);
  }

  /// 지금 두드릴 수 없다면 그 이유, 두드릴 수 있으면 null.
  HammerBlock? get hammerBlock {
    if (!_hasWeapon) return HammerBlock.noWeapon;
    if (_level >= table.maxLevel) return HammerBlock.maxLevel;
    if (_gold < nextCost) return HammerBlock.notEnoughGold;
    return null;
  }

  bool get canHammer => hammerBlock == null;

  /// 망치를 한 번 내리친다.
  ///
  /// 기획안 순서 그대로: 먼저 시도 비용을 내고, 엔진이 결과를 정하면
  /// 단계를 바꾼다. 파괴되면 무기가 사라진다.
  /// 두드릴 수 없는 상태면 아무것도 하지 않고 null을 돌려준다.
  AttemptResult? hammer({int bonus = 0}) {
    if (!canHammer) return null;

    final result = engine.attempt(_level, bonus: bonus);
    _gold -= result.cost;
    _hammerCount++;

    if (result.isDestroyed) {
      _hasWeapon = false;
    } else {
      _level = result.toLevel;
      if (_level > _bestLevel) _bestLevel = _level;
    }

    _lastResult = result;
    return result;
  }

  /// 새 무기(+0)를 모루에 올린다. 파괴됐거나 +10을 찍은 뒤에 쓴다.
  ///
  /// 연습용 영업이라 새 무기는 공짜다. 손님이 생기면(4단계) 손님이 들고 온다.
  /// 열기 게이지는 건드리지 않는다(1단계 규칙: 파괴돼도 게이지는 이어진다).
  void newWeapon() {
    _hasWeapon = true;
    _level = 0;
    _lastResult = null;
  }

  /// 골드가 바닥났을 때 처음부터 다시 시작한다(골드, 무기, 열기 게이지 모두 처음 상태).
  void restart() {
    _gold = startGold;
    _level = 0;
    _hasWeapon = true;
    _hammerCount = 0;
    _bestLevel = 0;
    _lastResult = null;
    engine.resetHeat();
  }
}
