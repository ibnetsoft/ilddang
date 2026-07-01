# AI Factory Bridge — 운영 문서 (초안)

> **주의:** 이 문서는 AIR Studio 리뷰어 세션에서 관측한 사실 기반으로 작성되었습니다.
> Bridge 자체 소스코드에 대한 접근 권한이 없어 `[FIXME]`로 표시된 항목은 Bridge 개발자가 보완해야 합니다.

---

## 1. 개요

AI Factory Bridge는 AIR Studio 코드 리뷰 파이프라인의 오케스트레이터입니다.

```
AI Factory Bridge ──(Discord)──▶ OpenClaw Gateway ──▶ agent:reviewer:main 세션
                                        │
                                        ▼
                              AIR Studio 워크스페이스
                              (C:\Projects\에어스튜디오\LongformGenerator)
```

### 역할 분담

| 역할 | 구성요소 | 책임 |
|------|----------|------|
| 오케스트레이터 | AI Factory Bridge | 작업 분배, 페이로드 생성, 결과 수집, 재시도 |
| 코드 작성 | DeepSeek (또는 다른 워커 에이전트) | 코드 수정/구현 |
| 코드 리뷰 | `agent:reviewer:main` (이 세션) | PASS/FAIL 판정, 수정 항목 번호 목록 |
| 채널 | Discord | 메시지 라우팅 |

---

## 2. 설치

### 2.1 전제 조건

- OpenClaw >= 2026.6.10
- Node.js >= v24.5.0
- Windows 10/11 (x64) — 현재 호스트: `DESKTOP-BH2OTOC`
- Git

### 2.2 OpenClaw 설치

```bash
npm install -g openclaw
```

### 2.3 에이전트 설정

워크스페이스 루트에 다음 파일이 필요합니다:

```
AGENTS.md          # 에이전트 동작 규칙
SOUL.md            # 페르소나/톤
USER.md            # 사용자 정보
TOOLS.md           # 로컬 도구 노트
IDENTITY.md        # 에이전트 ID
HEARTBEAT.md       # 하트비트 체크리스트 (비어있으면 스킵)
```

### 2.4 Bridge 설치

```
[FIXME] Bridge 리포지토리 URL
[FIXME] 설치 명령어 (npm install / pip install / docker 등)
[FIXME] 환경변수 (.env) 설정 항목
```

---

## 3. 실행

### 3.1 OpenClaw Gateway 시작

```bash
cd C:\Projects\에어스튜디오\LongformGenerator
openclaw gateway start
```

상태 확인:

```bash
openclaw gateway status
```

### 3.2 Bridge 시작

```bash
[FIXME] Bridge 시작 명령어
[FIXME] 필수 환경변수 (DISCORD_BOT_TOKEN, OPENCLAW_API_KEY 등)
```

### 3.3 리뷰어 세션 확인

```bash
openclaw status
```

- `agent:reviewer:main` 세션이 활성 상태여야 함
- Discord 채널 바인딩 확인

---

## 4. GLM 설정

현재 리뷰어 세션은 **zai/glm-5.1** 모델을 사용합니다.

### 4.1 모델 전환

OpenClaw 세션에서:

```
/model zai/glm-5.1
```

또는 세션 상태 API로:

```bash
openclaw session set-model --session agent:reviewer:main --model zai/glm-5.1
```

### 4.2 API 키 설정

모델 `zai/glm-5.1`은 환경변수 `ZAI_API_KEY`를 사용합니다:

```bash
# .env 또는 시스템 환경변수
ZAI_API_KEY=[FIXME: GLM API 키 발급 방법]
```

### 4.3 모델 확인

```
/status
```

출력 예:

```
🧠 Model: zai/glm-5.1 · 🔑 api-key (env: ZAI_API_KEY)
```

### 4.4 대체 모델

| 모델 | 용도 | 환경변수 |
|------|------|----------|
| `zai/glm-5.1` | 기본 리뷰 | `ZAI_API_KEY` |
| `[FIXME]` | DeepSeek 작성 에이전트 | `[FIXME]` |
| `[FIXME]` | Fallback | `[FIXME]` |

---

## 5. Discord 테스트 순서

### 5.1 사전 준거

1. OpenClaw Gateway 실행 중
2. Discord 봇 연결됨
3. `agent:reviewer:main` 세션 활성
4. 워크스페이스 접근 가능 (git status 정상)

### 5.2 테스트 단계

| # | 테스트 | 메시지 예시 | 기대 응답 |
|---|--------|------------|-----------|
| 1 | **Smoke test** | `REVIEW_REQUEST smoke test from AI Factory Bridge` | `확인했습니다. … 연결 정상 동작 중입니다.` |
| 2 | **E2E integration** | `REVIEW_REQUEST E2E integration test from AI Factory Bridge` | `E2E 통합 테스트 수신 확인.` |
| 3 | **Channel routing** | `REVIEW_REQUEST E2E via channel routing` | `E2E 채널 라우팅 테스트 수신 확인` |
| 4 | **Direct delivery** | `REVIEW_REQUEST E2E direct delivery test` | `E2E direct delivery 테스트 수신 확인` |
| 5 | **실제 리뷰 요청** | `REVIEW_REQUEST AIR-0001 변경사항을 검토하라. git diff 기준으로 …` | `PASS` 또는 `FAIL` + 수정 항목 |

### 5.3 알려진 문제

- **빈 본문 REVIEW_REQUEST** (13:02~15:42 KST 관측): Bridge에서 페이로드 본문이 누락된 채 `REVIEW_REQUEST` 헤더만 전송됨. 11회 연속 발생. 리뷰어는 본문 없는 요청을 무시/거부 처리함.
  - **원인 추정**: Bridge 메시지 빌더에서 본문 필드 누락, 템플릿 변수 미치환, 큐에서 헤더만 발송
  - **해결**: Bridge 측 페이로드 직렬화 로직 점검

---

## 6. 리뷰 요청 포맷

### 6.1 표준 포맷

```
REVIEW_REQUEST [티켓 ID] [검토 지시사항]
- 검토 대상 파일 목록
- 중점 검토 항목 (선택)
```

### 6.2 예시

```
REVIEW_REQUEST AIR-0001 변경사항을 검토하라.
git diff 기준으로 templates/workflow_nav.html, templates/pages/scene_split.html,
templates/pages/video_prompts.html, templates/pages/asset_upload.html,
app/routers/pages.py, templates/base.html 변경을 리뷰하라.
특히 보안, 기존 기능 영향, Jinja2 오류, 잘못된 API 호출,
클라이언트 API 키 노출 위험을 중점 검토하라.
```

### 6.3 리뷰 결과 포맷

```
PASS
```

또는

```
FAIL

DeepSeek가 수정해야 할 항목:

1. [항목 설명]
2. [항목 설명]
...
```

---

## 7. 현재 상태

| 항목 | 상태 |
|------|------|
| 브랜치 | `air-0109-scene-upload-pipeline` |
| AIR-0001 1차 리뷰 | FAIL (10개 항목) |
| AIR-0001 2차 리뷰 | FAIL (10개 항목, 일부 미해결) |
| 모델 | zai/glm-5.1 |
| 호스트 | DESKTOP-BH2OTOC |
| OpenClaw | 2026.6.10 |
| Node.js | v24.5.0 |

---

## 8. `[FIXME]` 보완 필요 항목

Bridge 개발자가 다음 항목을 보완해야 합니다:

1. Bridge 리포지토리 URL 및 설치 방법
2. Bridge 시작 명령어 및 필수 환경변수
3. GLM API 키 발급 방법
4. 대체 모델 목록 및 환경변수
5. Bridge 메시지 페이로드 스키마 (빈 본문 문제 디버깅용)
6. Bridge ↔ OpenClaw 인증 방식 (API 키 / 토큰)
7. Bridge 배포 절차 (Docker / systemd / PM2 등)
8. 모니터링 / 로깅 설정
