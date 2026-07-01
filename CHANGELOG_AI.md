# CHANGELOG_AI.md — AI 변경 이력

## 2026-07-01

### 프로젝트 문서 체계 정립
- `AI_CTO.md` 생성 — 운영 규칙, CTO 역할, 문서 체계 정의
- `PROJECT_STATUS.md` 생성 — 프로젝트 현황 요약 (기존 `project_status/` 체계와 통합)
- `NEXT_TASK.md` 생성 — 루트 레벨 태스크 포인터
- `CHANGELOG_AI.md` 생성 — 본 파일
- 기존 `project_status/`, `worknote/` 문서군과 연동하는 문서 체계 완성

### 외부 연동
- GitHub 리포지토리 `ibnetsoft/ilddang` Public 전환 확인
- 원격 저장소: `https://github.com/ibnetsoft/ilddang.git`
- 브랜치: `air-0109-scene-upload-pipeline`

### 프로젝트 현황 요약
- 현재 Phase: Longform Mode Completion (AIR-0109 완료)
- 다음 Task: AIR-0110 (Worker 상태 계약 정규화)
- Longform Mode 집중 개발 중, 다른 3개 모드는 구조 보존만 유지
- GitHub Actions CI 구성 완료

---

## 2026-06-30 (기존 작업)

### AIR-0109 — Scene Pipeline & Review Fixes
- Commit: `36ac3364`
- 2x2 crop output을 Project Scene에 연결
- Panels → sequential Scene destinations 매핑
- `scene_NNN_crop.png` 결정적 파일명 규칙
- Import/duplicate/missing/invalid/large-upload 계약 문서화

---

## 2026-06-29 (기존 작업)

### AIR-0108 — Longform Scene Asset Review
- 이미지/비디오 상태, 최종 클립 순서, missing-visual gating
- Scene 교체 컨트롤 (image/video 슬롯이 서로를 덮어쓰지 않도록 수정)

### AIR-0107 — Bulk Media Import Validation
- Scene filename을 authoritative source로
- Gemini는 fallback 전략으로 전환
- 중복/점유 Scene 슬롯 덮어쓰기 방지

### AIR-0106 — Production Pipeline Audit
- 전체 Longform 파이프라인 감사
- Crop → Scene handoff, bulk matching, duplicate 보호 누락 식별

### AIR-0103 — Plan Route Separation
- `/script-plan`은 longform claim 전용
- `/music-plan`은 실제 music project에서만 열리도록

### AIR-0102 — Longform User Flow Documentation
- `docs/LONGFORM_USER_FLOW.md` 작성

### AIR-0101 — Task ID 문서 시스템 도입
- `WORK_INDEX.md`, worknote/ 체계 구축

### AIR-0100 — Longform-First Baseline Lock
- 4개 모드 정의, Longform 우선순위 확정

### AIR-0099 — Topic Claim Flow 안정화
- 추천 topic → project 생성 → `/script-plan` redirect Browser 검증 완료
