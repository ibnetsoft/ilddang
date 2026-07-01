# KNOWN_ISSUES

## Runtime

### 1. Gemini translation failures due to spend cap
- Symptom: terminal fills with Gemini API failures during translation attempts.
- Cause: Gemini project monthly spend cap is exceeded in current environment.
- Current handling: translation path now needs fallback-first behavior and log suppression where appropriate.
- Impact: slower UI response and noisy logs, but not necessarily full request failure.

### 2. Topic claim path previously used recommendation UUIDs
- Symptom: clicking a recommended topic card could return `Topic not found`.
- Cause: recommendation cache record ID and `topics_queue.id` were mixed.
- Current status: fixed at API level and verified with `TestClient`; browser-level redirect verification still remains.

### 3. Supabase PATCH success semantics
- Symptom: claim flow could fail with `Failed to claim topic` even though Supabase accepted the update.
- Cause: `PATCH` can return `204 No Content`, but the code only accepted `200`.
- Current status: fixed in `app/routers/user_topics.py`.

### 4. Mixed local worktree state
- Symptom: `git status` includes many unrelated tracked and untracked changes.
- Impact: staging/commit work must be tightly scoped to avoid bundling unrelated features.

### 5. Mojibake in comments/docs
- Symptom: some comments and markdown render with broken character encoding.
- Impact: code search and maintenance are noisier than they should be.
- Priority: medium; fix only when already touching the affected file.
