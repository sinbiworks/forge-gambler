// 안드로이드 폰에서 실제 광고를 보여 주는 [AdService] (15단계).
//
// google_mobile_ads: 구글이 관리하는 AdMob 공식 Flutter 플러그인.
// 광고는 받아 오는 데 몇 초가 걸리므로, 미리 하나씩 받아 두었다가(preload)
// 버튼을 누르면 바로 보여 주고, 다 보면 다음 광고를 또 받아 둔다.
// 받아 둔 광고가 없으면 그 자리에서 한 번 받아 보고, 그래도 못 받으면 보상 없이 끝난다
// (인터넷이 없을 때 등. 화면은 "광고를 불러오지 못했어요"를 보여 준다).

import 'dart:async';

import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_service.dart';

class AdMobAdService implements AdService {
  RewardedAd? _rewarded;
  InterstitialAd? _interstitial;
  bool _ready = false;

  @override
  bool get showsRealAds => true;

  @override
  Future<void> init() async {
    try {
      await MobileAds.instance.initialize();
      _ready = true;
      unawaited(_loadRewarded());
      unawaited(_loadInterstitial());
    } catch (_) {
      // 광고 준비에 실패해도 게임은 그대로 한다(보상형 버튼만 실패로 끝난다).
      _ready = false;
    }
  }

  /// 보상형 광고 하나를 받아 둔다. 받으면 그 광고를, 못 받으면 null.
  Future<RewardedAd?> _loadRewarded() {
    final done = Completer<RewardedAd?>();
    RewardedAd.load(
      adUnitId: AdIds.rewarded,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewarded = ad;
          done.complete(ad);
        },
        onAdFailedToLoad: (_) => done.complete(null),
      ),
    ).catchError((_) {
      if (!done.isCompleted) done.complete(null);
    });
    return done.future;
  }

  Future<void> _loadInterstitial() async {
    try {
      await InterstitialAd.load(
        adUnitId: AdIds.interstitial,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) => _interstitial = ad,
          onAdFailedToLoad: (_) {},
        ),
      );
    } catch (_) {}
  }

  @override
  Future<bool> showRewarded(AdPlacement placement) async {
    if (!_ready) return false;
    // 받아 둔 광고가 없으면 지금 받아 본다(최대 10초).
    final ad =
        _rewarded ??
        await _loadRewarded().timeout(
          const Duration(seconds: 10),
          onTimeout: () => null,
        );
    if (ad == null) return false;
    _rewarded = null; // 광고 하나는 한 번만 보여 줄 수 있다.

    var earned = false;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
    );
    try {
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
      await closed.future; // 광고 화면이 닫힐 때까지 기다린 뒤 보상을 준다.
    } catch (_) {
      ad.dispose();
    }
    unawaited(_loadRewarded()); // 다음 광고를 미리 받아 둔다.
    return earned;
  }

  @override
  Future<void> showInterstitial() async {
    final ad = _interstitial;
    if (!_ready || ad == null) return;
    _interstitial = null;
    final closed = Completer<void>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        ad.dispose();
        if (!closed.isCompleted) closed.complete();
      },
    );
    try {
      await ad.show();
      await closed.future;
    } catch (_) {
      ad.dispose();
    }
    unawaited(_loadInterstitial());
  }
}
