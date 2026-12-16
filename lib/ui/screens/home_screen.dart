import 'package:material_ui/material_ui.dart';

import '../../nav/routes.dart';
import '../palette.dart';
import 'game_page.dart';

/// 2. 홈 화면. 게임의 모든 메뉴가 모이는 곳이다.
///
/// 어느 화면에서든 '홈' 버튼을 누르면 여기로 돌아온다.
/// 여기서 안드로이드 '뒤로'를 누르거나 '타이틀로'를 누르면 타이틀 화면으로 간다.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 홈에서는 홈 버튼이 필요 없으니 숨긴다.
    return GamePage(
      title: '홈',
      showHome: false,
      children: [
        const Text(
          '오늘은 무엇을 할까요?',
          style: TextStyle(fontSize: 16, color: Palette.textDim),
        ),
        const SizedBox(height: 24),
        MenuButton(
          key: const ValueKey('menu-start'),
          label: '영업 시작',
          primary: true,
          onPressed: () => Navigator.pushNamed(context, Routes.modeSelect),
        ),
        MenuButton(
          label: '명성·치장 상점',
          onPressed: () => Navigator.pushNamed(context, Routes.cosmeticShop),
        ),
        MenuButton(
          label: '도감',
          onPressed: () => Navigator.pushNamed(context, Routes.codex),
        ),
        MenuButton(
          label: '기록',
          onPressed: () => Navigator.pushNamed(context, Routes.records),
        ),
        MenuButton(
          label: '설정',
          onPressed: () => Navigator.pushNamed(context, Routes.settings),
        ),
        MenuButton(
          label: '타이틀로',
          // 타이틀 화면(맨 처음 화면)만 남기고 모두 닫는다.
          onPressed: () =>
              Navigator.popUntil(context, (route) => route.isFirst),
        ),
      ],
    );
  }
}
