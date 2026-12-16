import 'package:material_ui/material_ui.dart';

import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../palette.dart';
import 'game_page.dart';

/// 3. 모드 선택 화면. 한 판을 어떤 규칙으로 할지 고른다.
///
/// 지금은 일반 모드만 열려 있다. 하드 모드는 17단계, 무한 모드는 18단계에서 연다.
class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  /// 아직 열리지 않은 모드. 단계가 끝나면 여기서 빼면 버튼이 눌린다.
  static const Map<RunMode, String> _locked = {
    RunMode.hard: '17단계에서 열려요',
    RunMode.endless: '18단계에서 열려요',
  };

  void _start(BuildContext context, RunMode mode) {
    // 새 판을 만들고 영업 화면을 연다. 모드 선택 화면은 영업 화면으로 바꿔 끼워서,
    // 영업 중에 '뒤로'를 누르면 모드 선택이 아니라 홈 쪽으로 돌아가게 한다.
    Navigator.pushReplacementNamed(
      context,
      Routes.forge,
      arguments: RunState(mode: mode),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '모드 선택',
      children: [
        const Text(
          '어떤 영업을 할까요?',
          style: TextStyle(fontSize: 16, color: Palette.textDim),
        ),
        const SizedBox(height: 24),
        for (final mode in RunMode.values)
          MenuButton(
            label: mode.label,
            subLabel:
                _locked[mode] ??
                (mode.days == null ? '끝없이' : '${mode.days}일 영업'),
            primary: mode == RunMode.normal,
            enabled: !_locked.containsKey(mode),
            onPressed: () => _start(context, mode),
          ),
      ],
    );
  }
}
