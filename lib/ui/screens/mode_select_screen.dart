import 'package:material_ui/material_ui.dart';

import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../palette.dart';
import 'game_page.dart';

/// 3. 모드 선택 화면. 한 판을 어떤 규칙으로 할지 고른다.
///
/// 세 모드가 모두 열려 있다: 일반, 하드(17단계: 부적을 살 때마다 제약),
/// 무한(18단계: 끝없이, 날마다 난이도가 오르고 상점이 무작위 진열).
class ModeSelectScreen extends StatelessWidget {
  const ModeSelectScreen({super.key});

  /// 아직 열리지 않은 모드. 단계가 끝나면 여기서 빼면 버튼이 눌린다.
  /// 지금은 비어 있다(17·18단계에서 모두 열었다).
  static const Map<RunMode, String> _locked = {};

  Future<void> _start(BuildContext context, RunMode mode) async {
    // 이어 할 판이 있으면 새 판을 시작하기 전에 한 번 묻는다(새 판이 저장을 덮어쓴다).
    final saved = AutoSave.instance.savedRun.value;
    if (saved != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: Palette.night,
          shape: const RoundedRectangleBorder(),
          title: const Text(
            '새 판을 시작할까요?',
            style: TextStyle(color: Palette.text, fontSize: 18),
          ),
          content: Text(
            '저장된 판(${saved.modeLabel} · ${saved.dayLabel})은 사라져요.',
            style: const TextStyle(color: Palette.textDim, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('그만두기', style: TextStyle(color: Palette.text)),
            ),
            TextButton(
              key: const ValueKey('new-run-confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(
                '새로 시작',
                style: TextStyle(color: Palette.forge),
              ),
            ),
          ],
        ),
      );
      if (ok != true || !context.mounted) return;
      await AutoSave.instance.clear();
      if (!context.mounted) return;
    }
    // 새 판을 만들고 영업 화면을 연다. 모드 선택 화면은 영업 화면으로 바꿔 끼워서,
    // 영업 중에 '뒤로'를 누르면 모드 선택이 아니라 홈 쪽으로 돌아가게 한다.
    Navigator.pushReplacementNamed(
      context,
      Routes.forge,
      arguments: RunState(mode: mode),
    );
  }

  /// 버튼 아래 작은 설명 한 줄.
  static String _subLabel(RunMode mode) => switch (mode) {
    RunMode.normal => '${mode.days}일 영업',
    RunMode.hard => '${mode.days}일 영업 · 부적마다 대가가 붙어요',
    RunMode.endless => '끝없이 · 날마다 손님이 까다로워져요',
  };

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
            subLabel: _locked[mode] ?? _subLabel(mode),
            primary: mode == RunMode.normal,
            enabled: !_locked.containsKey(mode),
            onPressed: () => _start(context, mode),
          ),
      ],
    );
  }
}
