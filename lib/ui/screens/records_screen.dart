import 'package:material_ui/material_ui.dart';

import 'game_page.dart';

/// 9. 기록 화면. 지금은 제목과 '홈' 버튼만 있는 자리 화면이다.
class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const GamePage(
      title: '기록',
      children: [
        ComingSoonBox(note: '최고 단계, 최고 골드, 판 기록은\n자동 저장(14단계) 뒤에 채워요'),
      ],
    );
  }
}
