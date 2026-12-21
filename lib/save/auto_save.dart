// 자동 저장(14단계): 진행 중인 판과 설정을 기기에 저장하고, 앱을 다시 켜면 이어 한다.
//
// 기획안: "망치질 한 번마다 자동 저장. 앱을 꺼도 그 자리에서 다시 시작한다.
// 결과가 나온 뒤에 저장하므로 앱을 껐다 켜서 파괴를 없던 일로 만들 수 없다."
//
// 흐름:
//   화면에서 무엇이 바뀜(망치질 결과, 주문 받기, 거절, 상점 사기, 다음 날…)
//     → [AutoSave.save] (판을 JSON으로 바꿈, 규칙은 RunSave)
//     → [SaveStore]에 씀 (실제 앱은 파일, 테스트는 메모리)
//   판이 끝나 결과 화면이 열리면 → [AutoSave.clear]
//   홈의 [이어하기] → [AutoSave.loadRun] → 저장된 자리(영업 또는 하루 정산)로 간다.
//
// 쓰기는 한 번에 하나만 한다. 쓰는 동안 또 바뀌면 끝난 뒤 마지막 값 하나만 다시 쓴다
// (망치를 빨리 연타해도 파일 쓰기가 줄줄이 쌓이지 않게).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../ads/ad_service.dart';
import '../logic/charm.dart';
import '../logic/enhance_table.dart';
import '../logic/run_state.dart';
import '../meta/profile.dart';
import '../settings/app_settings.dart';
import 'platform_save_store.dart';
import 'save_store.dart';

/// 홈 화면 [이어하기] 버튼에 보여 줄 저장된 판 요약.
class SavedRunInfo {
  const SavedRunInfo({required this.modeLabel, required this.dayLabel});

  /// 예) '일반 모드'
  final String modeLabel;

  /// 예) '3/5일'
  final String dayLabel;

  @override
  bool operator ==(Object other) =>
      other is SavedRunInfo &&
      other.modeLabel == modeLabel &&
      other.dayLabel == dayLabel;

  @override
  int get hashCode => Object.hash(modeLabel, dayLabel);
}

class AutoSave {
  AutoSave._(this._store);

  /// 앱 전체가 함께 쓰는 자동 저장 하나. 테스트 안에서는 메모리 저장소를 쓴다.
  /// 앱은 파일, 웹(PC 브라우저)은 브라우저 저장 공간에 쓴다(platform_save_store.dart).
  static final AutoSave instance = AutoSave._(
    _inTest ? MemorySaveStore() : createPlatformSaveStore(),
  );

  /// flutter test 안에서 돌고 있는지(테스트 기계에는 앱 저장 폴더가 없다).
  static bool get _inTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  /// 저장 파일 이름.
  static const String runKey = 'run_save';
  static const String settingsKey = 'settings';
  static const String adsKey = 'ads';
  static const String profileKey = 'profile';

  /// 판을 넘어 남는 기록(16단계): 명성, 영구 강화, 해금, 치장. 바뀔 때마다 저장한다.
  final Profile profile = Profile();

  /// 전면 광고 규칙(15단계): 설치 시각과 끝낸 판 수. 앱을 켤 때 읽고, 판이 끝날 때마다 쓴다.
  InterstitialPolicy adPolicy = InterstitialPolicy(installedAt: DateTime.now());

  SaveStore _store;

  /// 저장된 판이 있으면 그 요약, 없으면 null. 홈 화면이 듣고 있다가 버튼을 보이거나 숨긴다.
  final ValueNotifier<SavedRunInfo?> savedRun = ValueNotifier(null);

  Future<void> _writing = Future.value();
  String? _pending; // 쓰는 중에 들어온 마지막 판(JSON 글자)
  bool _busy = false;
  int _cleared = 0; // clear를 부른 횟수(지운 뒤 늦게 도착한 요약을 무시하려고)

  /// 앱을 켤 때 한 번 부른다. 설정을 읽어 오고, 저장된 판이 있는지 확인한다.
  /// 읽다가 실패해도(파일이 깨짐 등) 게임은 처음 상태로 그냥 시작한다.
  Future<void> init() async {
    try {
      final settings = await _store.read(settingsKey);
      if (settings != null) {
        AppSettings.instance.loadSave(
          (jsonDecode(settings) as Map).cast<String, Object?>(),
        );
      }
    } catch (_) {}
    try {
      final run = await _store.read(runKey);
      savedRun.value = run == null ? null : _infoOf(run);
    } catch (_) {
      savedRun.value = null;
    }
    try {
      final ads = await _store.read(adsKey);
      adPolicy = InterstitialPolicy.fromSave(
        ads == null ? null : (jsonDecode(ads) as Map).cast<String, Object?>(),
        DateTime.now(),
      );
      // 처음 켠 때(설치 시각 대신)를 남겨 둔다.
      if (ads == null) {
        await _store.write(adsKey, jsonEncode(adPolicy.toSave()));
      }
    } catch (_) {}
    profile.removeListener(_saveProfile);
    try {
      final saved = await _store.read(profileKey);
      if (saved != null) {
        final json = (jsonDecode(saved) as Map).cast<String, Object?>();
        if (json['version'] == Profile.version) profile.loadSave(json);
      }
    } catch (_) {}
    profile.addListener(_saveProfile);
    // 설정을 바꿀 때마다 저장한다.
    AppSettings.instance.removeListener(_saveSettings);
    AppSettings.instance.addListener(_saveSettings);
  }

  void _saveProfile() {
    unawaited(
      _store.write(profileKey, jsonEncode(profile.toSave())).catchError((_) {}),
    );
  }

  void _saveSettings() {
    unawaited(
      _store
          .write(settingsKey, jsonEncode(AppSettings.instance.toSave()))
          .catchError((_) {}),
    );
  }

  /// [run]을 저장한다. 영업을 한 번도 열지 않은 판은 저장할 것이 없다.
  /// 화면은 기다리지 않아도 된다(뒤에서 쓴다). 다 쓸 때까지 기다리려면 [flush].
  void save(RunState run) {
    final json = RunSave.encode(run);
    if (json == null) return;
    final text = jsonEncode(json);
    _setInfo(SavedRunInfo(modeLabel: run.mode.label, dayLabel: run.dayLabel));
    _pending = text;
    if (!_busy) _writing = _drain();
  }

  Future<void> _drain() async {
    _busy = true;
    try {
      while (_pending != null) {
        final text = _pending!;
        _pending = null;
        try {
          await _store.write(runKey, text);
        } catch (_) {
          // 저장 실패(저장 공간 부족 등)는 게임을 멈추지 않는다. 다음 저장 때 다시 쓴다.
        }
      }
    } finally {
      _busy = false;
    }
  }

  /// 홈 화면 요약을 바꾼다. 화면을 그리는 도중(initState 등)에 불려도 괜찮게,
  /// 지금 그리기가 끝난 다음 차례에 바꾼다. 같은 요약이면 알리지 않는다.
  void _setInfo(SavedRunInfo info) {
    if (savedRun.value == info) return;
    final gen = _cleared;
    scheduleMicrotask(() {
      // 그 사이 판이 끝나 지워졌으면(clear) 되살리지 않는다.
      if (gen == _cleared) savedRun.value = info;
    });
  }

  /// 판이 하나 끝났다고 센다(결과 화면). 이번에 전면 광고를 띄울 차례면 true.
  bool countFinishedRun([DateTime? now]) {
    final show = adPolicy.onRunFinished(now ?? DateTime.now());
    unawaited(
      _store.write(adsKey, jsonEncode(adPolicy.toSave())).catchError((_) {}),
    );
    return show;
  }

  /// 지금까지 부탁한 저장을 다 쓸 때까지 기다린다.
  Future<void> flush() => _writing;

  /// 저장된 판을 지운다(판이 끝났을 때).
  Future<void> clear() async {
    _pending = null;
    _cleared++;
    scheduleMicrotask(() => savedRun.value = null);
    await _writing;
    try {
      await _store.delete(runKey);
    } catch (_) {}
  }

  /// 저장된 판을 되살린다. 없거나 깨졌으면 null(깨진 파일은 지운다).
  Future<RunState?> loadRun({
    required EnhanceTable table,
    required CharmCatalog catalog,
  }) async {
    await _writing;
    String? text;
    try {
      text = await _store.read(runKey);
    } catch (_) {
      text = null;
    }
    if (text == null) {
      savedRun.value = null;
      return null;
    }
    RunState? run;
    try {
      run = RunSave.decode(
        (jsonDecode(text) as Map).cast<String, Object?>(),
        table: table,
        catalog: catalog,
      );
    } catch (_) {
      run = null;
    }
    if (run == null) await clear();
    return run;
  }

  SavedRunInfo? _infoOf(String text) {
    final json = (jsonDecode(text) as Map).cast<String, Object?>();
    if (json['version'] != RunSave.version) return null;
    final mode = RunMode.values.byName(json['mode'] as String);
    final day = (json['day'] as num).toInt();
    return SavedRunInfo(
      modeLabel: mode.label,
      dayLabel: mode.days == null ? '$day일째' : '$day/${mode.days}일',
    );
  }

  /// 테스트에서 저장소를 바꾸거나(파일 저장소 시험) 처음 상태로 되돌릴 때 쓴다.
  @visibleForTesting
  Future<void> resetForTest([SaveStore? store]) async {
    // 앞 테스트의 쓰기는 기다리지 않는다(그 테스트의 가짜 시계에 묶여 끝나지 않을 수 있다).
    _writing = Future.value();
    _busy = false;
    _cleared++;
    _pending = null;
    _store = store ?? MemorySaveStore();
    savedRun.value = null;
    adPolicy = InterstitialPolicy(installedAt: DateTime.now());
    profile.removeListener(_saveProfile);
    profile.reset();
    profile.addListener(_saveProfile);
  }
}
