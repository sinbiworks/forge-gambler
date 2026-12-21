import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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
      // 웹(PC 브라우저)에서는 넓은 창 가운데에 폰 모양 세로 틀을 두고 그 안에 게임을 그린다.
      // 앱(폰)에서는 아무것도 바꾸지 않는다.
      builder: kIsWeb ? (context, child) => WebPhoneFrame(child: child!) : null,
    );
  }
}

/// 웹에서 게임을 폰 화면 비율의 세로 틀 안에 그린다.
///
/// 게임은 세로 폰 화면(한 손 조작)에 맞춰 만들었다. PC 브라우저 창은 가로로 넓어서
/// 그대로 그리면 버튼과 그림이 옆으로 늘어난다. 그래서 창 높이에 맞춘 세로 틀
/// (가로:세로 = 9:19.5, 요즘 폰 비율)을 가운데에 두고 양옆은 어두운 배경으로 채운다.
/// 창이 이미 폰처럼 좁으면(폰 브라우저로 열었을 때) 틀 없이 꽉 채운다.
class WebPhoneFrame extends StatelessWidget {
  const WebPhoneFrame({super.key, required this.child});

  final Widget child;

  /// 폰 화면 비율(가로 ÷ 세로).
  static const double phoneAspect = 9 / 19.5;

  /// 틀의 가장 좁은/넓은 폭. 너무 좁으면 글자가 잘리고, 너무 넓으면 늘어나 보인다.
  static const double minWidth = 360;
  static const double maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.min(
          constraints.maxWidth,
          (constraints.maxHeight * phoneAspect).clamp(minWidth, maxWidth),
        );
        // 창이 틀보다 조금만 넓으면 그냥 꽉 채운다.
        if (constraints.maxWidth - width < 40) return child;
        final media = MediaQuery.of(context);
        return ColoredBox(
          color: Palette.nightDeep,
          child: Center(
            child: SizedBox(
              width: width,
              height: constraints.maxHeight,
              child: ClipRect(
                // 화면 크기를 묻는 위젯들(MediaQuery)이 창 전체가 아니라 틀 크기를 보게 한다.
                child: MediaQuery(
                  data: media.copyWith(
                    size: Size(width, constraints.maxHeight),
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
