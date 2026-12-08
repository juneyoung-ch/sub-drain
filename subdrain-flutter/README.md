# Subdrain Flutter

Dart/Flutter로 만든 구독·고정지출·급여·저축 기록 앱입니다.
앱 식별자는 `com.subdrain.flutterapp`입니다.

## 화면

- **대시보드**: 이번 달 구독 결제 예정액과 구독 수, 지출 비교 박스, 구독 결제 캘린더, 지출 그래프
- **내 구독**: 구독 검색·필터, 구독 추가·수정·삭제, 요금제·묶음 혜택과 중복 구독 확인
- **내 고정지출**: 보험, 계모임/회비, 통신요금, 월세, 관리비, 공과금 등 12개 추천 항목과 매월 반복 기록
- **내 급여**: 월별 급여·수입, 저축 금액과 계좌 이름, 계좌별 저축 합계와 기록 수정·삭제
- 시작 시 지갑의 지폐가 쓰레기통으로 들어가는 애니메이션. 기기의 애니메이션 줄이기 설정을 따릅니다.

고정지출은 시작일부터 매월 반복되며 해당 날짜가 없는 달에는 말일로 보정합니다.
반복 항목의 금액·시작일 수정과 삭제는 해당 항목의 전체 반복 일정에 적용됩니다.
급여와 저축은 실제 기록 날짜의 월에만 합산합니다.
저축 후 남은 급여는 기록한 수입에서 저축만 뺀 값이며 실제 계좌 잔액은 아닙니다.

## 개발 환경

프로젝트 루트의 `.tools/flutter`에 Flutter SDK가 설치되어 있습니다.
Android SDK, JDK와 승인된 Android SDK 라이선스가 필요합니다.
앱 폴더에서 로컬 Flutter SDK로 실행합니다.

```powershell
../.tools/flutter/bin/flutter.bat --version
../.tools/flutter/bin/flutter.bat pub get
../.tools/flutter/bin/flutter.bat run
```

SDK가 PATH에 있다면 `flutter` 명령으로도 실행할 수 있습니다.
PowerShell에서 스크립트 실행이 허용된 환경에서는 `. ../scripts/mobile-env.ps1`로
공통 개발 환경을 불러올 수 있습니다.
로컬 Android 경로를 다시 설정할 때는 프로젝트 루트의
`scripts/configure-mobile.ps1`을 사용합니다.

## 검증

이 앱 폴더에서 실행합니다.

```powershell
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
flutter build apk --debug --no-pub
```

계산·화면·저장 흐름과 서비스 검색 및 요금 추출을 테스트합니다.
작은 화면과 큰 글씨, 반복 지출의 말일 보정, 월별 합계, 계좌별 저축 합계,
기존 구독 데이터 보존, 저장 실패 시 입력 유지와 수정·삭제를 검증합니다.

디버그 APK: `build/app/outputs/flutter-apk/app-debug.apk`

Android 프로젝트는 `android/`, iOS 프로젝트는 `ios/`에 있습니다.
Android NDK는 `28.2.13676358`, Gradle은 9.4.1을 사용합니다.
iOS 실행·빌드에는 macOS와 Xcode 및 서명 설정이 필요합니다.
배포 서명과 스토어 출시는 설정하지 않았습니다.

## 데이터

기기에 SharedPreferences로 저장합니다.

- `subdrain-v1`: 구독과 샘플 여부, 숨긴 중복 알림
- `subdrain-money-v1`: 고정지출·급여·저축 기록

기존 구독 데이터는 유지하며 새 가계 기록은 별도로 저장합니다.
첫 구독 샘플은 6개, 월 80,100원입니다. 급여·저축·고정지출은 직접 기록하기 전까지 빈 상태입니다.
JSON 내보내기에는 구독과 가계 기록이 함께 포함됩니다.
JSON 가져오기, 계정·서버 동기화, 은행 연동과 알림 예약은 구현하지 않았습니다.
손상된 데이터는 자동으로 초기화하거나 덮어쓰지 않고 오류를 표시합니다.

구독 추가·수정 화면은 `catalog-live` 브랜치의 `assets/catalog.json`을 HTTPS로 불러옵니다. 서비스, 검색 별칭, 요금제, 묶음 혜택 또는 추출 규칙을 바꿀 때는 이 브랜치의 JSON을 갱신하면 됩니다. 앱에 포함된 같은 경로의 파일은 첫 오프라인 실행에 사용합니다. 이후에는 기기에 저장한 마지막 정상 카탈로그를 사용할 수 있습니다.

`livePrices`가 있는 서비스는 선택 시 공식 페이지에서 요금을 조회합니다. `dart run tool/check_live_prices.dart`로 공개 페이지와 추출 규칙이 맞는지 검사할 수 있습니다. 맞지 않으면 앱에 조회 실패와 참고 요금표의 확인일을 표시합니다. 계정별 할인이나 실제 청구액은 사용자가 직접 입력할 수 있습니다.
GitHub Actions의 **Refresh subscription catalog**가 매일 한국시간 오전 6시 23분에 실행되도록 예약되어 있습니다. Actions에서 수동으로도 실행할 수 있습니다. 네이버 MYBOX 개인 웹, 라프텔 결제 경로별 멤버십, 벅스 듣기 이용권, YES24 크레마클럽, 리디셀렉트 등의 공식 자료에서 정기 상품을 추출합니다. 나머지 미등록 서비스는 공식 페이지에 월·연 단위와 원화 가격이 명시된 구조화 요금표가 있는지 검사합니다. 새 용량과 가격은 서비스별 검증 후 `catalog-live`에 게시합니다. 실패하거나 기존 요금표 일부가 사라지면 그 서비스의 직전 요금표와 확인일을 유지합니다. 실행 로그의 `updated`와 `pending`에서 서비스별 결과를 확인할 수 있습니다.

로컬에서 `node tool/refresh_catalog.mjs assets/catalog.json --preview`로 변경 예정 상품을 확인하고, `node --test tool/refresh_catalog.test.mjs`로 수집 규칙을 테스트합니다.

지출 비교 박스의 식사·커피·영화 가격은 비교용 예시 단가입니다.
