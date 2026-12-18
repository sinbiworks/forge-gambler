# 대장간 도박사

손님이 주문한 강화 단계까지 무기를 두드려 맞추는 대장간 운영 도박 게임입니다.
Flutter와 Flame(2D 게임 엔진)으로 만들고, 안드로이드 세로 화면을 기준으로 합니다.

지금은 **타이틀 화면**, **강화 확률 엔진**, **영업 화면**, **망치질 타이밍 미니게임**, **화면 11개를 잇는 동선**, **손님 3종과 주문**, **납품 결정과 5일 한 판 흐름**, **무기 5종**, **효과음**, **릴리스 빌드 준비**, **부적 카드 15장**까지 만들어져 있습니다. 개발 순서는 [로드맵](docs/ROADMAP.md)에 있습니다.

![타이틀 화면](docs/title_screen.png)

- 밤하늘과 타오르는 용광로 배경 (Flame, 그림 파일 없이 코드로 그린 픽셀아트)
- 게임 이름과 한 줄 소개, `시작하기` 버튼 (Flutter 위젯)
- `시작하기` → 홈. 홈에서 영업 시작(모드 선택 → 영업), 명성·치장 상점, 도감, 기록, 설정, 타이틀로 갈 수 있고, 어느 화면에서든 `홈` 버튼으로 돌아옵니다
- 영업 화면에 손님(동네 주민, 모험가, 기사)이 와서 목표 단계를 주문합니다. 받으면 망치로 강화하고, 목표에 닿으면 [납품] 또는 팁을 노리는 [한 번 더]를 고릅니다. 파괴되면 위약금, [포기]하면 위약금 절반. 하루 손님 3명을 받으면 마감합니다(골드, 확률 막대, 열기 게이지 표시). `마감`을 누르면 하루 정산(손님별 기록과 손익) → 부적 상점 → 다음 날 영업, 5일째가 끝나면 결과 화면(`성공!` → `홈으로`). 골드가 바닥나면 `실패…`
- 화면 지도는 [로드맵 3-1](docs/ROADMAP.md)에 있습니다
- 망치 위 타이밍 게이지: 표시가 가운데에 올 때 누르면 퍼펙트(성공 확률 +8%p, 연속이면 최대 +12%p)
- 부적 카드 15장(`assets/data/charms.json`): 하루 정산 뒤 부적 상점에서 오늘의 3장 중 1장을 받아 슬롯 5칸에 끼웁니다(지금은 무료, 10단계에서 골드로 사기). 영업 화면 맨 아래 슬롯을 길게 누르면 설명
- 구글 플레이 비공개 테스트용 빌드 방법은 [RELEASE.md](docs/RELEASE.md)

| 항목 | 값 |
| --- | --- |
| 앱 이름(폰에 보이는 이름) | 대장간 도박사 |
| 안드로이드 패키지 ID | `com.sinbiworks.forge_gambler` |
| Dart 패키지 이름 | `forge_gambler` |
| Flutter | 3.50.3 stable (Dart 3.14.3) |
| 주요 패키지 | `flame`, `material_ui` |
| 화면 방향 | 세로 고정 |

## 폴더 구조

```
lib/
  main.dart                      앱 시작점 (세로 고정 후 앱 실행)
  app.dart                       테마(색, 기기 기본 글꼴)와 화면 이동 규칙 연결
  audio/
    sound_board.dart             효과음 재생 (설정에서 끌 수 있음)
  settings/
    app_settings.dart            효과음·진동 켜기/끄기
  nav/
    routes.dart                  모든 화면 이름, 화면 만들기, 어디서든 홈으로 가기
  ui/
    screens/                     홈, 모드 선택, 하루 정산, 상점, 결과 등 (공통 틀은 game_page.dart)
    palette.dart                 게임 색 모음 (용광로 주황, 밤 남색)
    title_screen.dart            타이틀 화면 (제목, 시작 버튼)
    forge_screen.dart            영업 화면 (골드, 손님 카드, 무기, 확률 막대, 열기 게이지, 망치 버튼)
    customer_portrait.dart       손님 얼굴 픽셀 그림
    anvil_painter.dart           모루와 무기를 코드로 그리는 그림 (단계별 빛)
    weapon_sprites.dart          무기 5종 픽셀 지도와 등급별 색 (녹슨 쇠 → 전설)
    pixel_button.dart            각진 픽셀아트 버튼
    timing_gauge.dart            망치질 타이밍 게이지 (판정 구역과 움직이는 표시)
  data/
    table_loader.dart            앱에 든 확률표 파일 읽기
  game/
    title_backdrop_game.dart     타이틀 배경 애니메이션 (Flame)
assets/sfx/                      효과음 WAV (tool/make_sfx.py로 코드 합성)
tool/make_sfx.py                 효과음 만들기:  python3 tool/make_sfx.py
tool/make_icons.py               앱 아이콘 만들기: python3 tool/make_icons.py
android/                         안드로이드 앱 설정
test/                            위젯 테스트
```

확률, 손님, 부적 같은 게임 규칙은 화면과 분리한 순수 Dart 폴더(`lib/logic/`)에 두어,
화면 없이도 테스트와 밸런스 시뮬레이션을 돌릴 수 있게 합니다.

```
lib/logic/
  enhance_table.dart             강화 확률표 읽기와 성공 확률 보정 규칙
  enhance_engine.dart            망치 한 번의 결과(성공·유지·하락·파괴), 열기 게이지, 시드
  customer.dart                  손님 3종(목표·보수·위약금·팁)과 주문, 일차별 손님 뽑기
  weapon.dart                    무기 5종(검·망치·철퇴·도끼·방패)과 단계별 등급·이름
  forge_session.dart             영업 화면 상태(골드, 손님 주문, 단계, 두드릴 수 없는 이유)
  run_state.dart                 한 판의 상태(모드, 며칠째), 화면을 넘겨도 골드가 이어지게
  hammer_timing.dart             망치질 타이밍 판정(퍼펙트·좋음·보통·빗나감), 게이지 속도, 연속 보너스
assets/data/enhance_table.json   강화 확률표 데이터 (값만 고치면 밸런스가 바뀜)
tool/simulate.dart               밸런스 시뮬레이터
docs/ROADMAP.md                  하루 한 단계 개발 순서와 진행 상황
```

---

## 폰에서 바로 받아 설치하기 (PC 필요 없음)

main 브랜치에 코드가 올라가면 GitHub가 자동으로 안드로이드 앱 파일(APK)을 만들어
[Releases](https://github.com/sinbiworks/flutter/releases) 페이지에 올립니다.
빌드는 보통 10분 안팎 걸립니다. 이 레포는 공개 레포라 GitHub 로그인 없이 받을 수 있습니다.

**최신 APK 받기:** https://github.com/sinbiworks/flutter/releases/latest/download/forge_gambler.apk

### 갤럭시 S25+에서 설치하는 순서

1. 폰의 **삼성 인터넷**이나 **Chrome**에서 위 주소를 엽니다. `forge_gambler.apk` 다운로드가 시작됩니다.
   - "이 파일은 기기에 손상을 줄 수 있습니다" 같은 경고가 뜨면 **무시하고 다운로드**를 누릅니다.
2. 다운로드가 끝나면 알림이나 **내 파일 → 다운로드**에서 `forge_gambler.apk`를 누릅니다.
3. 처음 한 번은 **"출처를 알 수 없는 앱"** 안내가 뜹니다.
   **설정**을 누르고, 파일을 연 앱(예: 삼성 인터넷, Chrome, 내 파일)의 **권한 허용**을 켠 뒤 뒤로 돌아갑니다.
4. **설치**를 누릅니다.
   - "Play 프로텍트에서 앱을 차단했습니다"나 "안전하지 않은 앱" 창이 뜨면 **세부정보 더보기 → 무시하고 설치**를 누릅니다.
     스토어에 올리기 전 테스트 빌드라서 뜨는 경고입니다.
5. 홈 화면이나 앱스 화면에서 **대장간 도박사**를 켭니다.

### 새 빌드로 업데이트할 때

지금 테스트 빌드는 빌드할 때마다 서명 키가 새로 만들어집니다.
그래서 새 APK를 설치할 때 **"앱이 설치되지 않았습니다"**가 뜨면,
기존 **대장간 도박사** 앱을 길게 눌러 **삭제**한 뒤 새 APK를 다시 설치하세요.
(출시용 서명 키를 만들면 이 과정은 없어집니다.)

### 빌드가 잘 됐는지 보기

레포의 [Actions](https://github.com/sinbiworks/flutter/actions) 탭에서 `Android APK` 작업이 초록색 체크면 성공입니다.
설정 파일: `.github/workflows/android-apk.yml`

---

## (개발용) PC에 연결한 갤럭시 폰에서 실행하기

코드를 고치면서 폰에 바로 반영해 보고 싶을 때 쓰는 방법입니다.
아래는 **Windows PC + 갤럭시 S25+** 기준입니다. 맥에서도 순서는 같습니다.
처음 한 번만 하면 되는 준비(1~5단계)와, 매번 하는 실행(6단계)으로 나뉩니다.

### 1. Flutter SDK 설치 (PC, 처음 한 번)

Flutter는 이 앱을 만들고 빌드하는 도구입니다.

1. [Git for Windows](https://git-scm.com/downloads/win)를 설치합니다. (Flutter가 Git을 씁니다)
2. [Flutter 설치 안내 페이지](https://docs.flutter.dev/get-started/install/windows/mobile)에서
   **stable** 채널 SDK zip을 받아 `C:\dev\flutter`처럼 **공백과 한글이 없는 경로**에 풉니다.
   (`C:\Program Files` 안은 권한 문제가 생기니 피하세요.)
3. 시작 메뉴에서 "환경 변수"를 검색해 **사용자 변수 `Path`**에 `C:\dev\flutter\bin`을 추가합니다.
4. 새 PowerShell 창을 열고 확인합니다.

   ```powershell
   flutter --version
   ```

   `Flutter 3.50.3` 이상이 나오면 됩니다. 이 프로젝트는 Dart 3.14.3 이상이 필요합니다.

### 2. Android Studio 설치 (PC, 처음 한 번)

Android Studio를 설치하면 안드로이드 앱을 빌드하는 데 필요한 Android SDK와 JDK가 함께 들어옵니다.

1. [Android Studio](https://developer.android.com/studio)를 설치하고 처음 실행해 기본 설정(Standard)으로 마칩니다.
2. Android Studio에서 **Settings → Languages & Frameworks → Android SDK**로 갑니다.
   - **SDK Platforms** 탭: 최신 Android 버전에 체크
   - **SDK Tools** 탭: `Android SDK Build-Tools`, `Android SDK Command-line Tools (latest)`,
     `Android SDK Platform-Tools`에 체크 후 Apply
3. (선택) **Plugins**에서 `Flutter`를 설치하면 Android Studio 안에서 바로 실행할 수 있습니다.
4. PowerShell에서 안드로이드 라이선스에 동의합니다. 질문마다 `y`를 누르면 됩니다.

   ```powershell
   flutter doctor --android-licenses
   ```

### 3. 설치 확인: flutter doctor (PC)

```powershell
flutter doctor
```

`Flutter`와 `Android toolchain` 줄에 ✓ 표시가 나오면 준비 완료입니다.
`Visual Studio`나 `Chrome` 줄의 경고는 폰 실행과 상관없으니 넘어가도 됩니다.

### 4. 갤럭시 S25+에서 USB 디버깅 켜기 (폰, 처음 한 번)

USB 디버깅은 PC가 폰에 앱을 설치하고 실행할 수 있게 허락하는 설정입니다.

1. **설정 → 휴대전화 정보 → 소프트웨어 정보**로 갑니다.
2. **빌드번호**를 7번 연달아 누릅니다. PIN을 입력하면 "개발자 모드를 켰습니다"가 뜹니다.
3. **설정** 맨 아래에 새로 생긴 **개발자 옵션**으로 들어가 **USB 디버깅**을 켭니다.
4. 데이터 전송이 되는 USB-C 케이블로 폰을 PC에 연결합니다. (충전 전용 케이블은 안 됩니다)
5. 폰에 **"USB 디버깅을 허용하시겠습니까?"** 창이 뜨면
   **"이 컴퓨터에서 항상 허용"**에 체크하고 **허용**을 누릅니다.

> 폰이 PC에서 안 잡히면 [삼성 안드로이드 USB 드라이버](https://developer.samsung.com/android-usb-driver)를
> 설치하고 케이블을 다시 꽂아 보세요.

### 5. 코드 받기 (PC, 처음 한 번)

```powershell
cd C:\dev
git clone https://github.com/sinbiworks/flutter.git forge_gambler
cd forge_gambler
flutter pub get
```

`flutter pub get`은 `pubspec.yaml`에 적힌 패키지(Flame 등)를 내려받는 명령입니다.
이미 받아 둔 폴더라면 `git pull` 후 `flutter pub get`만 하면 됩니다.

### 6. 폰에서 실행하기 (매번)

프로젝트 폴더(`C:\dev\forge_gambler`)에서 실행합니다.

1. 연결된 기기를 확인합니다.

   ```powershell
   flutter devices
   ```

   `SM-S936N (mobile) • R3CX...` 처럼 **SM-S936**으로 시작하는 줄이 갤럭시 S25+입니다.

2. 앱을 실행합니다.

   ```powershell
   flutter run
   ```

   기기가 여러 개 보이면 `flutter run -d <기기 ID>`로 고릅니다. (`<기기 ID>`는 위 목록의 두 번째 칸)

   **첫 빌드는 Gradle(안드로이드 빌드 도구)을 내려받느라 5~10분 넘게 걸릴 수 있습니다.**
   두 번째부터는 훨씬 빨라집니다. 끝나면 폰에 "대장간 도박사" 앱이 설치되고 바로 켜집니다.

3. 실행 중인 PowerShell 창에서 쓸 수 있는 키
   - `r`: 핫 리로드 (코드를 고친 뒤 앱을 끄지 않고 바로 반영)
   - `R`: 앱 처음부터 다시 시작
   - `q`: 실행 종료 (폰에 설치된 앱은 그대로 남습니다)

### (선택) APK 파일로 폰에 설치하기

`flutter run` 없이 앱 파일(APK)만 만들어 설치하는 방법입니다. 케이블을 뺀 뒤에도 앱은 폰에 남습니다.

```powershell
flutter build apk --release
```

만들어진 파일: `build\app\outputs\flutter-apk\app-release.apk`
(지금은 테스트용 디버그 키로 서명됩니다. 스토어 출시용 서명은 나중에 따로 설정합니다.)

설치 방법은 둘 중 하나를 고르면 됩니다.

- **케이블로 바로 설치 (추천)**: 폰을 연결한 채로

  ```powershell
  flutter install
  ```

- **파일을 옮겨 설치**: APK 파일을 폰의 `내 파일 → 다운로드`로 복사한 뒤 폰에서 눌러 설치합니다.
  "출처를 알 수 없는 앱" 경고가 뜨면, 안내에 따라 **내 파일** 앱의 설치 권한을 허용합니다.

### 자주 막히는 곳

| 증상 | 해결 |
| --- | --- |
| `flutter devices`에 폰이 안 보임 | 데이터 케이블인지 확인 → 폰 알림창의 USB 설정을 **파일 전송**으로 → USB 디버깅 허용 창 다시 확인 → 삼성 USB 드라이버 설치 |
| `unauthorized`로 보임 | 폰 화면의 USB 디버깅 허용 창에서 **허용**을 누르지 않은 상태. 케이블을 다시 꽂고 허용 |
| `Android license status unknown` | `flutter doctor --android-licenses` 실행 후 모두 `y` |
| `Android SDK not found` | Android Studio의 SDK Manager에서 Command-line Tools 설치 후 `flutter doctor` 다시 실행 |
| 첫 `flutter run`이 오래 멈춘 것 같음 | Gradle을 내려받는 중입니다. 10분 정도는 기다려 주세요 |
| 한글이 □로 보임 | `flutter pub get`을 다시 하고 앱을 완전히 다시 실행(`R`이 아니라 `q` 후 `flutter run`) |

---

## 개발용 명령 (PC 또는 클라우드)

```bash
flutter analyze         # 코드 검사
flutter test            # 테스트 실행
flutter run -d chrome   # 크롬 브라우저에서 빠르게 화면 보기
dart run tool/simulate.dart              # 밸런스 시뮬레이터 (1만 번, 시드 42)
dart run tool/simulate.dart --bonus 4    # 매 시도 타이밍 보정 +4%p로 가정
```

시뮬레이터는 레포 맨 위 폴더(pubspec.yaml이 있는 곳)에서 실행합니다.
`--runs`(반복 횟수), `--seed`(난수 시드), `--table`(다른 확률표 JSON) 옵션도 있습니다.

## 라이선스와 에셋 출처

그림, 소리, 폰트의 출처는 [CREDITS.md](CREDITS.md)에 기록합니다. 저작권 없는 에셋(CC0, 퍼블릭 도메인, 코드로 직접 만든 것)만 씁니다.
