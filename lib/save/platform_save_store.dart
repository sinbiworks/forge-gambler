// 기기에 맞는 저장소를 고르는 곳(웹 버전 추가).
//
// 같은 코드로 안드로이드 앱과 웹(PC 브라우저)을 모두 만든다. 그런데 저장 방법이 다르다.
// - 안드로이드·PC 앱: 앱 전용 폴더에 파일로 쓴다([FileSaveStore]).
// - 웹 브라우저: 파일 폴더가 없으므로 브라우저 저장 공간(localStorage)에 쓴다.
//
// 아래 '조건부 export'는 빌드할 때 한쪽 파일만 골라 넣는다.
// 웹으로 빌드하면(dart.library.js_interop가 있으면) _web 파일, 아니면 _io 파일이 쓰인다.
// 그래서 웹 빌드에는 파일 관련 코드가, 앱 빌드에는 브라우저 코드가 들어가지 않는다.
export 'platform_save_store_io.dart'
    if (dart.library.js_interop) 'platform_save_store_web.dart';
