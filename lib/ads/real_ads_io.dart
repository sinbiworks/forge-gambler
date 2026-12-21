// 앱 빌드에서 쓰는 광고 고르기. 규칙은 real_ads.dart 참고.

import 'ad_service.dart';
import 'admob_ad_service.dart';

/// 진짜 광고를 보여 줄 서비스. 안드로이드 폰이 아니면 null(광고 없이 바로 보상).
AdService? createRealAdService() => canShowRealAds ? AdMobAdService() : null;
