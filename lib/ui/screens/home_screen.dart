import 'package:material_ui/material_ui.dart';

import '../../audio/sound_board.dart';
import '../../data/table_loader.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../forge_look.dart';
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
    // 홈에서는 잔잔한 대장간 곡(22단계). 같은 곡이면 이어서 흐른다.
    SoundBoard.instance.music(Bgm.forge);
    // 홈에서는 홈 버튼이 필요 없으니 숨긴다.
    return GamePage(
      title: '홈',
      showHome: false,
      children: [
        // 대장간 간판(치장, 16단계). 명성 상점에서 바꾸면 돌아왔을 때 바뀌어 있다.
        ListenableBuilder(
          listenable: AutoSave.instance.profile,
          builder: (context, _) =>
              SignBanner(look: ForgeLook.of(AutoSave.instance.profile)),
        ),
        const SizedBox(height: 12),
        const Text(
          '오늘은 무엇을 할까요?',
          style: TextStyle(fontSize: 16, color: Palette.textDim),
        ),
        const SizedBox(height: 24),
        // 자동 저장한 판이 있으면 맨 위에 [이어하기]가 생긴다(14단계).
        ValueListenableBuilder<SavedRunInfo?>(
          valueListenable: AutoSave.instance.savedRun,
          builder: (context, saved, _) => saved == null
              ? const SizedBox.shrink()
              : MenuButton(
                  key: const ValueKey('menu-continue'),
                  label: '이어하기',
                  subLabel: '${saved.modeLabel} · ${saved.dayLabel}',
                  primary: true,
                  onPressed: () => continueSavedRun(context),
                ),
        ),
        MenuButton(
          key: const ValueKey('menu-start'),
          label: '영업 시작',
          primary: AutoSave.instance.savedRun.value == null,
          onPressed: () => Navigator.pushNamed(context, Routes.modeSelect),
        ),
        ListenableBuilder(
          listenable: AutoSave.instance.profile,
          builder: (context, _) => MenuButton(
            key: const ValueKey('menu-fame-shop'),
            label: '명성·치장 상점',
            subLabel: '명성 ${AutoSave.instance.profile.fame}',
            onPressed: () => Navigator.pushNamed(context, Routes.cosmeticShop),
          ),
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

/// 저장된 판을 읽어 그 자리로 간다: 하루 정산을 마친 날이면 하루 정산 화면,
/// 아니면 영업 화면(망치질 결과가 반영된 자리). 읽지 못하면 한 줄 알리고 홈에 남는다.
Future<void> continueSavedRun(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final navigator = Navigator.of(context);
  try {
    final table = await loadEnhanceTable();
    final catalog = await loadCharmCatalog();
    final run = await AutoSave.instance.loadRun(table: table, catalog: catalog);
    if (run == null) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('저장된 판을 읽지 못했어요. 새로 시작해 주세요')),
      );
      return;
    }
    final session = run.session!;
    final atSummary = session.day == run.day && session.isDaySettled;
    navigator.pushNamed(
      atSummary ? Routes.daySummary : Routes.forge,
      arguments: run,
    );
  } catch (_) {
    messenger?.showSnackBar(
      const SnackBar(content: Text('저장된 판을 읽지 못했어요. 새로 시작해 주세요')),
    );
  }
}
