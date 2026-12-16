# 블라인드 제거 실험

> `../SKILL.md`「3. 남은 산문에 블라인드 제거 실험을 돌린다」 가 `실험` 인자일 때만 읽는다. 원문 no-prose 3단계(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/no-prose/SKILL.md`)와 그것이 가리키는 poteto-mode eval playbook(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/poteto-mode/playbooks/eval.md`)을 번안했다 — *"Freeze the variants, tasks, grading checks, exclusion rule, and promote threshold before running."* 원문과 다른 것은 판정 모델(다른 회사 대신 후보와 다른 Claude 모델)과 후보 실행 수단(`claude -p` 격리 세션)이다.

## 목차

- 사전 등록 · 조건 만들기 · 후보 실행 · 전사 감사 · 채점 · 보고 · 정리

## 사전 등록

**Pre-register the prune rule before running any arm.** 아래를 파일 하나에 적고 고정한다 — 결과를 본 뒤 정한 규칙은 원하는 결과를 고르는 규칙이 된다.

- **Pick 1 or 2 representative real tasks from the repository, each with an objective rubric and automated stress or probe tests.** — 자동 검사는 그 레포의 테스트·추가 탐침 스크립트다.
- **가지치기 규칙** — *"For example, drop the larger text set unless its median beats the smaller set by at least 2 points with no probe regressions."*
- **Define deterministic behavioral checks first; write a 3-6 criterion rubric only for subjective dimensions a judge must score, and hold both back from candidates.**
- **Add a negative-control task when the edit could over-trigger or bloat unrelated work.** — 선택 항목이다. 남은 산문이 관계없는 작업까지 끌어들일 수 있을 때만 둔다(eval.md:17).
- **파일 자리** — `../../TEMP-FILES.md` 의 `scratch\` 아래 `no-prose-<레포 폴더명>-<YYYYMMDD-HHmm>\` 폴더 하나에 사전 등록 파일·worktree·전사·임시 인덱스·격리 설정 폴더를 모두 둔다. 조건과 폴더 이름의 대응표도 이 파일에만 둔다.

## 조건 만들기

1. **기준 커밋을 만든다 — 2단계가 남긴 작업 트리 전체(untracked 포함)를 사용자 인덱스·ref 를 건드리지 않고 담는다** — `git stash create` 는 untracked 를 담지 못해 쓰지 않는다.

   ```
   cp "$(git rev-parse --git-path index)" <실험 폴더>/idx
   GIT_INDEX_FILE=<실험 폴더>/idx git add -A
   T=$(GIT_INDEX_FILE=<실험 폴더>/idx git write-tree)
   B=$(git commit-tree "$T" -p HEAD -m base)
   ```

   `$T` 가 `git rev-parse HEAD^{tree}` 와 같으면 `B=HEAD` 다.
2. **조건 셋을 기준 커밋에서 worktree 로 만든다 — 조건마다 산문만 다른 커밋 하나다**
   - **A** — *"Condition A has the full current instructions and skills."*
   - **B** — *"Condition B has domain-only instructions."* (작업 절차·하니스 규칙을 뺀 것)
   - **C** — *"Condition C has minimal root instructions only, with zero skills and zero extra docs."*
   - 자리는 `<실험 폴더>/<레포처럼 보이는 이름>-<n>\`, 브랜치는 이번 실행이 만든 임시 브랜치 `no-prose-exp/<n>` 이다. 조건 커밋은 그 임시 브랜치에만 둔다 — 사용자 브랜치에는 커밋하지 않는다(`../SKILL.md` 의 「커밋하지 않는다」 의 예외는 이 임시 브랜치뿐이다).
   - **No `eval`, `test`, `judge`, `experiment`, `rubric`, `score`, `compare`, `benchmark`, `candidate`, or `arena` in any directory, file, or prompt the candidate sees.** — 브랜치 이름과 조건 이름도 같다.

## 후보 실행

- **조건마다 3회, 매번 새 격리 세션으로 돌린다** — 세션마다 빈 설정 폴더 `<실험 폴더>/cfg-<n>\` 을 만들고 `~/.claude/.credentials.json` 만 복사한 뒤(선례 `../../evals/trigger_eval.py` 의 `prepare_isolated_config`), 그 worktree 에서 아래를 돌린다. 설정을 비우지 않으면 사용자 글로벌 `CLAUDE.md`·설치 플러그인·hook 이 모든 조건에 실려 조건 C 가 최소가 아니게 되고, 설치된 `guard-write` 가 후보의 코드 쓰기를 막는다.

  ```
  CLAUDE_CONFIG_DIR=<실험 폴더>/cfg-<n> claude -p "<과제 프롬프트>" --model <후보 모델> --output-format stream-json --verbose --permission-mode acceptEdits > <실험 폴더>/run-<n>.jsonl
  ```

- **`~/.claude/.credentials.json` 이 없거나 첫 실행의 전사에 `init` 줄이 없으면 인증 실패로 보고 실험을 멈추고 보고한다** — 격리 세션은 인증을 그 파일 하나에서 얻는다(keychain·API 키 환경에는 그 파일이 없다). 격리를 빼고 돌리면 위 오염이 그대로 실린다.
- **The candidate prompt looks like an organic user request. State the goal, not the meta.** — *"Don't ask the candidate to list which skills, principles, or files they applied."* · *"Don't tell the candidate other candidates exist."*
- **Pilot baseline once to rule out ceiling or floor effects before scaling up.** — 조건 A 로 1회 시험하고, 모든 조건이 만점이거나 0점이면 과제를 바꾼다(사전 등록 수정은 이 시험 뒤, 본 실행 전까지만).

## 전사 감사

- **Audit every run's raw transcript for actual file opens and leaks. Distinguish files the agent actually opened from files merely sitting in the system prompt.** — 후보마다 `run-<n>.jsonl` 의 Read·Grep·Glob 호출을 뽑아 연 파일을 적는다. 자기 보고는 근거로 쓰지 않는다.
- **…and flag any cross-condition read of git history, sibling branches, or other runs.** — 다른 worktree 도 같다. 오염된 실행도 빼지 않고 전체 집계에 넣은 뒤, 뺀 집계를 따로 보인다(eval.md:22 의 intention-to-treat).

## 채점

1. **Grade deterministically first** — *"(skip the judge when deterministic checks decide the outcome)"*. 과제의 테스트·탐침을 각 worktree 에서 돌려 통과율을 잰다.
2. **판정은 후보와 다른 Claude 모델의 Agent 하나다** — `Agent` 도구의 `model` 을 후보 모델과 다르게 지정해 1회 부른다. 입력은 소독한 diff·산출물과 주관 채점 기준뿐이다 — 브랜치 이름·커밋 SHA·에이전트 메모를 벗기고 `X1`·`X2` 같은 라벨로만 보인다. 모델 이름·조건 이름은 보이지 않는다.
   - **For pairwise judging, swap A/B order across two passes (count order flips as ties) to cancel position bias, and check whether winners are simply longer (verbosity bias).**
   - **판정 Agent 는 파일을 고치지 않는다 — 호출 전후 작업 트리 확인은 `../../READONLY-SUBAGENTS.md`「호출 전후 확인」 대로다.**
3. **Read every candidate output yourself end to end. Compare to the judge's verdict. Disagreement means a model is biased or the rubric is ambiguous.**

## 보고

- **점수표** — 조건 A/B/C 별 중앙값·반복 간 퍼짐·탐침 통과율·산문 바이트(전후).
- **…report spread or `pass^k`, and call gaps inside noise inconclusive** — 두 조건의 중앙값 차이가 반복 간 퍼짐 안에 들면 그 차이로 가지치기를 판정하지 않고 「판정 불가」 로 적는다(eval.md:20). 퍼짐을 적기만 하면 잡음 안의 차이가 산문을 지우거나 남기는 근거가 된다.
- **When output quality is human-read prose or judgment, include blinded baseline-vs-variant pairs so the operator can judge quality directly.** — 산문이 출력 품질을 바꾸는 과제면 조건 A·C 의 소독한 출력 쌍을 라벨만 붙여 보고에 싣는다(eval.md:23).
- **한 번도 열리지 않은 문서·스킬** · 전사·산출물에서 찾은 누출과 블라인드 결함 · 산문이 도운 사례와 해친 사례.
- **Delete every doc, rule, or skill that fails the pre-registered prune rule. Never rationalize keeping prose that missed the bar.**
- **Convert every recurring failure mode seen across replicates into a test, type, or lint instead of adding new prose.** — 코드 파일이 필요하면 `../SKILL.md`「2. 강제를 먼저 하고 죽은 산문을 지운다」 대로 `karina:plan` 으로 잇는다.
- 판정 Agent 호출 뒤 작업 트리가 바뀌었으면 `작업 트리 변경 — <경로>` 한 줄을 싣는다.

## 정리

**실험이 끝나면 만든 것을 모두 지운다** — 조건마다 `git worktree remove <폴더>` · `git branch -D no-prose-exp/<n>` · 격리 설정 폴더. 사전 등록 파일과 전사는 보고를 낸 뒤 `scratch\` 기한 정리에 맡긴다. 기준 커밋(`$B`)은 ref 가 없어 git 이 정리한다.
