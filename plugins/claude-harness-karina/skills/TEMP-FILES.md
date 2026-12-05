# 임시 파일 폴더

> karina 스킬·스크립트가 사용자 폴더에 만드는 파일의 자리를 정하는 공용 규칙이다. 경로를 쓰는 문서(plan 인터뷰·초안·삭제 복구, prototype 시안, chain-plan 결정·재개·검증, worktree-cleanup, 검증 스킬 생성·유지, temp-cleanup, no-prose 실험)가 이 파일을 가리킨다. 임시 폴더 바로 아래 흩어지면 무엇이 karina 것인지 가를 수 없고 정리할 대상도 정해지지 않는다.

## 루트

- **루트는 둘이다 — 금방 버리는 것은 임시 루트 `%TEMP%\karina-plugin\`, 증거·백업은 보관 루트 `%LOCALAPPDATA%\karina-plugin\` 다. 어느 루트든 바로 아래에 파일을 두지 않고 아래 표의 하위 폴더에 둔다.** 보관 루트는 OS 의 임시 파일 정리(Windows 저장소 센서 등)가 보지 않는 자리라, 증거와 백업이 karina 가 정한 기한이나 사용자의 선택 없이 사라지지 않는다(2026-12-04 — `verify\` 의 실행 폴더가 14일 기한 전에 사라져 보고의 스크린샷 경로가 열리지 않았다).
- **보관 루트는 PowerShell 이면 `LOCALAPPDATA`, 없으면 `[Environment]::GetFolderPath('LocalApplicationData')`, 그것도 비면 `~/.local/share` 아래 `karina-plugin` 이다. Python·Node 는 `LOCALAPPDATA`, 없으면 `~/.local/share` 다.** 하니스에서 이 계산은 `scripts/session-context.ps1` 의 `Get-KarinaKeepRoot` 한 곳뿐이라 복제 사본 동기 대상이 아니다.
- **루트는 Python 이면 `os.path.join(tempfile.gettempdir(), 'karina-plugin')` 이다. PowerShell 은 `TMPDIR`→`TEMP`→`TMP` 순으로 있는 폴더를 찾고, 없을 때만 `[IO.Path]::GetTempPath()` 를 쓴다 — 이 순서는 `Get-KarinaTempRoot` 함수(`karina-plugin` 까지 붙여 돌려준다)가 구현하고, 그 함수는 쓰는 스크립트마다 같은 본문의 사본으로 두며 `evals/check-harness-consistency.py` 「복제 사본 동기」 축이 대조한다(`skills/DESIGN.md` 2절 복제 예외 ②)** — `GetTempPath()` 는 Windows 에서 `TMP` 를 먼저 읽고 Python 은 `TEMP` 를 먼저 읽어, 두 값이 다른 환경에서는 스크립트가 쓰는 폴더와 정리가 보는 폴더가 갈린다.
- **쓰기 전에 하위 폴더를 만든다**(Python `os.makedirs(..., exist_ok=True)` · PowerShell `New-Item -ItemType Directory -Force`). 처음 쓰는 세션에는 폴더가 없다.
- **plan·커밋 메시지에 싣는 경로는 `%TEMP%\karina-plugin\…`·`%LOCALAPPDATA%\karina-plugin\…` 로 적는다** — 사용자 홈 경로가 커밋과 원격에 남지 않게 한다.

## 하위 폴더

보관 루트에 두는 것은 `verify\`·`backup\`·`worktree-backup\` 셋이고, 나머지는 임시 루트다.

| 폴더 | 무엇을 두는가 | 이름 |
|---|---|---|
| `chain\` | chain-plan 검증 래퍼의 잠금·상태·시도 로그, 체인 결정 파일 | 스크립트가 정한 접두(`karina-chain-verify-`) · `karina-chain-<Run id>-decisions.md` |
| `plan-variants\` | plan 인터뷰·`karina:prototype` 의 화면 변형 HTML·스크린샷 | `<YYYYMMDD-HHmm>\` 아래 변형마다 파일 |
| `verify\`(보관) | 검증 스킬(`verify-<app>`)의 증거·실행 데이터 | `<app>\<실행 id>\` — 검증 스킬의 Launch 는 이미 Launch 기록이 있는 실행 폴더를 다시 쓰지 않고 거부한다(짧은 id 를 다시 쓰면 다른 실행 증거가 한 폴더에 섞이고 같은 이름 파일이 덮인다) |
| `backup\`(보관) | plan.md·초안 백업, 복구 경로 없는 파일을 지우거나 덮기 전 백업 | `<원래 이름>-<레포 폴더명>-<YYYYMMDD-HHmm>.<확장자>` |
| `worktree-backup\`(보관) | `karina:worktree-cleanup` 이 지우기 전에 복사한 미추적·ignore 파일 | `<레포 이름>\<worktree 이름>-<시각>\`(스크립트가 정한다) |
| `cache\` | hook 이 다시 만들 수 있는 컴파일 산출물 — `scripts/timed-git.ps1` 의 손자 정리 C# 형식 DLL | `timed-git-tree-<PSEdition>-<주>.<부>-<소스 해시>.dll` — 세션 시작 정리 대상이 아니다(지워지면 다음 호출이 다시 컴파일할 뿐이고, 판별·판·소스마다 하나다 — 처음 컴파일이 동시에 겹치면 덮어 옮기지 못한 `timed-git-tree-<guid>.tmp.dll` 이 남을 수 있고, 한 시간이 지난 것은 다음 손자 정리가 지운다) |
| `scratch\` | 실험·실행용 일회성 스크립트 · `karina:prototype` 의 동작·아키텍처 스케치 · `check-plan` 의 Plan check 실패·시간 초과 로그(`check-plan-<시각>.log` — 위반 줄이 파일 이름을 가리킨다 · 통과하면 남기지 않는다) · 디버깅 push 전 확인 기록(`push-check-<레포 폴더명>.txt` — `4-D 검증:` 줄을 덧붙이고, 기한이 지나 지워지면 push 직전에 Build·Test 를 다시 돈다 — `implement/references/push-flow.md`「push 전 확인」) · 계획 리뷰 스냅숏(`plan-review-<레포 폴더명>.md` — 다음 리뷰 재호출의 diff 기준 · 지워지면 재호출이 전체 검사로 돈다 — `plan/references/review-rounds.md`「리뷰 라운드」) · 계획 리뷰용 원본 추출(`plan-review-origin-<레포 폴더명>\` — 원본 이식 plan 의 리뷰어가 경로로 받아 읽는다 · 지워지면 다시 뽑는다 — 같은 절) · 완료 보고 「확인할 것」 의 수정 전 문서(`before-<레포 폴더명>-<YYYYMMDD-HHmm>\<원래 경로>` — 작업 시작 커밋에서 꺼낸 사본 · 추출마다 `scratch\` 바로 아래 폴더 하나라 세션 시작 정리가 그 폴더 단위로 기한을 잰다 · 지워지면 같은 커밋에서 다시 꺼낸다 — `implement/references/report-format.md`「보고 형식」) · 성능 기준선용 임시 worktree(`base-<레포 폴더명>-<YYYYMMDD-HHmm>\` — 측정 뒤 지운다 · `PERF-MEASUREMENT.md`「BASE worktree」) · 화면 검증 요청문·인계(`screen-req-<레포 폴더명>-<n>.md`·`screen-handoff-<레포 폴더명>.md` — 검증 에이전트가 경로로 받아 읽는다 · `implement/references/screen-scenarios.md`「화면 시나리오 실행」) · 산문 제거 실험 폴더(`no-prose-<레포 폴더명>-<YYYYMMDD-HHmm>\` — 사전 등록 파일·조건 worktree·전사·임시 인덱스·격리 설정 폴더 · worktree·임시 브랜치·설정 폴더는 실험 끝에 지운다 — `no-prose/references/ablation.md`「정리」) | 자유 — 다시 가리키지 않는 파일만(위 여덟의 이름은 예외) |

## 누가 지우는가

- **직접 지우지 않는다.** 기한이 지난 것은 아래 두 곳이 지우고, 그 밖은 사용자가 `/karina:temp-cleanup` 으로 고른 것만 지운다.
- **세션 시작 정리** — `scripts/session-context.ps1` 이 임시 루트의 `plan-variants\`·`scratch\` 와 `chain\` 의 결정 파일, 보관 루트의 `verify\` 를 기한(값은 그 스크립트의 표가 정본이다)이 지나면 지운다. 화면 변형·증거는 최종 보고와 체인 보고의 「확인할 것」 표가 경로를 다시 보이므로 쓴 직후에 지우지 않는다.
- **체인 스크립트** — `run-verify.py` 가 시작할 때 `chain\` 의 자기 접두 파일만 기한이 지나면 지운다. `run-verify.py --stamp` 의 검증 기록(`karina-chain-verify-stamp-*.json`)도 그 접두라 함께 걷힌다.
- **백업 두 폴더(`backup\`·`worktree-backup\`)는 자동으로 지우지 않는다** — 원본이 사라진 뒤의 유일한 사본일 수 있다.
