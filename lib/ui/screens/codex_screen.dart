import 'package:material_ui/material_ui.dart';

import 'game_page.dart';

/// 8. 도감 화면. 지금은 제목과 '홈' 버튼만 있는 자리 화면이다.
class CodexScreen extends StatelessWidget {
  const CodexScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GamePage(
      title: '도감',
      children: [ComingSoonBox(note: '만든 무기와 만난 손님 기록은\n21단계에서 채워요')],
    );
  }
}
