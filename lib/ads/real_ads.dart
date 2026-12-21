// 진짜 광고 서비스를 고르는 곳(웹 버전 추가).
//
// 광고 플러그인(google_mobile_ads)은 안드로이드·iOS 전용이라 웹에서는 쓸 수 없다.
// 조건부 export로 웹 빌드에는 광고 플러그인 코드가 아예 들어가지 않게 한다.
// - 앱 빌드: real_ads_io.dart (안드로이드 폰이면 AdMob 광고)
// - 웹 빌드: real_ads_web.dart (광고 없음. 보상형 버튼은 광고 없이 바로 보상)
export 'real_ads_io.dart' if (dart.library.js_interop) 'real_ads_web.dart';
