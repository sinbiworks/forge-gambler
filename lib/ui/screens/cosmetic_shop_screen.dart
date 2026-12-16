import 'package:material_ui/material_ui.dart';

import 'game_page.dart';

/// 7. 명성·치장 상점 화면. 지금은 제목과 '홈' 버튼만 있는 자리 화면이다.
class CosmeticShopScreen extends StatelessWidget {
  const CosmeticShopScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GamePage(
      title: '명성·치장 상점',
      children: [ComingSoonBox(note: '명성 상점과 치장(무기 모양, 대장간 꾸미기)은\n16단계에서 채워요')],
    );
  }
}
