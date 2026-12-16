---
name: no-comments
description: 지정한 파일(없으면 base 브랜치 대비 diff)의 코드 주석을 comment-reviewer 판정으로 지우고, 주석이 감추던 결함은 바로 고친다.
disable-model-invocation: true
---

# No comments

> 출처는 Cursor pstack 의 no-comments 다 — 고정 위치 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/no-comments/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`).
>
> **원문과 다르게 한 것** — ① 리뷰어 `comment-reviewer` 는 읽기 전용이고 주석 삭제는 이 세션이 검수 뒤에 한다 ② 원문의 `/architect` 스케치 대신 설계를 보고에 싣고 바로 고친다 — 승인은 원문처럼 제약 인코딩만 받는다 ③ 직접 호출은 커밋하지 않는다 — diff 모드는 사용자의 미커밋 변경 위에서 돌아, 커밋하면 그 변경이 함께 들어간다 ④ 남길 주석의 기준은 `../implement/references/code-style.md`「주석」 하나다 ⑤ 편집 전 빌드·테스트 기준선을 둔다 ⑥ 원문 *"Unattended and eval require caller pre-approval."* 의 사전 승인 경로를 두지 않는다 — 이 스킬은 사용자의 직접 호출로만 돌고(2026-12-15 회차 끝 자동 모드 삭제), 응답할 수 없는 실행에서는 인코딩을 건너뛴다(7번).
> **들이지 않은 파일** — 없다(원문 폴더는 SKILL.md 하나). 리뷰어는 `../../agents/comment-reviewer.md` 로 번안했다.

사용자가 `/karina:no-comments [경로…]` 로 부를 때만 돈다. implement 가 고치는 hunk 의 주석 정리(`code-style.md`「주석」)를 대신하지 않는다 — 그것은 매 수정마다 돌고, 이 스킬은 사용자가 정한 범위를 따로 정리한다.

## 진행

1. **범위를 정한다**
   - **인자 경로가 있으면** 그 파일 전체다(폴더면 그 아래 추적·untracked 파일).
   - **없으면 diff 다** — base 는 `../implement/references/push-flow.md`「기본 브랜치 push」 의 기본 브랜치 판정 사슬로 정한 로컬 브랜치다 — 사슬 끝이 「기본 브랜치 미정」이면 짐작하지 않고 「범위 결정 불가 — 기본 브랜치 미정」을 보고하고 끝낸다. 기준점은 `git merge-base <base> HEAD` 이고, 범위는 `git diff <merge-base>`(작업 트리 포함)의 hunk 에 `git -c core.quotepath=off ls-files --others --exclude-standard` 가 내는 새 파일 전체를(옵션이 없으면 한글 경로가 따옴표·8진수로 나와 그 파일을 열지 못한다) 더한 것이다. base 끝과 비교하지 않는다 — 분기 뒤 base 에 쌓인 남의 커밋이 역방향 hunk 로 섞인다.
   - **판정 대상이 아닌 주석(문서 파일의 HTML 주석 등)은 `code-style.md`「주석」 이 정한다.**
   - diff 는 스크래치 파일에 저장해 리뷰어에게 경로로 넘긴다. **범위가 비면 「정리할 범위 없음」을 보고하고 끝낸다.**
2. **기준선을 남긴다** — 그 레포 `AGENTS.md` 의 빌드·테스트를 편집 전에 한 번 돌려 실패 목록을 적어 둔다. 명령이 없으면 8번이 「미검증」이다. 기준선 없이 편집하면 원래 있던 실패가 이 스킬 탓으로 잡혀 맞는 편집까지 되돌리게 된다.
3. **`comment-reviewer` 를 이름으로 1회 부른다 — 호출 전후 작업 트리 확인은 `../READONLY-SUBAGENTS.md`「호출 전후 확인」 대로다** — 입력은 범위 종류 · 파일 목록 또는 diff 파일 경로 · 레포 루트 · `code-style.md` 의 절대 경로(이 SKILL.md 폴더 기준 `../implement/references/code-style.md`) · 플러그인 루트(`../READONLY-SUBAGENTS.md`「플러그인 루트」)다.
4. **Defer to Comment Sicko's fresh perspective.** — 리뷰어 `comment-reviewer` 의 판정을 따르고, 거부는 아래 증거가 있을 때만 한다. 주석을 쓴 세션이 검수에서 삭제를 뒤집으면 쓰지 않은 쪽에 판정을 맡긴 이유가 사라진다.
   - **Reject application-code edits, scope escapes, exception-protected deletions, misstated `MUST KILL` reasons, and flags that treat kept intentional code as guilty.** — 근거가 `hunk 밖 doc 대조` 인 `유지` 행은 hunk 밖이어도 범위 밖이 아니다. 예외의 기준은 `code-style.md`「주석」 이고, 근거가 사실과 다른 `불일치:` 도 거부한다.
   - **Restore deletions only with exact exceptions and scoped proof.** — 증거는 셋 중 하나다: `code-style.md`「주석」 의 예외·보존 대상 항목 이름과 그 주석이 그 조건을 채우는 이유 · 규약 파일 `경로:줄` · 반증 명령 출력. 다른 주석에 기댄 근거는 받지 않는다(`code-style.md`「주석」 의 관례·일관성 줄) — 그 다른 주석의 `유지` 도 같은 기준으로 다시 잰다.
   - **If a kill is ambiguous, do not restore.** *"Reshape flags on our-code surprises stay actionable. Do not restore those comments."* — 우리 코드의 놀라운 동작을 짚은 `MUST KILL` 은 근거 문구가 틀려도 고칠 대상으로 남긴다.
   - **A keep survives only with proof it is about something we cannot change.** — 범주는 `code-style.md`「주석」 의 예외 다섯·보존 대상·규약 요구다. **Before accepting thin `IMPORTANT` or `do not remove` kills or keeps, trace their symbol or run `/why` on it.** — `/why` 대신 `git log -S` 와 그 커밋의 PR(`../../agents/comment-reviewer.md` 할 일 4번)로 확인한다. **If a keep is refuted or still ambiguous, delete it.** 근거가 `hunk 밖 doc 대조` 인 행도 hunk 밖이어도 같은 범주로 받고, 그 행은 지우지 않는다.
   - **Audit missed scoped lint and TypeScript suppressions. Correctness or safety suppressions stay actionable `MUST KILL`s.** — `noqa` 등 다른 언어의 억제 주석도 같다.
   - **Revert and rerun one rejected report with the failure named. Reject a second, report it open, and fail `/no-comments`.** — 거부 행마다 `거부 — <#> — <근거>` 줄을 붙여 리뷰어를 1회 다시 부르고, 두 번째 표에도 거부가 남는 행은 보고에 「주석 정리 실패」 로 적는다. 실패로 적지 않으면 세션이 판정을 뒤집은 사실이 보고에서 보이지 않는다.
5. **주석을 지운다** — 받은 `삭제`·`MUST KILL`·`제약` 행의 주석을 Edit 로 지운다(부분 편집). 파일 전체를 다시 쓰지 않는다. 근거에 `불일치:` 가 붙은 `유지` 행은 지우지 않고 코드에 맞게 고친다.
6. **Fix trivial accepted flags directly by deleting a dead path, dropping a parameter, or using the real API.** — **수정과 그 호출부가 모두 범위 안 파일일 때만이다** — 하나라도 범위 밖으로 번지면 7번으로 넘긴다.
7. **남은 `MUST KILL` 은 설계를 보고에 싣고 바로 고친다 — 승인은 `제약` 의 인코딩만 받는다**
   - 고치기 전에 항목마다 무엇을 바꾸는가 · 고칠 파일을 적어 둔다 — 9번 보고에 그대로 싣는다.
   - **Implement the smallest root-cause fix in scope. Remove every named workaround. If the root cause is out of scope, land the smallest in-scope fix and report the rest open. … Never bolt on symptom guards.** — 증상 가드는 조건 하나 더 거는 방어 코드다.
   - **Offer the cheapest in-scope type, runtime, test, or CI lint. Wait for interactive approval.** — `제약` 항목마다 후보를 한 화면에 보이고, 사용자가 고른 것만 인코딩한다. **If approved, encode then delete. Otherwise delete, report the constraint open, and sketch out-of-scope work.** — 고르지 않은 `제약` 은 「강제되지 않는 제약」으로 보고하고, 그 제약을 강제하려면 범위 밖에서 무엇을 바꿔야 하는지 한 줄로 적는다.
   - 사용자가 응답할 수 없는 실행(루프·예약)이면 인코딩만 건너뛰고 `제약` 은 전부 「강제되지 않는 제약」이다.
8. **빌드·테스트를 다시 돌린다** — 2번 기준선에 없던 실패만 이 스킬의 편집 탓으로 본다. 원인 편집을 Edit 로 되돌리고 그 항목을 열린 항목으로 옮긴다. **`git checkout`·`git restore` 는 쓰지 않는다** — diff 모드에서는 사용자의 미커밋 변경까지 지운다. 기준선부터 있던 실패는 그대로 보고한다.
9. **보고한다**
   - 범위 · 지운 주석 수 · 고친 `불일치` 주석 수 · 리뷰어 재실행 여부 · 거부한 행과 근거(두 번째 거부가 있으면 「주석 정리 실패」) · 바로 고친 것 · 7번 설계와 고친 것 · 제시한 인코딩(encoding offers) · 승인받은 인코딩 · 열린 항목(거부 2회 · 범위 밖 원인 · 고르지 않은 항목 · 강제되지 않는 제약과 범위 밖 스케치) · 2번·8번 검증 출력 중 판정에 쓴 줄.
   - **지운 주석의 이유** — 리뷰어 `이력` 칸이 `없음` 인 행의 이유를 커밋 본문에 붙여 쓸 수 있는 문단으로 싣는다. 이력에 있는 이유는 옮기지 않는다 — 커밋 이력에서 되찾을 수 있다.

## 하지 않는 것

- **직접 호출은 커밋·push 하지 않는다** — 커밋은 사용자가 위 문단과 함께 한다.
- **범위 밖 파일을 고치지 않는다** — 범위는 1번이 정한 파일과 hunk 다. 근거가 `hunk 밖 doc 대조` 인 행의 불일치 수정은 hunk 밖이어도 범위 안이다.
- **implement 의 「hunk 밖의 주석은 건드리지 않는다」 를 바꾸지 않는다** — 그 규칙은 implement·디버깅이 코드를 고칠 때의 범위이고, 이 스킬의 범위는 사용자가 인자로 정한다.
