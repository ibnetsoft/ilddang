# NEXT_TASK.md — AIR Studio

> 이 파일은 루트 레벨 태스크 포인터입니다. 상세 내용은 `project_status/NEXT_TASK.md`를 참조하세요.

## 현재 태스크

**`AIR-0110`** — Longform Worker 상태 계약 정규화 및 마무리 작업

### 상세 태스크 목록
1. Worker 상태 계약 정규화 (claim → export까지 canonical project status)
2. Payout/출금 UX 단순화 (Binance ID 기반으로 통일)
3. 언어 전환 병목 제거 (번역 캐싱, 불필요한 full reload 제거)
4. 베트남어/태국어 Worker UX 정리 (t() 정규화, mojibake 제거)
5. Admin 대시보드 로딩 부하 감소
6. Browser-verify 2x2 grid → Scene import 전체 플로우

### 다음 체크포인트
- Browser-verify 2x2 grid importing into four empty Scene slots
- Refresh `/image-gen` and confirm Scene order and persistence
- Verify scene asset replacement and video matching
- Decide whether image-only Scenes satisfy readiness
- Persist canonical backend `assets_ready`
- Add manual assignment for stored unmatched assets
- Measure practical mixed-video batch limits

---

📖 자세한 내용: `project_status/NEXT_TASK.md`
📋 작업 이력: `project_status/WORK_INDEX.md`
📌 최근 변경: `project_status/LATEST.md`
