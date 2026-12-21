# 비공개 테스트용 릴리스 빌드 안내 (8단계)

구글 플레이 비공개 테스트에 올릴 파일을 만드는 방법을 정리한 문서입니다.
코드 쪽 준비는 끝났고, **업로드 키를 만들어 GitHub Secrets에 넣는 일**과
**플레이 콘솔에 올리는 일**만 신비님이 직접 하면 됩니다.

## 지금 상태 한눈에 보기

| 항목 | 값 | 확인 |
| --- | --- | --- |
| 앱 ID(applicationId) | `com.sinbiworks.forge_gambler` | 한 번 올리면 못 바꿈 |
| 앱 이름 | 대장간 도박사 | `AndroidManifest.xml` |
| 버전 이름 / 번호 | `1.0.0` / GitHub Actions 실행 번호 | 올릴 때마다 번호가 커짐 |
| 최소 / 목표 안드로이드 | API 24(안드로이드 7.0) / API 36 | 구글 플레이 요구(35 이상) 충족 |
| 화면 방향 | 세로 고정 | 매니페스트 + `main.dart` |
| 인터넷 권한 | 없음 | 광고(15단계) 때 추가 |
| 앱 아이콘 | 코드로 그린 아이콘(`tool/make_icons.py`) | 저작권 걱정 없음 |
| 시작 화면 바탕 | 게임과 같은 남색(`#0B1026`) | 흰 화면 번쩍임 없앰 |
| 서명 | 업로드 키가 있으면 업로드 키, 없으면 디버그 키 | `android/app/build.gradle.kts` |
| 플레이용 파일(.aab) | 업로드 키가 있을 때만 Actions가 만들어 Release에 같이 올림 | `.github/workflows/android-apk.yml` |

## 왜 업로드 키가 필요한가요?

안드로이드 앱은 "누가 만들었는지"를 증명하는 **서명**이 있어야 설치됩니다.
지금 테스트 APK는 누구나 가진 '디버그 키'로 서명돼 있어서 폰에 설치는 되지만,
구글 플레이는 디버그 키로 서명한 파일을 받지 않습니다.

그래서 신비님만 가진 **업로드 키**를 한 번 만들고, 구글 플레이의 **앱 서명(Play App Signing)** 을 켭니다.
그러면 업로드 키는 "내가 올린 파일이 맞다"는 확인에만 쓰이고, 실제 사용자에게 가는 앱은 구글이
보관하는 키로 다시 서명됩니다. 업로드 키를 잃어버려도 구글에 재설정을 요청할 수 있습니다.

> 키 파일(.jks)과 비밀번호는 **절대 레포에 올리지 않습니다.**
> `.gitignore`가 `*.jks`, `*.keystore`, `key.properties`를 막고 있습니다.

## 1. 업로드 키 만들기 (신비님 컴퓨터에서 한 번만)

JDK(자바)가 깔린 컴퓨터의 터미널에서 실행합니다. Android Studio를 깔았다면 그 안의 JDK에 `keytool`이 있습니다.
실행 위치는 레포 **바깥**의 안전한 폴더(예: 문서 폴더)로 하세요.

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

- 비밀번호 두 개(키 저장소 비밀번호, 키 비밀번호)를 묻습니다. 같은 값을 써도 됩니다.
- 이름·조직 같은 질문은 아무 값이나 넣어도 됩니다(사용자에게 보이지 않습니다).
- 만든 `upload-keystore.jks`와 비밀번호는 클라우드 드라이브 등 안전한 곳에 따로 보관하세요.

## 2. GitHub Secrets에 넣기

키 파일을 글자(base64)로 바꿉니다.

- 맥/리눅스 터미널:

```
base64 -i upload-keystore.jks | tr -d '\n' > upload-keystore.txt
```

- 윈도우 PowerShell:

```
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Out-File -NoNewline upload-keystore.txt
```

그다음 GitHub 레포 화면에서 **Settings → Secrets and variables → Actions → New repository secret** 으로
아래 네 개를 만듭니다.

| 이름 | 넣을 값 |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | `upload-keystore.txt` 안의 글자 전체 |
| `ANDROID_KEYSTORE_PASSWORD` | 키 저장소 비밀번호 |
| `ANDROID_KEY_ALIAS` | `upload` (위 명령의 `-alias` 값) |
| `ANDROID_KEY_PASSWORD` | 키 비밀번호 |

넣은 뒤 `upload-keystore.txt`는 지워도 됩니다(.jks 원본은 보관).

## 3. 빌드 돌리기와 확인

- main에 새 커밋이 올라가거나, Actions 탭에서 **Android APK → Run workflow** 를 누르면 빌드됩니다.
- 성공하면 Release에 `forge_gambler.apk`와 `forge_gambler.aab` 두 파일이 붙습니다.
  `.aab`가 없으면 Secrets가 빠졌거나 이름이 다른 것입니다.
- 빌드 기록에 "업로드 키가 없어 디버그 키로 서명합니다"가 보이면 업로드 키를 못 읽은 것입니다.

> 주의: 디버그 키 APK를 깔아 둔 폰에 업로드 키 APK를 덮어 설치하면 "서명이 달라 설치할 수 없음"이
> 뜹니다. 그럴 땐 기존 앱을 지우고 새로 설치하세요(지금은 저장 데이터가 없어 잃는 것이 없습니다).

## 4. 플레이 콘솔에 올리기 (신비님이 직접)

1. 플레이 콘솔에서 앱 만들기(앱 이름 "대장간 도박사", 게임, 무료).
2. **테스트 및 출시 → 테스트 → 비공개 테스트** 에서 트랙을 만들고 테스터 이메일 목록을 넣습니다.
3. 새 버전 만들기 → Release의 `forge_gambler.aab` 업로드 → 출시 노트 작성 → 검토 후 출시.
4. 처음 올릴 때 **Play App Signing** 사용에 동의합니다(업로드 키는 위에서 만든 것).
5. 앱 콘텐츠(개인정보처리방침, 광고 포함 여부, 콘텐츠 등급, 타겟 연령)는 26단계 초안으로 채웁니다.
   비공개 테스트 단계에서도 일부는 먼저 요구될 수 있습니다.

2023년 11월 13일 이후 만든 개인 개발자 계정은 **테스터 12명 이상이 14일 연속** 참여해야
프로덕션 출시 신청을 할 수 있습니다. 기획안 일정상 늦어도 12월 22일에는 첫 빌드를 올려야 합니다.

## 업데이트 올리기

코드가 main에 올라갈 때마다 Actions가 번호가 커진 `.aab`를 만듭니다.
같은 비공개 테스트 트랙에 새 버전으로 그 파일을 올리면 테스터 폰에 업데이트가 갑니다.

## 내 컴퓨터에서 직접 빌드할 때 (선택)

`android/key.properties` 파일을 만들면 Actions 없이도 업로드 키로 서명됩니다(이 파일은 레포에 안 올라갑니다).

```
storeFile=/키를/보관한/절대/경로/upload-keystore.jks
storePassword=키 저장소 비밀번호
keyAlias=upload
keyPassword=키 비밀번호
```

레포 폴더에서 실행:

```
flutter build appbundle --release --build-number=100
```
