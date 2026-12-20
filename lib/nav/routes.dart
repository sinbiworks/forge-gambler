import 'package:material_ui/material_ui.dart';

import '../logic/run_state.dart';
import '../ui/forge_screen.dart';
import '../ui/palette.dart';
import '../ui/screens/codex_screen.dart';
import '../ui/screens/cosmetic_shop_screen.dart';
import '../ui/screens/day_summary_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/merchant_screen.dart';
import '../ui/screens/mode_select_screen.dart';
import '../ui/screens/records_screen.dart';
import '../ui/screens/result_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/shop_screen.dart';
import '../ui/title_screen.dart';

/// 게임의 모든 화면 이름(주소)을 한곳에 모아 둔다.
///
/// 화면을 옮길 때는 `Navigator.pushNamed(context, Routes.home)`처럼 이름으로 부른다.
/// 새 화면을 만들면 여기에 이름 하나와 [onGenerateRoute]에 한 줄만 더하면 된다.
///
/// 게임 동선(화살표는 버튼):
/// ```
/// 타이틀 ─시작─▶ 홈 ─┬─영업─▶ 모드 선택 ─▶ 영업 ⇄ 하루 정산 ─▶ 상점 ─▶ 다음 날 영업
///                   │                              ├─3일째─▶ 떠돌이 상인 ─▶ 상점·다음 날
///                   │                              └─마지막 날─▶ 결과 ─홈으로─▶ 홈
///                   ├─명성·치장 상점, 도감, 기록, 설정 (각 화면의 '홈' 버튼으로 복귀)
///                   └─타이틀
/// ```
class Routes {
  Routes._();

  static const title = '/'; // 1. 타이틀 (앱을 켜면 처음 열리는 화면)
  static const home = '/home'; // 2. 홈 (모든 메뉴가 모이는 곳)
  static const modeSelect = '/mode'; // 3. 모드 선택 (일반·하드·무한)
  static const forge = '/forge'; // 4. 영업 (망치질)
  static const daySummary = '/day-summary'; // 5. 하루 정산
  static const shop = '/shop'; // 6. 부적 상점 (하루가 끝나면)
  static const cosmeticShop = '/cosmetic-shop'; // 7. 명성 상점(영구 강화·해금·치장, 16단계)
  static const codex = '/codex'; // 8. 도감
  static const records = '/records'; // 9. 기록
  static const settings = '/settings'; // 10. 설정
  static const result = '/result'; // 11. 결과 (성공·실패)
  static const merchant = '/merchant'; // 떠돌이 상인 (3일째 마감 뒤, 11단계)

  /// 이름을 받아 실제 화면을 만들어 주는 함수. MaterialApp에 연결해 쓴다.
  ///
  /// 한 판 안의 화면(영업, 하루 정산, 상점)은 [RunState]를,
  /// 결과 화면은 [ResultArgs]를 `arguments`로 받는다.
  static Route<dynamic>? onGenerateRoute(RouteSettings route) {
    final args = route.arguments;
    final Widget page = switch (route.name) {
      title => const TitleScreen(),
      home => const HomeScreen(),
      modeSelect => const ModeSelectScreen(),
      forge => ForgeScreen(run: args is RunState ? args : null),
      daySummary => DaySummaryScreen(run: _runOf(args)),
      shop => ShopScreen(run: _runOf(args)),
      merchant => MerchantScreen(run: _runOf(args)),
      cosmeticShop => const CosmeticShopScreen(),
      codex => const CodexScreen(),
      records => const RecordsScreen(),
      settings => const SettingsScreen(),
      result => ResultScreen(
        args: args is ResultArgs ? args : const ResultArgs.empty(),
      ),
      // 모르는 이름이 오면 홈으로 보낸다(앱이 멈추지 않게).
      _ => const HomeScreen(),
    };
    return MaterialPageRoute<void>(builder: (_) => page, settings: route);
  }

  /// 한 판 화면에 판 정보가 없이 들어오면(잘못된 이동) 새 판으로 대신한다.
  static RunState _runOf(Object? args) => args is RunState ? args : RunState();
}

/// 어느 화면에서든 홈으로 돌아간다.
///
/// 타이틀 화면 하나만 남기고 그 위의 화면을 모두 닫은 뒤 홈을 연다.
/// 그래서 홈에서 안드로이드 '뒤로'를 누르면 타이틀로 간다.
void goHome(BuildContext context) {
  Navigator.of(context)
      .pushNamedAndRemoveUntil(Routes.home, (route) => route.isFirst);
}

/// 판 도중에 홈으로 가려 할 때 한 번 묻는다. "홈으로 가기"를 고르면 홈으로 간다.
/// 판은 자동 저장되어 있어서, 홈의 [이어하기]로 그 자리에서 다시 시작한다(14단계).
Future<void> confirmLeaveRun(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: Palette.night,
      shape: const RoundedRectangleBorder(), // 각진 픽셀 느낌
      title: const Text(
        '홈으로 갈까요?',
        style: TextStyle(color: Palette.text, fontSize: 18),
      ),
      content: const Text(
        '지금 판은 저장돼요.\n홈의 [이어하기]로 다시 이어 할 수 있어요.',
        style: TextStyle(color: Palette.textDim, fontSize: 14, height: 1.5),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('계속하기', style: TextStyle(color: Palette.text)),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('홈으로 가기', style: TextStyle(color: Palette.forge)),
        ),
      ],
    ),
  );
  if (leave == true && context.mounted) goHome(context);
}
