import 'package:material_ui/material_ui.dart';

import '../../audio/sound_board.dart';
import '../../save/auto_save.dart';
import '../../settings/app_settings.dart';
import '../palette.dart';
import 'game_page.dart';

/// 10. 설정 화면. 효과음, 배경음악, 진동을 켜고 끈다.
///
/// 값은 [AppSettings]에 있고, 바꾸면 자동 저장(14단계)이 기기에 저장한다.
/// 앱을 다시 켜도 고른 값이 남는다.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return GamePage(
      title: '설정',
      children: [
        // 설정이 바뀌면 이 부분만 다시 그린다.
        ListenableBuilder(
          listenable: settings,
          builder: (context, _) => Column(
            children: [
              _ToggleRow(
                key: const ValueKey('setting-sound'),
                label: '효과음',
                value: settings.soundOn,
                onChanged: (v) {
                  settings.soundOn = v;
                  // 켰을 때 바로 들려줘서 소리가 나는지 알 수 있게 한다.
                  if (v) SoundBoard.instance.play(Sfx.hammer);
                },
              ),
              const SizedBox(height: 12),
              _ToggleRow(
                key: const ValueKey('setting-music'),
                label: '배경음악',
                value: settings.musicOn,
                onChanged: (v) => settings.musicOn = v,
              ),
              const SizedBox(height: 12),
              _ToggleRow(
                key: const ValueKey('setting-vibration'),
                label: '진동',
                value: settings.vibrationOn,
                onChanged: (v) {
                  settings.vibrationOn = v;
                  if (v) Buzz.medium.play();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        // 튜토리얼(23단계)을 다음 새 판에서 다시 보기.
        const _TutorialRow(),
        const SizedBox(height: 20),
        const ComingSoonBox(note: '입력 지연 보정과 자동 망치 켜기도\n여기서 바꾸게 할 거예요'),
      ],
    );
  }
}

/// 이름과 켜짐/꺼짐 스위치가 있는 한 줄. 줄 어디를 눌러도 바뀐다.
class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: Palette.stoneDark, width: 3),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontSize: 18, color: Palette.text),
              ),
            ),
            Text(
              value ? '켜짐' : '꺼짐',
              style: TextStyle(
                fontSize: 14,
                color: value ? Palette.forgeLight : Palette.textDim,
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Palette.forgeLight,
            ),
          ],
        ),
      ),
    );
  }
}

/// "튜토리얼 다시 보기" 한 줄. 누르면 다음 새 판 첫날에 손님들이 다시 가르친다.
/// 이미 켜져 있으면(아직 안 봤으면) "다음 판에서 나와요"라고 보여 준다.
class _TutorialRow extends StatelessWidget {
  const _TutorialRow();

  @override
  Widget build(BuildContext context) {
    final profile = AutoSave.instance.profile;
    return ListenableBuilder(
      listenable: profile,
      builder: (context, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        decoration: BoxDecoration(
          color: Palette.night,
          border: Border.all(color: Palette.stoneDark, width: 3),
        ),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                '튜토리얼',
                style: TextStyle(color: Palette.text, fontSize: 16),
              ),
            ),
            TextButton(
              key: const ValueKey('setting-tutorial'),
              onPressed: profile.tutorialDone ? profile.resetTutorial : null,
              child: Text(
                profile.tutorialDone ? '다시 보기' : '다음 새 판에서 나와요',
                style: TextStyle(
                  color: profile.tutorialDone ? Palette.forge : Palette.textDim,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
