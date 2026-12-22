import 'package:material_ui/material_ui.dart';

import '../../logic/forge_session.dart';
import '../../logic/run_state.dart';
import '../../nav/routes.dart';
import '../../save/auto_save.dart';
import '../palette.dart';
import 'game_page.dart';
import 'result_screen.dart';

/// 5. 하루 정산 화면. 영업 화면에서 '마감'을 누르면 온다.
///
/// 오늘 받은 손님을 한 줄씩(납품·파괴·포기·거절과 골드 변화), 망치질 비용,
/// 오늘 손익과 가진 골드를 보여 주고, 다음으로 갈 곳을 고른다.
/// - 마지막 날이 아니면: 부적 상점 또는 바로 다음 날 영업
///   (3일째는 떠돌이 상인도 찾아온다. 상인을 만나지 않고 넘어가면 상인은 떠난다)
/// - 마지막 날이면: 결과 화면(왕실 주문을 납품했으면 성공, 못 했으면 실패)
/// 평판이 줄어든 손님 줄에는 "♥-1"을 붙이고, 아래에 오늘 평판 변화와 남은 하트를 보여 준다.
/// 19단계: 낸 임대료와 내일 임대료를 보여 주고, 임대료를 못 냈으면 결과 보기만 남는다.
class DaySummaryScreen extends StatelessWidget {
  const DaySummaryScreen({super.key, required this.run});

  final RunState run;

  void _nextDay(BuildContext context) {
    run.nextDay();
    AutoSave.instance.save(run); // 다시 켜면 다음 날 영업부터.
    Navigator.pushReplacementNamed(context, Routes.forge, arguments: run);
  }

  @override
  Widget build(BuildContext context) {
    return GamePage(
      title: '${run.dayLabel} 마감',
      onHome: () => confirmLeaveRun(context),
      children: [
        Text(
          '오늘 영업을 마쳤어요',
          style: const TextStyle(fontSize: 16, color: Palette.textDim),
        ),
        const SizedBox(height: 12),
        if (run.session != null)
          _DayRecords(session: run.session!, day: run.day),
        const SizedBox(height: 12),
        Text(
          '가진 골드 ${run.gold}',
          key: const ValueKey('summary-gold'),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Palette.glowGold,
          ),
        ),
        // 내일 밤 임대료 미리 보기(19단계): 상점에서 골드를 얼마나 쓸지 정하라고.
        if (!run.isEvicted && (run.rentTomorrow ?? 0) > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '내일 밤 임대료 ${run.rentTomorrow}골드',
              key: const ValueKey('rent-tomorrow'),
              style: const TextStyle(fontSize: 14, color: Palette.textDim),
            ),
          ),
        // 임대료를 못 냈으면 쫓겨났다는 말과 결과 보기 버튼만 보여 준다.
        if (run.isEvicted) ...[
          const SizedBox(height: 8),
          const Text(
            '임대료를 내지 못해 대장간에서 쫓겨났어요',
            key: ValueKey('evicted'),
            style: TextStyle(fontSize: 15, color: Palette.destroy),
          ),
        ],
        const SizedBox(height: 24),
        if (run.isLastDay || run.isEvicted)
          MenuButton(
            label: '결과 보기',
            primary: true,
            onPressed: () {
              // 왕실 주문 결과로 판의 성공·실패를 정한다(평판도 여기서 한 번 반영).
              // 임대료를 못 냈으면 실패다.
              final outcome = run.finishRun();
              Navigator.pushReplacementNamed(
                context,
                Routes.result,
                arguments: ResultArgs(
                  success: outcome.success,
                  run: run,
                  reason: outcome.reason,
                ),
              );
            },
          )
        else ...[
          // 3일째 마감 뒤에는 떠돌이 상인이 찾아온다(그냥 지나가도 된다).
          if (run.merchantHere) ...[
            const Text(
              '떠돌이 상인이 대장간 앞에 짐을 풀었어요',
              key: ValueKey('merchant-arrived'),
              style: TextStyle(fontSize: 14, color: Palette.glowGold),
            ),
            const SizedBox(height: 8),
            MenuButton(
              label: '떠돌이 상인 만나기',
              primary: true,
              onPressed: () => Navigator.pushReplacementNamed(
                context,
                Routes.merchant,
                arguments: run,
              ),
            ),
          ],
          MenuButton(
            label: '부적 상점',
            onPressed: () => Navigator.pushReplacementNamed(
              context,
              Routes.shop,
              arguments: run,
            ),
          ),
          MenuButton(
            label: '다음 날 영업',
            primary: !run.merchantHere,
            onPressed: () => _nextDay(context),
          ),
          // 끝이 없는 무한 모드는 여기서 그만둘 수 있다.
          if (run.mode.days == null)
            MenuButton(
              label: '영업 그만하기',
              onPressed: () => Navigator.pushReplacementNamed(
                context,
                Routes.result,
                arguments: ResultArgs(
                  success: true,
                  run: run,
                  reason: '${run.day}일 동안 영업했어요',
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// 오늘 손님 기록 표: 손님마다 한 줄, 그 아래 망치질 비용과 오늘 손익.
class _DayRecords extends StatelessWidget {
  const _DayRecords({required this.session, required this.day});

  final ForgeSession session;
  final int day;

  @override
  Widget build(BuildContext context) {
    final records = session.recordsOfDay(day);
    // 보수·위약금 합과 망치질 비용 합을 따로 보여 줘서 "어디서 벌고 어디서 썼는지" 보이게 한다.
    final spent = records.fold<int>(0, (sum, r) => sum + r.hammerCost);
    final net = records.fold<int>(0, (sum, r) => sum + r.net);
    const style = TextStyle(fontSize: 14, color: Palette.text);

    return Container(
      key: const ValueKey('day-records'),
      width: 300,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Palette.night,
        border: Border.all(color: Palette.stoneLight, width: 2),
      ),
      child: Column(
        children: [
          if (records.isEmpty) const Text('오늘은 손님이 없었어요', style: style),
          for (final r in records)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${r.order.kind.label} ${_what(r)}'
                      '${r.reputationChange < 0 ? ' ♥${r.reputationChange}' : ''}',
                      style: style,
                    ),
                  ),
                  Text(
                    _signed(r.goldChange),
                    style: style.copyWith(color: _colorOf(r)),
                  ),
                ],
              ),
            ),
          const Divider(color: Palette.stoneLight),
          _line('망치질 비용', _signed(-spent), Palette.textDim),
          // 비밀 금고: 하루 정산 때 받은 이자(손익에는 넣지 않고 따로 보여 준다).
          if (session.interestOn(day) > 0)
            _line(
              '비밀 금고 이자',
              _signed(session.interestOn(day)),
              Palette.glowGold,
              key: const ValueKey('day-interest'),
            ),
          // 세금 징수관(하드 모드 제약): 하루 정산 때 낸 세금.
          if (session.taxOn(day) > 0)
            _line(
              '세금 징수관',
              _signed(-session.taxOn(day)),
              Palette.destroy,
              key: const ValueKey('day-tax'),
            ),
          // 대장간 임대료(19단계): 낸 날은 낸 골드, 못 낸 날은 "못 냄".
          if (session.rentOn(day) > 0)
            _line(
              '대장간 임대료',
              _signed(-session.rentOn(day)),
              Palette.destroy,
              key: const ValueKey('day-rent'),
            ),
          if (session.rentUnpaidOn(day) case final int unpaid)
            _line(
              '대장간 임대료',
              '$unpaid 못 냄',
              Palette.destroy,
              key: const ValueKey('day-rent-unpaid'),
            ),
          // 평판: 오늘 잃은 하트와 남은 하트.
          _line(
            '평판',
            '${_repChange(records)}  '
                '${'♥' * session.reputation.clamp(0, session.maxReputation)}'
                '${'♡' * (session.maxReputation - session.reputation).clamp(0, session.maxReputation)}',
            Palette.heart,
            key: const ValueKey('day-reputation'),
          ),
          _line(
            '오늘 손익',
            _signed(net),
            net >= 0 ? Palette.success : Palette.destroy,
            key: const ValueKey('day-net'),
          ),
        ],
      ),
    );
  }

  static Widget _line(String label, String value, Color color, {Key? key}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 14, color: Palette.textDim),
            ),
          ),
          Text(
            value,
            key: key,
            style: TextStyle(fontSize: 14, color: color),
          ),
        ],
      ),
    );
  }

  /// 무슨 일이 있었는지 짧게. 예) "+6 납품", "+5에서 파괴", "포기", "거절".
  /// 오늘 평판 변화 합. 줄지 않았으면 "그대로".
  static String _repChange(List<OrderRecord> records) {
    final total = records.fold<int>(0, (sum, r) => sum + r.reputationChange);
    return total == 0 ? '그대로' : '$total';
  }

  static String _what(OrderRecord r) => switch (r.outcome) {
    OrderOutcome.delivered => '+${r.level} 납품',
    OrderOutcome.destroyed =>
      r.goldChange > 0 ? '+${r.level}에서 파괴(보험)' : '+${r.level}에서 파괴',
    OrderOutcome.gaveUp => '포기',
    OrderOutcome.rejected => '거절',
  };

  static Color _colorOf(OrderRecord r) => switch (r.outcome) {
    OrderOutcome.delivered => Palette.success,
    OrderOutcome.destroyed => Palette.destroy,
    OrderOutcome.gaveUp => Palette.down,
    OrderOutcome.rejected => Palette.textDim,
  };

  static String _signed(int v) => v > 0 ? '+$v' : '$v';
}
