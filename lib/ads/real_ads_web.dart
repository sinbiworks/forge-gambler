// 웹 빌드에서 쓰는 광고 고르기: 광고 없음. 규칙은 real_ads.dart 참고.

import 'ad_service.dart';

/// 웹에는 광고가 없다. null이면 기본 [NoAdService]가 그대로 쓰인다.
AdService? createRealAdService() => null;
