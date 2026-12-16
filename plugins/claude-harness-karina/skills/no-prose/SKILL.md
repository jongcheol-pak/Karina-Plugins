---
name: no-prose
description: 에이전트가 읽는 산문(CLAUDE.md·AGENTS.md·규칙·스킬 문서)을 주장 단위로 감사해 코드로 옮길 수 있는 것은 옮기고 지운다.
argument-hint: "[경로…] [실험]"
disable-model-invocation: true
---

# No prose

> 출처는 Cursor pstack 의 no-prose 다 — 고정 위치 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/no-prose/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`).
>
> **원문과 다르게 한 것** — ① 대상 기본값을 Claude Code 가 읽는 파일로 바꿨다(원문의 `.cursor/**` 도 있으면 포함) ② 원문이 가리키는 `principle-encode-lessons-in-structure` 스킬의 요지를 2단계에 옮겨 담았다 ③ 테스트·lint 규칙 코드처럼 코드 파일이 필요한 강제 수단은 이 실행이 쓰지 않고 `karina:plan` 으로 잇는다 — plan 없는 레포의 코드 쓰기는 `guard-write` 가 막고, 그 hook 은 안전 임계라 바꾸지 않는다 ④ 3단계 실험은 호출에 `실험` 을 붙였을 때만 돌고, 절차는 `references/ablation.md` 로 내렸다 ⑤ 실험 채점의 「다른 회사 판정 모델」 대신 후보와 다른 Claude 모델의 블라인드 판정을 쓴다 ⑥ 직접 호출은 커밋하지 않는다 — 사용자의 미커밋 변경 위에서 돌아, 커밋하면 그 변경이 함께 들어간다(`karina:no-comments` 직접 호출과 같다) ⑦ 원문은 package scripts 를 되풀이하는 주장을 지우지만, `AGENTS.md`·`CLAUDE.md` 의 빌드·테스트·실행 명령 줄과 `../AGENTS-BOUNDARY.md` 가 정한 절은 되풀이여도 지우지 않는다 — `karina:implement` 와 글로벌 지침이 검증 명령을 그 줄에서 읽는다.
> **들이지 않은 파일** — 없다(원문 폴더는 SKILL.md 하나). 원문이 가리키는 `principle-encode-lessons-in-structure`(②)와 `poteto-mode` 의 eval playbook(`references/ablation.md` 에 번안)은 별도 스킬로 들이지 않았다.

사용자가 `/karina:no-prose [경로…] [실험]` 으로 부를 때만 돈다. Audit unstructured agent-facing text in scope, replace enforceable rules with executable code, types, lints, or tests, and keep only prose that proves its value under blinded ablation. 산문 규칙은 에이전트가 읽어야만 지켜지지만 검사는 어기는 순간 실패한다.

## 1. 목록을 만들고 주장마다 가른다

- **범위는 인자 경로다 — 없으면 레포 루트다.** 인자 중 `실험` 은 경로가 아니라 3단계를 켜는 표지다.
- **List every unstructured agent-facing file in scope** — `CLAUDE.md` · `AGENTS.md` · `.claude/rules/**` · `.claude/skills/**` · `skills/**` · `agents/*.md` · `docs/conventions.md` · 설계·명세 문서. `.cursor/rules/**` · `.cursor/skills/**` 가 있으면 함께 적는다.
- **For multi-file audits, record each file's byte size and total bytes before and after edits.**
- **Classify each individual claim, not just whole files, into restates code or types, mechanically enforceable, or irreducible judgment call.**
  - **restates code or types** — 코드·타입·`package.json` 스크립트·이미 있는 lint·컴파일러 검사가 이미 말하거나 막는 것.
  - **mechanically enforceable** — 타입·lint·테스트·런타임 검사로 기계가 판정할 수 있는 것.
  - **irreducible judgment call** — 사람이나 에이전트의 판단이 남아 기계로 가를 수 없는 것.

## 2. 강제를 먼저 하고 죽은 산문을 지운다

*"If the fix is structural, only use the structural fix. The instruction is the symptom."* *"If the lesson needs judgment and cannot be encoded, make the instruction more prominent and add an example of the failure mode."* (principle-encode-lessons-in-structure)

1. **Delete claims that restate code, types, package scripts, or rules an existing linter or compiler check already enforces — 단 `AGENTS.md`·`CLAUDE.md` 의 빌드·테스트·실행 명령 줄과 `../AGENTS-BOUNDARY.md` 가 `AGENTS.md` 에 두라고 정한 절(`## Build & Test`·검증 매핑 표·`## 데이터 접근`·`## 산출물·파일 관리`·`## Plan Location`)의 줄은 `package.json` 스크립트 같은 코드를 되풀이해도 지우지 않는다** — `karina:implement` 와 글로벌 지침이 검증 명령을 그 줄에서 읽어, 지우면 다음 작업이 명령을 추측하거나 사용자에게 다시 묻는다.
2. **Convert remaining mechanically enforceable claims in scope into types, typed APIs, lints whose error messages name the replacement, or tests. Verify each new check fails on a real violation, then delete the replaced prose completely. Never leave duplicate prose beside the check.**
   - **바로 쓰는 것** — lint 설정(`.json`·`.yml`·`.toml` 등 `guard-write` 허용 확장자)과 작은 변경.
   - **`karina:plan` 으로 잇는 것** — 테스트 코드·lint 규칙 코드처럼 코드 파일이 필요한 강제 수단. 그 목록(주장 · 강제 수단 · 고칠 파일)을 args 로 이 실행 안에서 Skill 도구로 `karina:plan` 을 부른다. 해당 산문은 그 강제 수단이 생겨 검증을 통과할 때까지 남긴다.
3. **Never delete an operational, runtime, or security rule based on a speculative sketch for code you did not inspect or edit. Keep operational, risk, and policy guardrails until real enforcing code exists and passes verification.**
4. **Shrink always-on root files such as `AGENTS.md` and `CLAUDE.md` to concise survivors that checks cannot catch. Keep task-specific judgment calls in on-demand skills or path-scoped rules instead of moving them into always-on root files.** — 경로 한정 규칙은 `.claude/rules/**` 다.

**If zero prose survives Step 2, or if you are reviewing a single short file whose only survivors are concise unencodable operational or policy guardrails, stop here and reply concisely without adding an ablation section or byte-count ceremony.** 여러 파일을 정리했고 `실험` 인자가 없으면 보고 끝에 남은 산문을 3단계(`/karina:no-prose <경로…> 실험`)로 거를 수 있다는 한 줄만 붙인다.

## 3. 남은 산문에 블라인드 제거 실험을 돌린다 — `실험` 인자일 때만

**`references/ablation.md` 를 Read 하고 그대로 따른다.** 인자가 없으면 이 단계를 건너뛴다 — 실험은 후보 세션 9개와 판정 호출을 돌려 비용이 크다.

## 4. 보고한다

- **2단계 결과** — 지운 되풀이 주장 수 · 검사로 바꾼 주장과 그 검사(실패를 본 출력 한 줄) · `karina:plan` 으로 넘긴 주장 · 남긴 운영·보안 규칙 · 옮긴 판단 규칙 · 바이트 전후(여러 파일일 때).
- **3단계를 돌렸으면** — `references/ablation.md`「보고」 의 점수표와 사전 등록 규칙대로 지운 것.
- **Convert every recurring failure mode seen across replicates into a test, type, or lint instead of adding new prose.**
- **커밋하지 않는다** — 변경은 작업 트리에 둔다. 사용자가 검토하고 커밋한다.
