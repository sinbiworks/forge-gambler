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
        // 앱 전체 글꼴을 한글 픽셀 폰트(갈무리)로 맞춘다.
        // pubspec.yaml의 fonts 항목에 등록한 이름과 같아야 한다.
        fontFamily: 'Galmuri11',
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
