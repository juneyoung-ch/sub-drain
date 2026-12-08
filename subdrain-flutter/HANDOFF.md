# Subdrain 작업 인수인계

## 현재 작업 — 완료

2026-12-08 · Claude Code (Codex에서 이어받음) · 브랜치 `feat/official-plan-catalog` · 커밋 전

미등록 요금제와 용량을 공식 공개 요금표에서 발견하고 매일 `catalog-live`를 갱신한다. 서비스별 조회에 실패하면 마지막 정상 가격과 확인일을 유지하고, 저장된 개인 청구액은 보존한다.

## 관련 파일

- `tool/refresh_catalog.mjs`: 수집기. MYBOX, YES24, 라프텔, 벅스, 리디셀렉트, Uber One 전용 규칙이 있고, 나머지 미등록 서비스는 JSON-LD의 조건 없는 KRW 월·연 요금만 읽는다.
- `tool/refresh_catalog.test.mjs`: 수집 규칙과 실패 시 유지 동작을 검사한다. Claude Code가 추가했다.
- `../.github/workflows/refresh-subscription-catalog.yml`: 저장소 루트에 있고 untracked 상태다. 매일 06:23 KST에 실행하고 수동 실행도 지원한다.
- `lib/online_catalog.dart`: live 피드의 요금제가 비어 있으면 번들의 `collected` 요금표로 보완한다. `test/service_picker_test.dart`에 테스트를 추가했다.
- `assets/catalog.json`: 라프텔·벅스·리디셀렉트·YES24·MYBOX 수집 결과를 반영했다.

## 확인 결과

- `node --test tool/refresh_catalog.test.mjs`: 11개 통과
- `flutter analyze`: 이슈 없음. Flutter SDK는 PATH에 없고 `..\.tools\flutter\bin\flutter.bat`에 있다.
- `flutter test`: 51개 모두 통과
- 실제 페이지 `--preview`: 6개 서비스 updated. 나머지는 pending이다. canva·coupang은 403, longblack은 429, yogiyo는 출처 변경, 그 외는 구조화 요금표가 없다.

## 미검증

- GitHub Actions에서 실제로 실행하지 않았다. 권한은 확인했다. 개인 공개 저장소이고 `main`·`catalog-live` 모두 보호 규칙과 Ruleset이 없으며, job에 `contents: write`가 선언돼 있다. 저장소 설정 변경은 필요 없다.
- 예약 실행과 수동 실행은 워크플로가 `main`에 있어야 동작한다. `feat/official-plan-catalog` push 후 `main` 머지는 사용자 확인을 기다린다.
- Uber One은 live 수집에는 성공하지만 번들 스냅샷에는 아직 반영하지 않았다.

## 다음 행동

변경 사항을 커밋하고 PR을 연 뒤 Actions에서 workflow_dispatch로 한 번 실행해 본다.
