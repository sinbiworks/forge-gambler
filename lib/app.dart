import 'package:material_ui/material_ui.dart';

import 'nav/routes.dart';
import 'ui/palette.dart';

/// 게임 이름. 화면 곳곳과 테스트에서 같은 글자를 쓰도록 상수로 둔다.
const String kGameTitle = '대장간 도박사';

/// 앱의 뿌리 위젯. 테마(색, 글꼴)를 정하고 화면 이동 규칙([Routes])을 연결한다.
/// 첫 화면은 타이틀([Routes.title])이다.
class ForgeGamblerApp extends StatelessWidget {
  const ForgeGamblerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: kGameTitle,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        // 글꼴은 따로 넣지 않고 기기 기본 글꼴(안드로이드 한글 글꼴)을 쓴다.
        // 앱에 폰트 파일을 넣으면 라이선스 문서를 함께 실어야 해서(OFL 등),
        // 저작권 걱정 없는 에셋만 쓰는 규칙에 맞게 기본 글꼴로 바꿨다(7단계).
        scaffoldBackgroundColor: Palette.nightDeep,
        colorScheme: const ColorScheme.dark(
          primary: Palette.forge,
          secondary: Palette.forgeLight,
          surface: Palette.night,
        ),
      ),
      // 화면 이름으로 이동할 때 어떤 화면을 만들지는 Routes가 정한다.
      initialRoute: Routes.title,
      onGenerateRoute: Routes.onGenerateRoute,
    );
  }
}
