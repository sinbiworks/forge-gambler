// 앱(안드로이드·PC)에서 쓰는 저장소: 앱 전용 폴더의 파일.
// 고르는 규칙은 platform_save_store.dart 참고.

import 'save_store.dart';

/// 이 기기에서 쓸 저장소를 만든다.
SaveStore createPlatformSaveStore() => FileSaveStore();
