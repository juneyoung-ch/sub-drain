# Codex와 Claude Code 간 작업 인수인계

- 구현을 시작하거나 이어받을 때 이 파일 옆의 `HANDOFF.md`를 읽고, `git status --short --branch`, `git diff`, `git diff --cached`로 실제 변경을 확인한다. 두 도구 모두 `subdrain-flutter/`에서 작업한다.
- 새 작업은 첫 수정 전에 요청과 완료 조건을 기록한다. 구현 단계를 마치거나 테스트 결과가 나오면 바로 기록을 갱신한다. 오래 걸리는 빌드나 업로드는 시작 전에 대상과 진행 상태를 적고, 이어받을 때 먼저 완료 여부를 확인한다.
- `HANDOFF.md`에는 현재 작업, 관련 파일, 중요한 결정, 확인한 결과, 미검증 항목, 다음 행동 한 가지를 짧게 남긴다. 작업이 끝나면 완료로 표시한다. 인증 정보나 사용자 데이터 원문은 기록하지 않는다.
- 도구를 전환하면 기존 수정과 스테이징 상태를 보존하고 첫 미완료 단계부터 진행한다. 두 도구가 같은 파일을 동시에 수정하지 않도록 먼저 이전 도구의 편집을 멈춘다.

# APK build delivery

The user authorized automatic Google Drive uploads after successful APK builds performed by an agent in this project.

After each successful APK build, upload the resulting APK using the connected Google Drive upload_file tool. The destination folder is Subdrain, ID `1-ZZPmLzRTzbI2ds8Cqn-aNJ0cXAiiYNp`, URL https://drive.google.com/drive/folders/1-ZZPmLzRTzbI2ds8Cqn-aNJ0cXAiiYNp . Verify the folder before uploading. Never overwrite earlier builds.

Read the actual version from pubspec.yaml and use the filename `Subdrain-<version>-<build-mode>-<yyyy-MM-dd-HHmmss>.apk` using local Asia/Seoul time. Verify the uploaded file with Google Drive metadata and report its link. If the connector fails, report the build as successful and the upload as pending. Never report an upload without verified success. Do not upload source code, user data, credentials, or signing keys.

The Drive connector accepts files up to 100 MiB. When the universal APK exceeds that limit, build with `flutter build apk --debug --split-per-abi --no-pub` (use the requested build mode) and upload each ABI APK separately. Include its ABI in the filename, `Subdrain-<version>-<abi>-<build-mode>-<yyyy-MM-dd-HHmmss>.apk`. ARM64 is the usual modern Android phone download. Verify each uploaded size and parent folder. Keep the existing universal APK when available.

This instruction applies to builds performed by the agent. Standalone Android Studio or terminal builds require a separately authenticated upload hook and are not covered by this workflow.

# Project UI/UX & Animation Guidelines (Toss Design Style)

이 프로젝트의 모든 Flutter UI, 화면 전환, 인터랙션 코드는 아래 6가지 원칙과 스펙을 준수하여 작성한다. 무거운 외부 애니메이션 패키지 대신 Flutter 기본 위젯(`AnimationController`, `TweenAnimationBuilder`, `Listener`, `CupertinoPageRoute`, `showModalBottomSheet`)을 우선 사용한다.

## 1. 레이아웃 & 컬러 시스템 (TDS Style)
- **배경 및 카드:** 화면 전체 배경(`Scaffold.backgroundColor`)은 연한 쿨그레이(`Color(0xFFF2F4F6)`)를 사용하고, 각 정보 그룹은 모서리가 둥근(`BorderRadius.circular(22)`) 순백색(`Colors.white`) 카드 형태로 분리한다.
- **여백(Whitespace):** 카드 간 간격은 `12px ~ 16px`, 카드 내부 패딩은 `20px ~ 24px`로 넉넉하게 설정한다.
- **컬러 팔레트:**
  - Primary (메인 포인트): `Color(0xFF3182F6)`
  - Title / Body (주요 텍스트): `Color(0xFF191F28)`
  - Subtitle / Caption (보조 텍스트): `Color(0xFF8B95A1)`
  - Divider / Handle (구분선 및 핸들): `Color(0xFFE5E8EB)`
- **그림자 배제:** 무거운 `BoxShadow`를 사용하지 않고 배경색과 카드 색상의 명도 대비로만 계층을 구분한다.

## 2. 쫀득한 터치 마이크로 인터랙션 (`TossBounceButton`)
- 클릭 가능한 모든 버튼과 카드는 `GestureDetector`나 `InkWell` 대신 `Listener` 기반의 `TossBounceButton`으로 감싸 스크롤 뷰 내에서도 즉각 반응하게 한다.
- **동작 스펙:** 터치(`onPointerDown`) 시 `100ms` 동안 `scale: 0.96`으로 축소(`Curves.easeOutCubic`), 손을 뗄 때(`onPointerUp`) `200ms` 동안 `Curves.easeOutBack` 커브로 탄성 있게 복원되며 `HapticFeedback.lightImpact()`를 실행한다.

## 3. 화면 전환 & 바텀 시트 (`showTossBottomSheet`)
- **페이지 전환:** 좌측 엣지 스와이프 뒤로가기(Swipe-back)와 부드러운 슬라이드가 지원되는 `CupertinoPageRoute` 또는 감속 커브(`Curves.fastOutSlowIn`, `350ms`)가 적용된 커스텀 `PageRouteBuilder`를 사용한다.
- **바텀 시트:** 모달 팝업(`showDialog`) 대신 `showModalBottomSheet(isScrollControlled: true, backgroundColor: Colors.transparent)`를 사용한다. 상단 `BorderRadius.vertical(top: Radius.circular(24))`, 흰색 배경, 상단 중앙에 가로 `40px`, 세로 `4px`의 둥근 회색 핸들 바(`Color(0xFFE5E8EB)`)를 배치하고 `MediaQuery.of(context).viewInsets.bottom`으로 키보드 높이에 자동 대응한다.

## 4. 숫자 롤링/카운팅 애니메이션 (`TossRollingNumber`)
- 금액, 시간, 수당, 주요 통계 수치가 렌더링되거나 변경될 때는 `TweenAnimationBuilder<double>`(duration: `600ms`, curve: `Curves.easeOutExpo`)을 적용해 목표 숫자까지 부드럽게 카운팅되며 올라가게 한다.
- 숫자 변경 시 좌우 자간 흔들림을 방지하기 위해 `TextStyle`에 `fontFeatures: [FontFeature.tabularFigures()]`를 적용하고 천 단위 콤마 포맷팅을 유지한다.

## 5. 리스트 순차 등장 애니메이션 (`TossStaggeredItem`)
- `ListView`나 `Column`에 여러 카드나 리스트 아이템이 배치될 때는 각 아이템의 `index`에 따라 `index * 50ms`의 지연 시간(Stagger delay)을 두고 아래에서 위로 `16px` 이동(`Offset(0, 16)` -> `Offset.zero`)하면서 투명도가 `0.0 -> 1.0`으로 페이드 인(`duration: 350ms`, `Curves.easeOutCubic`)되게 구현한다.

## 6. 타이포그래피 & UX 라이팅
- 폰트 굵기 대비(`FontWeight.bold` vs `FontWeight.normal`)를 명확히 해 시각적 위계를 잡는다.
- 버튼 및 안내 문구는 딱딱한 명사형('확인', '저장하기') 대신 친근하고 명확한 행동 유도형('다음으로', '저장할게요')을 사용한다.
