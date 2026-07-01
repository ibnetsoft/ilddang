# PROJECT_STATUS.md — AIR Studio

## 📋 프로젝트 개요

- **프로젝트명**: AIR Studio (Piccadilly Studio / ilddang)
- **GitHub**: https://github.com/ibnetsoft/ilddang (Public)
- **시작일**: 2026-04-30 (추정)
- **CTO/개발자**: DeepSeek (AI)
- **목표**: AI 기반 YouTube 영상 자동화 제작 플랫폼
- **대상 사용자**: 장편(Longform) 영상을 제작하는 온라인 작업자

## 📐 아키텍처 개요

```
┌──────────────────────────────────────────────────┐
│                  AIR Studio Runtime               │
│  Python FastAPI + Jinja2 Templates + SQLite       │
│  BFF Layer: Worker-facing 라우터 + API           │
├──────────────────────────────────────────────────┤
│              auth-web (Next.js Admin)             │
│  관리자 정책, payout, 사용자 관리, Supabase 연동  │
├──────────────────────────────────────────────────┤
│              External Services                    │
│  Gemini AI, ElevenLabs TTS, MoviePy               │
│  Supabase (PostgreSQL), Google Drive              │
└──────────────────────────────────────────────────┘
```

## 🏃 현재 Sprint / Phase

| 항목 | 내용 |
|------|------|
| Phase | **Longform Mode Completion** |
| 상태 | ⏳ 진행 중 (AIR-0109 완료, AIR-0110 대기) |
| 목표 | Longform 작업자 플로우 완성 (topic → plan → media → review → export) |
| 브랜치 | `air-0109-scene-upload-pipeline` |

## ✅ 완료된 주요 기능

| 기능 | Task ID | 완료일 | 설명 |
|------|---------|--------|------|
| Task 문서 시스템 도입 | AIR-0101 | 2026-06-29 | WORK_INDEX.md, worknote/ 체계 |
| Longform 사용자 플로우 문서화 | AIR-0102 | 2026-06-29 | LONGFORM_USER_FLOW.md |
| Plan 라우팅 분리 | AIR-0103 | 2026-06-29 | longform/music 라우트 분리 |
| Longform 프로덕션 파이프라인 감사 | AIR-0106 | 2026-06-29 | 전체 파이프라인 현황 파악 |
| Bulk 미디어 임포트 검증 | AIR-0107 | 2026-06-29 | 중복/누락 보호, Gemini fallback |
| Scene Asset 리뷰 | AIR-0108 | 2026-06-30 | 이미지/비디오 상태, 순서, 교체 컨트롤 |
| 2x2 Crop → Scene 연동 | AIR-0109 | 2026-06-30 | Crop 출력을 Scene 슬롯에 직접 연결 |

## 🔄 진행 중인 작업

- **AIR-0110**: Longform Worker 상태 계약 정규화, payout/출금 정리, 언어 전환 최적화

## 📅 단기 우선순위

1. 언어 전환 병목 제거 (worker-facing 페이지)
2. Payout/출금 UX 단순화 (Binance ID 중심)
3. 베트남어/태국어 worker UX 개선
4. 프로젝트 모드 인식 라우팅 안정화
5. Admin 대시보드 로딩/폴링 부하 감소

## 🛠 기술 스택

| 영역 | 기술 |
|------|------|
| **Backend** | Python 3, FastAPI, SQLite, Jinja2 Templates |
| **Admin** | Next.js 14+, TypeScript, Tailwind CSS, Supabase |
| **AI** | Gemini API, Claude API, ElevenLabs TTS |
| **Media** | MoviePy (video compositing), Replicate (image gen) |
| **DB** | SQLite (local), Supabase PostgreSQL (admin/production) |
| **Storage** | Local filesystem, Google Drive |
| **Infra** | Local desktop-first, multiprocessing |

## 🏗 프로젝트 구조

```
에어스튜디오/LongformGenerator/
├── AI_CTO.md               # 운영 규칙
├── PROJECT_STATUS.md        # 본 파일
├── NEXT_TASK.md             # 현재 태스크 포인터
├── CHANGELOG_AI.md          # 변경 이력
├── README.md                # 프로젝트 소개
│
├── main.py                  # FastAPI 메인 서버
├── database.py              # DB 접근 계층
├── config.py                # 설정 관리
│
├── app/                     # BFF 라우터
│   └── routers/              # 페이지/API 라우터
├── services/                # 비즈니스 로직 / 외부 API
├── templates/               # Jinja2 HTML 템플릿
├── static/                  # 정적 파일
├── output/                  # 생성된 미디어 파일
├── project_status/          # 프로젝트 상태 문서군
├── worknote/                # 작업 노트 (AIR-xxxx)
├── docs/                    # 기술 문서
├── auth-web/                # Next.js Admin 앱
│
├── .agent/                  # Claude Code 작업트리
├── .claude/                 # Claude Code 설정
├── .github/                 # GitHub Actions CI
└── venv/                    # Python 가상환경
```

## ✅ Product Mode 현황

| Mode | 우선순위 | 상태 |
|------|---------|------|
| **Longform** | P0 | 🚧 적극 개발 중 |
| Longform Music | P3 | 구조 보존, 개발 보류 |
| General Shorts | P3 | 구조 보존, 개발 보류 |
| Shorts Commerce | P3 | 구조 보존, 개발 보류 |

## ⚠️ 주요 리스크

- Gemini spend-cap 소진 → 번역 실패 반복, 노이즈 로그
- Worker 언어 전환 시 전체 페이지 리로드 + 추천 번역 중복 발생
- Wallet-address 기반 출금 UX가 실제 운영 정책과 불일치
- Scene 에셋 readiness가 UI 규칙에 의존, backend canonical status 부재
- 일부 레거시 파일에 mojibake (깨진 인코딩) 존재
