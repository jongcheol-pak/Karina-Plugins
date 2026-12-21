---
name: create-verification-skill
description: 앱을 사용자처럼 조작해 기능을 증명하는 프로젝트 검증 스킬(.claude/skills/verify-앱이름/)을 만들고 한 번 실제로 돌려 넘긴다.
disable-model-invocation: true
---

# Create a verification skill

> 출처는 Cursor pstack 의 create-verification-skill 이다 — 고정 위치 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/create-verification-skill/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`). 옮기며 생성 위치를 Claude Code 프로젝트 스킬로 바꾸고, Windows 데스크톱 조작·「변경 검증」 절·karina 등록 절차를 더했으며, 체크아웃이 빌드·실행되지 않으면 원문과 달리 고치지 않고 보고하고 멈춘다. 원문 문장은 영문 그대로 두고, karina 가 더하거나 바꾼 것만 한글로 쓴다.

실제 앱을 띄우고, 사용자가 쓰는 방식으로 기능을 조작하고, 증거를 남기는 절차를 대상 레포 전용 스킬 `.claude/skills/verify-<app>/` 로 만든다. **You write the generator's output for the next agent, not for a human: it will be read cold, mid-task, by an agent that has never seen the app.** — 그 에이전트는 `karina:implement`·`karina:karina-systematic-debugging` 의 화면 확인 전 조작이다(`AGENTS.md` 의 `Verify (앱 조작)` 줄로 찾는다).

## 1. 사용자가 아니라 레포를 조사한다

Answer these from the codebase and only ask the user what you cannot observe.

- **Surface:** what does a user actually touch? A web UI, a CLI/TUI, a desktop app, an API, a mobile app, a library? A repo can have several; pick the primary one and note the rest. — 데스크톱 앱에는 Windows 앱(WinUI·WPF·WinForms · gpui 처럼 접근성 트리가 없는 앱)이 든다. 주된 표면을 그리는 소스 파일(화면 코드 — 무엇이 그리는지 인용 근거와 함께)도 적어 둔다 — 5단계 3번의 `UI 경로` 후보가 여기서 나온다.
- **Run:** how does the app start locally? Prefer the repo's own documented dev command (package scripts, Makefile, README quickstart). Note ports, env vars, seed data, auth. — `dotnet run` 도 문서화된 명령이다. 환경변수는 이름만 적고 값은 적지 않는다.
- **Drive:** how can an agent interact with it programmatically? Existing harnesses first — Playwright/Cypress specs, expect scripts, PTY helpers, curl-able endpoints, a debug port. — FlaUI·WinAppDriver·Appium 테스트도 기존 하네스다. 없을 때만 직접 고르되, 고르기 전에 `references/drive-recipes.md` 의 함정과 Windows 데스크톱 방식을 읽는다.
- **Observe:** what evidence can be captured? Screenshots, terminal transcripts, response bodies, logs, exit codes, DB state. — 접근성 트리도 증거다.
- **Isolate:** can two instances run side by side (ports, data dirs, profiles)? If not, say so in the generated skill: refusing to double-drive a shared instance beats corrupting the user's session. — 격리할 수 없으면 `references/drive-recipes.md`「격리 불가 앱 (단일 인스턴스 · 공유 데이터 폴더 · 같은 이름의 실사용 판)」 을 따른다.

**체크아웃이 그대로 빌드·실행되지 않으면 무엇이 왜 안 되는지 정확히 보고하고 멈춘다** — 깨진 기반 위에 쓴 스킬은 틀린 단계를 가르치고, 제품 코드를 고치는 것은 이 스킬의 일이 아니라 `karina:plan` 이다(하니스의 `guard-write` 도 plan 없는 제품 코드 쓰기를 막는다). 실행과 무관한 자산 하나가 없어 시작이 막히는 경우(서비스가 쓰지 않는 정적 폴더·샘플 설정)만, 그 자산을 `.claude/skills/verify-<app>/` 안에 검증용 발판으로 만들고 Cleanup 이 지우게 한다.

## 2. 스킬을 만든다

`.claude/skills/verify-<app>/SKILL.md` 를 쓴다. *"YAML frontmatter (`name: verify-<app>` and a `description` that names the app, the surface, and when to reach for it — without frontmatter the skill never registers)"* · 아래 절은 모두 1단계에서 찾은 것으로 채운다 — **each grounded in what the interview actually found (no placeholders left).**

- **Launch:** the exact command that starts the app for verification, and how to tell it's ready (a log line, a prompt). — 기대 창의 출현도 준비 판정이다. 데이터 폴더를 격리할 수 있으면 빈 데이터 폴더에서 마이그레이션·시드까지 거쳐 쓸 수 있는 상태에 닿아야 한다(못 하면 1단계 Isolate 의 격리 불가 앱 규칙). *"Ready means usable, not just that a process answers. A database health check can pass while its init scripts are still running. Include teardown. For a short-lived CLI or TUI there is no server to keep alive: launch means build the binary (or install deps) once, then start each drive in its own isolated PTY or tmux session."* **레포 루트를 인자로 받아 다른 worktree 에서도 돌게 쓴다** — 병렬 체인 워커가 자기 worktree 에서 같은 Launch 로 돌린다.
- **Doctor:** one read-only check that answers "is this instance worth driving?" — process up, right version/build, port owned by us, auth valid. An agent runs this first whenever anything looks off. — 기대한 빌드인가는 셋으로 잰다(`build-matches-head` 떠 있는 빌드가 HEAD 인가 · `tree-unchanged-since-launch` Launch 뒤 작업 트리가 바뀌지 않았나 — Launch 가 미커밋 파일 목록을 실행 기록에 남긴다 · `exe-not-rebuilt-since-launch` 그 뒤 누가 다시 빌드하지 않았나 — 다른 세션이 같은 체크아웃·산출물 폴더를 빌드한다 · 거짓이면 Cleanup 뒤 다시 Launch). 조작 도구(CLI)를 지금 쓸 수 있는가도 본다.
- **Drive:** the harness recipe with real selectors/commands from this repo, not examples. Prefer stable handles (ARIA labels, data attributes, prompt strings, route paths) over coordinates and tab order. — AutomationId 도 안정된 손잡이다. 실행마다 바뀌는 요소 번호는 적지 않고 그 요소의 이름·역할을 적는다. 접근성 트리가 없는 창은 좌표가 유일한 손잡이다 — 좌표값 대신 스크린샷에서 자리를 찾는 기준을 적는다. 조작 도구의 옵션을 틀려 실패한 것(없는 옵션·다른 출력 위치)은 실측 날짜와 함께 Drive 절 「자주 틀리는 옵션」 목록에 모은다 — 생성 때 빈 목록을 지어 두지 않는다.
- **Evidence:** what to capture for a proof and where it goes. — 증거는 **레포 밖** 보관 루트 `%LOCALAPPDATA%\karina-plugin\verify\<app>\<실행 id>\`(`../TEMP-FILES.md`)에 둔다 — 레포 안에 쓰면 증거가 미커밋 변경으로 남아 push 전 확인의 clean 판정을 깬다. `%TEMP%` 아래는 OS 임시 파일 정리가 기한 전에 지운다. 기한이 지난 실행 폴더는 세션 시작 정리가 지우므로 스킬이 앞 실행 증거를 지우지 않는다. Launch 는 이미 Launch 기록(실행 상태 파일)이 있는 실행 폴더를 다시 쓰지 않고 오류로 끝낸다 — 짧은 실행 id 를 다시 쓰면 다른 실행 증거가 한 폴더에 섞이고 같은 이름 파일이 덮인다. State the proof standards:
  - exercise the real user path, not internal setters or test-only endpoints
  - 증거 파일 이름은 `NN-` 순번으로 시작해 조작 순서가 보이게 한다
  - 촬영은 앱 창 단위로 하고, 통과 조건이 영역을 정했을 때만 그 영역으로 자른다 — 전체 화면은 찍지 않는다(판정하는 에이전트가 이미지를 열 때 크기가 곧 토큰이다)
  - capture the action and the resulting state, not just the final screen
  - verify side effects (files written, rows inserted, messages sent) alongside what's visible
  - mocks only where a production boundary already isolates the external system
  - When the safe path is a dry-run or test mode, verify what it actually skips by observing (files, network, git refs) rather than trusting its name: some dry-runs still touch the network or open a browser.
- **Cleanup:** how to tear down instances the run created. **Never kill by process name; kill what you started.** — 시작한 것은 PID 로 가린다. 앱이 띄운 자식 프로세스(데몬 등 — 앱을 끝내도 남는다)는 부모 PID 가 이번 앱이고 Launch 전 목록에 없을 때만 내린다 — 다른 인스턴스도 같은 이름의 자식을 띄운다. 임시 폴더 삭제가 「사용 중」으로 실패하면 짧게 다시 시도한다. **Cleanup removes instances and scratch state, never the evidence: proof artifacts survive the teardown, in a location the skill names.**
- **Helpers:** any script the skill ships is executable and its invocation is shown in the skill body. A helper the reader has to reverse-engineer is not a helper. **헬퍼는 `helpers/` 아래에 둔다 — `.claude/` 아래 `scripts/*.ps1` 은 karina 하니스의 `guard-harness` hook 이 hook 스크립트 개조로 보고 막는다.** PowerShell 헬퍼는 UTF-8 BOM 으로 저장한다(Windows PowerShell 5.1 한글). **같은 조작을 일회용 스크립트로 두 번째 쓰게 되면 그 조작을 인자로 받는 작은 제어 CLI 로 `helpers/` 에 올리고 스킬이 그것을 부르게 한다** — 실행마다 같은 결과가 나고 토큰이 덜 든다. **그 CLI 는 일을 실제로 하는 소수의 조합 가능한 명령으로 짓고, 파괴적 명령에는 `--dry-run` 을 두고, 하위 명령은 필요한 만큼만 펼쳐 보이게 나누고, 오류는 무엇을 하면 되는지 말하고, `--help` 에 인자·예시·출력 형식을 적고, 결과를 JSON 같은 기계가 읽는 형식으로 낸다. 스크린샷 한 장은 촬영 헬퍼 호출 한 번이다 — 조작 단계 묶음 → 촬영 → (기준선이 주어지면) 이미지 비교 → JSON 한 줄(이름·경로·크기·단계 결과·비교 첫 줄)을 한 호출이 낸다** — 조작·촬영·비교를 따로 부르면 스크린샷 한 장에 2~3턴이 들고(Windows-Karina 세션 실측 — 촬영 120회·이미지 Read 127회), 턴마다 호출자 컨텍스트를 다시 읽는다. 또 얇은 명령이 많으면 순서를 헤매고, 사람용 문장 출력은 판정을 틀리게 파싱한다(pstack guide 06 *"ask for a small control CLI that the skill calls instead"* · *"A CLI that agents use well has these traits"* — `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/docs/guide/06-verify-and-ship.md`).
- **변경 검증** — 코드 변경 하나를 증명할 때의 절차: 계획 `**화면**` 줄이 입력으로 오면 그 시나리오만 그대로 조작해 스크린샷을 Evidence 위치에 그 이름으로 남기고, 판정 전에 그 스크린샷을 Read 로 열어 통과 조건과 대조해 판정한다(한 스크린샷은 판정 때 한 번만 Read 한다 — 연 이미지는 컨텍스트에 남는다). 「입력 없음」 경로는 바뀐 파일이 닿는 기능을 `features/README.md` 색인의 `닿는 코드` 열로 고르고, 고른 기능 파일의 **모든 진입 경로**를 조작한다. 편한 진입 경로 하나만 조작한 증명은 지도가 다른 경로를 적었으면 불완전하다. 바뀐 파일이 화면을 그리지 않을 때만 어느 기능에도 닿지 않는다는 사실과 근거를 적는다 — 화면을 그리는데 색인에 없으면 지도 공백이라 그 기능 파일을 더해 조작한다. `karina:implement` 는 `**화면**` 줄이 있는 task 에서만 이 절의 그 줄 입력 경로를 쓴다(입력 없음 경로는 사용자가 직접 부를 때다).

Windows 데스크톱·격리 불가 앱의 Launch·Drive·Evidence·Cleanup 방식과 웹·CLI·HTTP 의 함정은 `references/drive-recipes.md` 다.

## 3. 기능 지도를 시드한다

`.claude/skills/verify-<app>/features/README.md` 와, 찾을 수 있는 사용자 기능마다 파일 하나를 만든다(라우트·명령·메뉴·문서에서 주요 기능 3~5개로 시작한다). 형태는 `references/feature-map-example/` 를 따른다 — README 색인 하나와 기능마다 파일 하나다.

- **Each file answers, from the user's point of view: what the feature is, how to reach it, how to drive it with the harness, and what observable end state proves it works.** — *"The four H2s are `Sub-features`, `How to get to it (user POV)`, `Driving it with <harness>`, and `Gotchas`."*
- **색인은 기능마다 그 기능을 그리거나 움직이는 소스 경로(폴더·글롭)를 「닿는 코드」 열에 적는다** — 「입력 없음」 변경 검증이 바뀐 파일로 기능을 고르는 근거이고, 없으면 기능을 짐작으로 고른다. 소스 경로는 이 열에만 둔다.
- **If the seed data lacks a precondition that a journey needs, the journey reports a failure and the reason goes in that feature's `Gotchas`. Never weaken the journey to make it pass.**
- **The map is the repo's maintained verification source; a proof that drives one convenient entry point is incomplete when the map lists others.**

## 4. 넘기기 전에 생성한 스킬을 증명한다

**Run its own instructions end to end once: launch, doctor, drive ONE mapped feature (one is enough; the map exists so later runs can cover the rest), capture evidence, clean up.**

- **After cleanup, confirm the evidence still exists at the named location — a cleanup that eats the proof fails this step.**
- **Fix what fails, and run the generated cleanup after every failed iteration too, so broken attempts don't strand processes and ports.**
- **A generated skill that was never executed is a draft, not a deliverable.** — 증명에 끝내 실패하면 SKILL.md 본문 첫 줄에 `> 초안 — 실행 증명 실패: <어느 단계에서 무엇이>` 를 남기고 5단계의 등록을 하지 않는다.
- **If you proved it in a stand-in for the real target (a container in place of a fresh VM, a local stack in place of a remote one), list every setup step the stand-in did that the target will not.** — *"Those steps stay unverified until a run on the real target covers them."*

## 5. 등록하고 유지 루프를 안내한다

증명에 성공했을 때만 한다. 순서가 정해져 있다.

1. **추적되는 경로인지 본다** — `git check-ignore -q .claude/skills/verify-<app>/SKILL.md` 의 종료 코드가 **1** 이어야 한다(0 이면 무시되는 경로다). 무시되는 경로면 `git check-ignore -v` 출력(어느 ignore 파일의 몇째 줄인지)을 보이고 사용자에게 둘 중 하나를 고르게 한다 — 고르지 않으면 등록하지 않고 보고한다. 병렬 체인 워커의 worktree 같은 다른 체크아웃은 추적되지 않은 스킬을 보지 못한다(전역 `core.excludesfile` 이 `.claude/` 를 무시하는 PC 가 흔하다).
   - **(권장) 레포 `.gitignore` 에 부정 사슬을 더한다** — 사슬이 없으면 다섯 줄 `!.claude/` · `.claude/*` · `!.claude/skills/` · `.claude/skills/*` · `!.claude/skills/verify-<app>/` 이다. **사슬이 이미 있으면(앞서 `formal-<영역>` 등을 등록한 레포) `!.claude/skills/verify-<app>/` 한 줄만 더한다** — gitignore 는 마지막에 맞는 줄이 이겨, 다섯 줄을 다시 붙이면 뒤의 `.claude/skills/*` 가 앞서 풀어 둔 폴더를 다시 막는다. git 은 제외된 부모 폴더 아래 파일을 되살리지 못해 `!.claude/skills/verify-<app>/` 한 줄로는 풀리지 않는다. 이후 `add` 는 그대로 통하고, 4번 커밋 경로에 `.gitignore` 를 더한다.
   - **`git add -f -- .claude/skills/verify-<app>`** — 폴더 전체를 지정한다. 이 경로를 고르면 4번과 유지 스킬의 `add` 에도 `-f` 가 필요하다 — 없으면 `The following paths are ignored` 로 실패한다.
   - 고른 수단을 적용한 뒤 이 1번을 다시 돌려 종료 코드 1 을 확인한다(2026-10-18 전역 ignore 를 둔 임시 레포 실측: 부정 사슬 rc 0→1·이후 add rc 0 · `add -f` 뒤 일반 add rc 1·`add -f` rc 0).
2. **`AGENTS.md` 에 이번과 무관한 미커밋 변경이 없는지 먼저 본다** — `git status --porcelain -- AGENTS.md` 가 비어 있지 않으면 등록하지 않고 보고한다. 아래 커밋이 그 파일의 다른 변경까지 담기 때문이다. 그 미커밋 변경이 지운 등록 줄은 `../maintain-verification-skill/SKILL.md`「진행」 7번 머리의 `removed` 블록으로 재서 보고에 싣는다 — 등록 줄이 말없이 사라진 것을 사용자가 보게 한다.
3. **`karina:record-project-fact` 로 `AGENTS.md` 의 `Verify (앱 조작)` 줄에 `.claude/skills/verify-<app>/` 를 적는다** — `AGENTS.md` 쓰기의 정본은 그 스킬이고, 그 스킬이 바꿀 내용을 보이고, 이 줄과 같으면 다시 묻지 않는다(그 스킬 Step 3 의 「호출한 스킬이 지정한 줄」 면제). **같은 호출에서 `UI 경로` 줄도 적는다 — 후보는 둘이고 후보마다 출처를 붙여 보인다: 1순위 `(진입점)` 은 화면을 그리는 파일이 든 폴더(폴더 + `/*` · 생성 때는 1단계 Surface 에 적은 화면 파일, 유지 때는 `/karina:maintain-verification-skill` 2번이 돌려준 「화면 파일」), 2순위 `(확장자)` 는 `git -c core.quotepath=off ls-files`(기본값은 한글 경로를 따옴표·8진수로 내 확장자 대조가 빠진다)에서 `.xaml .axaml .razor .tsx .jsx .vue .svelte .html .css .scss` 파일이 든 폴더다. `(진입점)` 에 없이 `(확장자)` 에만 걸린 폴더는 「화면 코드인지 확인」 을 붙인다. 그 스킬이 바꿀 내용을 보이는 단계에서 사용자가 고르거나 고친 값만 쓴다. 후보가 없으면 사용자에게 화면 파일 패턴을 직접 묻는다 — 화면이 없는 표면(CLI·API)이면 값을 `[화면 없음 — <사유>]` 로 적고, 답이 없으면 줄을 쓰지 않고 보고에 「UI 경로 미기록 — 다음 계획이 `ui-path-missing` 으로 막힌다」 를 싣는다** — 확장자만 보면 화면을 코드로 그리는 앱(Rust·Dart·Swift·Kotlin 등)은 후보가 없고 정적 자산 폴더만 후보가 된다. 이 줄이 있어야 계획 검사가 화면 줄 없는 UI 수정을 잡는다(`../AGENTS-BOUNDARY.md` 템플릿).
4. **생성 폴더와 `AGENTS.md` 를 함께 로컬 커밋한다** — `git add -- .claude/skills/verify-<app> AGENTS.md` 뒤 `git commit -m "설정: 검증 스킬 verify-<app> 생성" -- .claude/skills/verify-<app> AGENTS.md`. 새 폴더는 추적 전이라 `add` 없이 경로를 지정하면 `pathspec … did not match` 로 실패한다. 1번에서 부정 사슬을 골랐으면 `.gitignore` 를, `-f` 를 골랐으면 `add` 에 `-f` 를 더한다. 포인터만 커밋되고 대상이 빠지거나 그 반대면 push 할 head 에서 한쪽이 없다.
5. **앱이 바뀌면 `/karina:maintain-verification-skill` 로 지도를 다시 맞춘다고 안내한다** — *"Suggest a cadence only if they ask."*

## 보고

생성 폴더 경로 · 고른 Surface 와 조작 방식 · 지도에 넣은 기능 목록 · 증명한 기능과 증거 위치 · 증명 결과(성공 | 초안 — 실패 단계) · 등록 결과(줄을 쓴 커밋 | 건너뜀 — 사유) · 대역 환경에서 미검증으로 남은 단계. 문장은 `../WRITING.md` 를 따른다.
