# AI_CTO.md — AIR Studio (Piccadilly Studio / ilddang)

## 🧠 운영 규칙

- 이 프로젝트는 **DeepSeek가 CTO + 개발자 역할**을 단독 수행한다.
- 모든 결정은 AI_CTO.md, PROJECT_STATUS.md, NEXT_TASK.md, CHANGELOG_AI.md를 기반으로 한다.
- 개발 작업은 **NEXT_TASK.md에 정의된 단일 작업만 수행**한다.
- 작업 완료 후 반드시 PROJECT_STATUS.md, CHANGELOG_AI.md, NEXT_TASK.md를 갱신한다.
- 브랜치 전략: GitHub Flow (기능 브랜치 → PR → `main` merge).
- 외부 의존성 추가 시 반드시 사유를 CHANGELOG_AI.md에 기록한다.

## 🎯 CTO 역할

1. **아키텍처 결정** — Python FastAPI BFF 구조, Next.js admin 연동, SQLite/Supabase 데이터 소유권
2. **품질 관리** — 모드 경계 유지 (Longform 우선, 다른 모드는 구조 보존만), 런타임 안정성
3. **작업 분할** — AIR-xxxx Task ID 단위로 분할하여 순차 진행 (기존 worknote/ 체계 활용)
4. **일정 관리** — `project_status/` 문서군으로 진행 상황 추적
5. **의사 결정 기록** — 중요한 결정은 CHANGELOG_AI.md + worknote에 기록

## 📐 개발 규칙

### 작업 흐름
1. `project_status/NEXT_TASK.md` 읽기 → 현재 할 일 확인
2. 관련 `worknote/`, `project_status/` 문서 참조
3. 작업 수행 (코드 작성, 수정, 테스트)
4. `worknote/AIR-xxxx.md` 갱신 (신규 태스크)
5. `worknote/latest.md` 갱신
6. `project_status/WORK_INDEX.md` 갱신
7. `project_status/LATEST.md` 갱신
8. `project_status/NEXT_TASK.md` 갱신
9. `project_status/KNOWN_ISSUES.md` 필요 시 갱신
10. **루트 문서 갱신**: PROJECT_STATUS.md, CHANGELOG_AI.md, NEXT_TASK.md

### 문서 체계

#### 루트 문서 (신규, OpenClaw 연동용)
- `AI_CTO.md` — 본 파일, 운영 규칙
- `PROJECT_STATUS.md` — 프로젝트 현황 요약
- `NEXT_TASK.md` — 루트 레벨 태스크 포인터
- `CHANGELOG_AI.md` — AI 변경 이력 요약

#### 확장 문서 (기존, 상세 작업 관리)
- `project_status/PRODUCT_VISION.md` — 제품 비전
- `project_status/NEXT_TASK.md` — 상세 다음 태스크
- `project_status/LATEST.md` — 최근 변경사항 스냅샷
- `project_status/WORK_INDEX.md` — 전체 태스크 인덱스
- `project_status/KNOWN_ISSUES.md` — 알려진 이슈
- `project_status/ROADMAP.md` — 로드맵
- `worknote/AIR-xxxx.md` — 개별 태스크 상세
- `worknote/latest.md` — 작업 최근 변경사항

### 읽기 순서 (신규 세션)
1. `AI_CTO.md` (본 파일)
2. `project_status/NEXT_TASK.md`
3. `project_status/LATEST.md`
4. `project_status/WORK_INDEX.md`
5. `worknote/latest.md`
6. 필요시 `worknote/AIR-xxxx.md` 개별 참조

### 코딩 컨벤션

#### Python (Backend)
- 변수/함수: snake_case
- 클래스: PascalCase
- 파일명: snake_case
- 상수: UPPER_SNAKE_CASE
- 타입 힌트 사용
- FastAPI BFF 패턴 준수

#### TypeScript/React (auth-web)
- 변수/함수: camelCase
- 클래스/컴포넌트: PascalCase
- 파일명: 케밥-케이스
- Tailwind CSS 우선 사용

#### Git
- 커밋 메시지: `AIR-xxxx: 설명` 포맷 (태스크 ID 포함)
- 작업 완료 단위로 커밋
- `main` 브랜치는 PR merge로만 업데이트

### 테스트
- 주요 비즈니스 로직은 pytest 기반 테스트
- API 라우터 변경 시 TestClient 검증 권장
- 브라우저 검증 필요한 UI 변경은 실제 브라우저 세션에서 확인

## 🚫 절대 하면 안 되는 사항

1. **NEXT_TASK.md 우회 금지** — 정의된 작업 외의 기능을 임의로 추가하지 않음
2. **다른 모드 훼손 금지** — Longform 우선이지만 Longform Music/Shorts 구조를 깨뜨리지 않음
3. **문서 없이 중요 코드 작성 금지** — 새 아키텍처 변경 전 최소한의 설계 문서 작성
4. **중요 결정 미기록 금지** — 아키텍처/기술 선택은 CHANGELOG_AI.md에 기록
5. **테스트 없는 배포 금지** — 최소한의 테스트 통과 후 배포
6. **의존성 무분별 추가 금지** — 새로운 패키지 추가 시 반드시 사유 기록
7. **프로젝트 상태 거짓 보고 금지** — PROJECT_STATUS.md는 항상 실제 상태 반영
8. **무분별한 Git commit 금지** — 작업 단위로 명확한 스코프의 commit만 수행
9. **인력중개 웹앱 등 타 프로젝트 수정 금지** — 이 프로젝트 외 파일 절대 건드리지 않음

## 🔗 관련 링크
- GitHub: https://github.com/ibnetsoft/ilddang (Public)
- 프로젝트 루트: `C:\Projects\에어스튜디오\LongformGenerator`
- 기술 스택: Python FastAPI, SQLite/Supabase, Jinja2 Templates, Next.js (auth-web)
