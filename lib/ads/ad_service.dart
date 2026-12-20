// 광고(15단계: 보상형 광고 연동 준비).
//
// 기획안의 광고 자리:
// - 보상형 · 되돌리기: 파괴 직후 광고를 보면 파괴 전 단계로 돌아간다. 판당 1번. (15단계에서 연결)
// - 보상형 · 명성 2배: 판 결과 화면에서 1번. (명성이 생기는 16단계에서 연결)
// - 보상형 · 무료 새로고침: 상점에서 하루 1번. (새로고침이 생기는 18단계 무한 모드에서 연결)
// - 전면 광고: 판 결과 화면에서 3판마다 1번. 설치 후 24시간 동안과 판 중간에는 띄우지 않는다.
// - 배너 광고: 없음.
//
// 구조: 게임 화면은 [AdService]라는 "광고를 보여 달라"는 약속만 안다.
// - 안드로이드 폰: [AdMobAdService](google_mobile_ads, 구글 공식 AdMob 플러그인)
// - 테스트·웹·PC: [NoAdService] (광고 없이 바로 보상을 준다. 개발 중 흐름 확인용)
// 그래서 광고 회사를 바꾸거나 광고를 빼도 게임 화면 코드는 그대로다.
//
// 지금은 구글이 공개한 "테스트 광고 ID"만 쓴다([AdIds]). 진짜 광고 ID는 출시 직전에
// AdMob 계정을 만든 뒤 [AdIds]만 바꾸면 된다(테스트 ID로는 수익이 나지 않는다).

import 'dart:async';

import 'package:flutter/foundation.dart';

/// 보상형 광고를 보여 주는 자리. 자리마다 광고 단위 ID를 따로 둘 수 있다.
enum AdPlacement {
  /// 파괴 직후 되돌리기(판당 1번).
  revive('파괴 되돌리기'),

  /// 판 결과 화면의 명성 2배(16단계에서 연결).
  doubleFame('명성 2배'),

  /// 상점 무료 새로고침(18단계에서 연결).
  freeRefresh('무료 새로고침');

  const AdPlacement(this.label);

  /// 화면·기록에 쓰는 이름.
  final String label;
}

/// 광고 ID 모음. 지금은 모두 구글이 공개한 안드로이드 **테스트** ID다.
///
/// 출처: Google AdMob 문서 "테스트 광고 사용 설정"(developers.google.com/admob/android/test-ads).
/// 테스트 ID는 누구나 쓸 수 있고, 실제 광고 대신 'Test Ad' 표시가 붙은 광고가 나온다.
/// 출시 전에 바꿀 곳: 이 클래스와 android/app/src/main/AndroidManifest.xml의 APPLICATION_ID.
class AdIds {
  AdIds._();

  /// 앱 ID(테스트). AndroidManifest.xml의 com.google.android.gms.ads.APPLICATION_ID와 같아야 한다.
  static const String app = 'ca-app-pub-3940256099942544~3347511713';

  /// 보상형 광고 단위(테스트).
  static const String rewarded = 'ca-app-pub-3940256099942544/5224354917';

  /// 전면 광고 단위(테스트).
  static const String interstitial = 'ca-app-pub-3940256099942544/1033173712';

  /// 자리별 보상형 광고 단위. 지금은 모두 같은 테스트 ID.
  static String rewardedFor(AdPlacement placement) => rewarded;

  /// 지금 테스트 ID를 쓰고 있는지(설정 화면 등에 표시할 때).
  static bool get isTest => app.startsWith('ca-app-pub-3940256099942544');
}

/// 광고를 보여 주는 약속. 게임 화면은 이것만 부른다.
abstract class AdService {
  /// 앱을 켤 때 한 번 부른다. 광고 SDK 준비와 첫 광고 미리 받기.
  Future<void> init();

  /// 실제 광고 영상이 나오는지(안드로이드 폰). false면 광고 없이 바로 보상을 준다.
  bool get showsRealAds;

  /// 보상형 광고를 보여 준다. 끝까지 봐서 보상을 받으면 true,
  /// 중간에 닫거나 광고를 못 받아 오면 false(이때는 보상이 없다).
  Future<bool> showRewarded(AdPlacement placement);

  /// 전면 광고를 보여 준다. 언제 띄울지는 [InterstitialPolicy]가 정한다.
  /// 광고가 닫힐 때까지 기다린다. 못 보여 주면 그냥 끝난다.
  Future<void> showInterstitial();

  /// 앱 전체가 함께 쓰는 광고 서비스. 기본은 광고 없음. main.dart가 안드로이드에서 바꿔 끼운다.
  static AdService instance = NoAdService();
}

/// 광고 없이 바로 보상을 주는 서비스(테스트, 웹, PC).
///
/// 개발 중에 광고 자리의 흐름(되돌리기 등)을 폰 없이 확인하려고 바로 보상을 준다.
/// [grantRewards]를 false로 두면 "광고를 끝까지 안 본" 경우를 흉내 낸다(테스트).
class NoAdService implements AdService {
  NoAdService({this.grantRewards = true});

  bool grantRewards;

  /// 보여 달라고 한 기록(테스트에서 확인용).
  final List<AdPlacement> rewardedShown = [];
  int interstitialShown = 0;

  @override
  Future<void> init() async {}

  @override
  bool get showsRealAds => false;

  @override
  Future<bool> showRewarded(AdPlacement placement) async {
    rewardedShown.add(placement);
    return grantRewards;
  }

  @override
  Future<void> showInterstitial() async => interstitialShown++;
}

/// 전면 광고를 언제 띄울지 정하는 규칙(광고 SDK와 상관없는 순수한 규칙이라 테스트하기 쉽다).
///
/// 기획안: "판 결과 화면에서 3판마다 1번. 설치 후 24시간 동안과 판 중간에는 띄우지 않는다."
/// - 판 중간에는 부르지 않는다: 결과 화면에서만 [onRunFinished]를 부른다.
/// - 설치 후 24시간: [installedAt]부터 [quietAfterInstall] 동안은 판 수만 세고 띄우지 않는다.
/// - 광고 제거 팩(출시 후 결제 단계)을 사면 [adsRemoved]를 켠다.
class InterstitialPolicy {
  InterstitialPolicy({
    required this.installedAt,
    this.finishedRuns = 0,
    this.adsRemoved = false,
  });

  /// 몇 판마다 한 번 띄우는지.
  static const int everyRuns = 3;

  /// 설치 뒤 광고를 띄우지 않는 시간.
  static const Duration quietAfterInstall = Duration(hours: 24);

  /// 앱을 처음 켠 때(설치 시각 대신 쓴다).
  final DateTime installedAt;

  /// 지금까지 끝낸 판 수(성공·실패 모두).
  int finishedRuns;

  /// 광고 제거 팩을 샀는지.
  bool adsRemoved;

  /// 판이 하나 끝났을 때(결과 화면) 부른다. 이번에 전면 광고를 띄울 차례면 true.
  bool onRunFinished(DateTime now) {
    finishedRuns++;
    if (adsRemoved) return false;
    if (now.difference(installedAt) < quietAfterInstall) return false;
    return finishedRuns % everyRuns == 0;
  }

  Map<String, Object?> toSave() => {
    'installedAt': installedAt.millisecondsSinceEpoch,
    'finishedRuns': finishedRuns,
    'adsRemoved': adsRemoved,
  };

  /// 저장 값에서 되살린다. 값이 없으면(처음 켬) [now]를 설치 시각으로 삼는다.
  factory InterstitialPolicy.fromSave(
    Map<String, Object?>? json,
    DateTime now,
  ) {
    final at = (json?['installedAt'] as num?)?.toInt();
    return InterstitialPolicy(
      installedAt: at == null ? now : DateTime.fromMillisecondsSinceEpoch(at),
      finishedRuns: (json?['finishedRuns'] as num?)?.toInt() ?? 0,
      adsRemoved: json?['adsRemoved'] as bool? ?? false,
    );
  }
}

/// 광고가 실제로 나올 수 있는 기기인지(안드로이드 폰). 테스트·웹·PC에서는 false.
bool get canShowRealAds =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
