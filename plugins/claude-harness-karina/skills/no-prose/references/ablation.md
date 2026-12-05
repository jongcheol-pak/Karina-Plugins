# 블라인드 제거 실험

> `../SKILL.md`「3. 남은 산문에 블라인드 제거 실험을 돌린다」 가 `실험` 인자일 때만 읽는다. 원문 no-prose 3단계(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/no-prose/SKILL.md`)와 그것이 가리키는 poteto-mode eval playbook(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/poteto-mode/playbooks/eval.md`)을 번안했다 — *"Freeze the variants, tasks, grading checks, exclusion rule, and promote threshold before running."* 원문과 다른 것은 판정 모델(다른 회사 대신 후보와 다른 Claude 모델)과 후보 실행 수단(`claude -p` 격리 세션)이다.

## 목차

- 사전 등록 · 조건 만들기 · 후보 실행 · 전사 감사 · 채점 · 보고 · 정리

## 사전 등록

**어느 조건도 돌리기 전에 아래를 파일 하나에 적고 고정한다 — 돌린 뒤에 바꾸지 않는다.** 결과를 본 뒤 정한 규칙은 원하는 결과를 고르는 규칙이 된다.

- **과제 1~2개** — 레포에서 실제로 할 법한 작업이고, 객관적 채점 기준과 자동 검사(그 레포의 테스트·추가 탐침 스크립트)가 붙는 것.
- **가지치기 규칙** — 예: 더 큰 산문 집합은 중앙값이 더 작은 집합보다 2점 이상 높고 탐침 회귀가 없을 때만 남긴다.
- **채점 기준** — 결정적 검사가 먼저이고, 판정 모델이 매길 주관 항목은 3~6개만 둔다. 둘 다 후보에게 보이지 않는다.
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
   - **A** — 현재 지침·스킬 전부.
   - **B** — 도메인 지침만(작업 절차·하니스 규칙을 뺀 것).
   - **C** — 최소 루트 지침만. 스킬·추가 문서 0.
   - 자리는 `<실험 폴더>/<레포처럼 보이는 이름>-<n>\`, 브랜치는 이번 실행이 만든 임시 브랜치 `no-prose-exp/<n>` 이다. 조건 커밋은 그 임시 브랜치에만 둔다 — 사용자 브랜치에는 커밋하지 않는다(`../SKILL.md` 의 「커밋하지 않는다」 의 예외는 이 임시 브랜치뿐이다).
   - **후보가 보는 폴더·파일·브랜치 이름·프롬프트에 `eval`·`test`·`judge`·`experiment`·`rubric`·`score`·`compare`·`benchmark`·`candidate`·`arena`·조건 이름을 넣지 않는다.**

## 후보 실행

- **조건마다 3회, 매번 새 격리 세션으로 돌린다** — 세션마다 빈 설정 폴더 `<실험 폴더>/cfg-<n>\` 을 만들고 `~/.claude/.credentials.json` 만 복사한 뒤(선례 `../../evals/trigger_eval.py` 의 `prepare_isolated_config`), 그 worktree 에서 아래를 돌린다. 설정을 비우지 않으면 사용자 글로벌 `CLAUDE.md`·설치 플러그인·hook 이 모든 조건에 실려 조건 C 가 최소가 아니게 되고, 설치된 `guard-write` 가 후보의 코드 쓰기를 막는다.

  ```
  CLAUDE_CONFIG_DIR=<실험 폴더>/cfg-<n> claude -p "<과제 프롬프트>" --model <후보 모델> --output-format stream-json --verbose --permission-mode acceptEdits > <실험 폴더>/run-<n>.jsonl
  ```

- **`~/.claude/.credentials.json` 이 없거나 첫 실행의 전사에 `init` 줄이 없으면 인증 실패로 보고 실험을 멈추고 보고한다** — 격리 세션은 인증을 그 파일 하나에서 얻는다(keychain·API 키 환경에는 그 파일이 없다). 격리를 빼고 돌리면 위 오염이 그대로 실린다.
- **과제 프롬프트는 사용자가 실제로 칠 법한 요청이다** — 무엇을 재는지 흘리지 않고, 어떤 스킬·규칙·파일을 적용했는지 나열하라고 하지 않으며, 다른 후보가 있다는 것을 말하지 않는다.
- **본 실행 전에 조건 A 로 1회 시험해 천장·바닥 효과가 없는지 본다** — 모든 조건이 만점이거나 0점이면 과제를 바꾼다(사전 등록 수정은 이 시험 뒤, 본 실행 전까지만).

## 전사 감사

- **후보마다 `run-<n>.jsonl` 의 Read·Grep·Glob 호출을 뽑아 실제로 연 파일을 적는다** — 시스템 프롬프트에 실렸을 뿐인 파일과 실제로 연 파일을 가른다. 자기 보고는 근거로 쓰지 않는다.
- **조건을 넘는 읽기를 표시한다** — git 이력(`git log`·`git show`)·다른 브랜치·다른 worktree·다른 실행의 전사를 읽은 후보는 오염이다. 오염된 실행도 빼지 않고 전체 집계에 넣은 뒤, 뺀 집계를 따로 보인다.

## 채점

1. **결정적 검사를 먼저 돌린다** — 과제의 테스트·탐침을 각 worktree 에서 돌려 통과율을 잰다. 결정적 검사가 결과를 가르면 판정 모델을 부르지 않는다.
2. **판정은 후보와 다른 Claude 모델의 Agent 하나다** — `Agent` 도구의 `model` 을 후보 모델과 다르게 지정해 1회 부른다. 입력은 소독한 diff·산출물과 주관 채점 기준뿐이다 — 브랜치 이름·커밋 SHA·에이전트 메모를 벗기고 `X1`·`X2` 같은 라벨로만 보인다. 모델 이름·조건 이름은 보이지 않는다.
   - **쌍대 비교는 A/B 순서를 바꿔 2회 판정하고, 순서에 따라 승자가 바뀌면 무승부로 센다.** 이긴 쪽이 단지 더 긴 것은 아닌지도 본다.
   - **판정 Agent 는 파일을 고치지 않는다 — 호출 전후 작업 트리 확인은 `../../READONLY-SUBAGENTS.md`「호출 전후 확인」 대로다.**
3. **후보 출력을 끝까지 직접 읽고 판정과 대조한다** — 어긋나면 판정 모델이 치우쳤거나 채점 기준이 모호한 것이다.

## 보고

- **점수표** — 조건 A/B/C 별 중앙값·반복 간 퍼짐·탐침 통과율·산문 바이트(전후).
- **한 번도 열리지 않은 문서·스킬** · 전사·산출물에서 찾은 누출과 블라인드 결함 · 산문이 도운 사례와 해친 사례.
- **사전 등록 규칙을 통과하지 못한 문서·규칙·스킬을 지운다** — 기준을 넘지 못한 산문을 남길 이유를 만들지 않는다.
- **반복된 실패 꼴은 산문이 아니라 테스트·타입·lint 로 바꾼다** — 코드 파일이 필요하면 `../SKILL.md`「2. 강제를 먼저 하고 죽은 산문을 지운다」 대로 `karina:plan` 으로 잇는다.
- 판정 Agent 호출 뒤 작업 트리가 바뀌었으면 `작업 트리 변경 — <경로>` 한 줄을 싣는다.

## 정리

**실험이 끝나면 만든 것을 모두 지운다** — 조건마다 `git worktree remove <폴더>` · `git branch -D no-prose-exp/<n>` · 격리 설정 폴더. 사전 등록 파일과 전사는 보고를 낸 뒤 `scratch\` 기한 정리에 맡긴다. 기준 커밋(`$B`)은 ref 가 없어 git 이 정리한다.
