import 'package:material_ui/material_ui.dart';

import 'game_page.dart';

/// 10. 설정 화면. 지금은 제목과 '홈' 버튼만 있는 자리 화면이다.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GamePage(
      title: '설정',
      children: [
        ComingSoonBox(note: '소리, 진동, 입력 지연 보정, 자동 망치 켜기는\n여기서 바꾸게 할 거예요'),
      ],
    );
  }
}
