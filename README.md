# Subdrain

현재 개발하는 앱은 `subdrain-flutter/`의 Flutter 버전입니다.

## 프로젝트 열기

Android Studio에서 `subdrain-flutter/` 폴더를 엽니다.
Flutter SDK 경로가 필요하면 프로젝트 루트의 `.tools/flutter`를 지정합니다.
Android 네이티브 프로젝트만 열려면 `subdrain-flutter/android/`를 사용합니다.

## 실행

Flutter 앱 폴더에서 실행합니다.

```powershell
../.tools/flutter/bin/flutter.bat run
```

Flutter가 이미 PATH에 있다면 바로 `flutter run`을 사용할 수 있습니다.
PowerShell에서 스크립트 실행이 허용된 환경에서는 `. ../scripts/mobile-env.ps1`로
Android SDK, Java, Flutter 및 패키지 캐시 경로를 불러올 수도 있습니다.
`scripts/configure-mobile.ps1`은 Flutter Android 프로젝트의 로컬 개발 경로만 설정합니다.

## 검증 및 APK

`subdrain-flutter/`에서 실행합니다.

```powershell
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
flutter build apk --debug --no-pub
```

설치 파일: `subdrain-flutter/build/app/outputs/flutter-apk/app-debug.apk`

## 폴더

- `subdrain-flutter/`: 현재 앱 코드, 테스트, 카탈로그, Android/iOS 프로젝트
- `scripts/`: Flutter 개발 환경 설정
- `.tools/`: 로컬 Flutter SDK와 개발 캐시
- `.git/`: 저장소 이력

화면 구성과 데이터 저장 방식은 [앱 README](subdrain-flutter/README.md)를 참고하세요.
