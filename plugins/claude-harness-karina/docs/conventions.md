# claude-harness-karina 작업 함정

> 규약: `skills/REPO-CONVENTIONS.md` — 위치·항목 형식·작성 규칙·읽기·쓰기(30일·100개 정리 포함)의 정본이다. 절 제목은 언제 읽는가를 말한다.

## 스크립트로 파일을 고칠 때

- [2026-11-21] **규약 문서에 새 문단을 더할 때 `cat >> 파일 <<'EOF'` heredoc 으로 덧붙이지 않는다 — 파일 끝 문단을 old_string 으로 잡아 Edit 로 더한다** — heredoc 은 CRLF 워킹트리에 LF 줄을 섞고, `block-python-newcode` 는 `.md` 셸 쓰기를 막지 않는다. (실측)

- [2026-11-22] **`evals/fixtures/` 에 새 파일을 만들면 CRLF 로 맞춘다 — `git add` 뒤 파일을 지우고 `git checkout -- <경로>` 로 다시 꺼낸다** — `run-evals.py` 가 픽스처를 git index 없이 복사해 정합 검사기를 돌리므로, `Write` 로 만든 LF 파일은 「줄바꿈 전면 LF」 로 harness 케이스를 무더기로 깬다. (실측)

## 크기·개수를 잴 때

- [2026-11-27] **Git Bash 의 `wc -m`·`awk length` 는 한글 문서에서 바이트를 센다 — 예산·상한 판정의 문자 수는 검사기와 같은 `len(open(p, encoding='utf-8').read())` 로 잰다** — `LC_CTYPE="C.UTF-8"` 인데도 `printf "한글" | wc -m` 이 6 을 낸다. (실측)

## 문면을 지우거나 이름·번호·조건을 바꿀 때

- [2026-11-21] **이름·번호·조건을 바꾸면 옛 표현을 레포 전체에서, 어순·조사를 바꾼 검색어 2~3종으로 찾는다 — 인용은 대개 다른 파일에 있고, 정합 검사·stale-refs 는 산문 속 번호 인용을 재지 않는다** — 걷은 이름·서식·출력 문자열은 `skills/DESIGN.md` 3-1 「폐기 식별자(기계 대조)」 줄에 올리면 정합 검사가 잔존을 실패로 낸다. (실측) — 강제: 폐기 식별자 실재 축(올린 이름만)

## hook 차단 동작을 건드릴 때

- [2026-11-20] **차단 hook 에 「명령 문자열을 읽어 안전한 대상이면 뺀다」 는 면제를 넣지 않는다 — 오차단은 차단 메시지의 통과 방법 안내로 푼다** — 판정기와 셸의 읽기가 갈리는 자리(따옴표·heredoc·NBSP)와 파일시스템 상태(junction·하드링크·심링크)마다 우회가 생긴다. 같은 갈래의 지적이 세 번 나오면 한 꼴씩 막지 말고 멈춰 설계를 묻고, 차단 판정의 정규식을 요청 없이 갈아 끼우지 않는다. (실측)

- [2026-11-23] **`scripts/` 에 스크립트(hook·dot-source 전용 모두)를 새로 만들면 등록 자리 넷을 함께 고친다 — `scripts/rules/harness-hooks.json` 이름 집합 · 시나리오 `$scenarioGroups`·`GoldenFilterNames` · 커밋 시점 라이브러리면 `hooks/evals/scenarios/guard-bash.ps1` LZ 의 가짜 라이브러리 목록** — 부분 골든(`-Filter`)은 누락을 못 잡고 무인자 전체에서야 빨개진다. (실측)
  - [2026-11-26] **`hooks.json` 의 `hook-dispatch.ps1` 묶음에 넣는 hook 이면 `hooks/evals/scenarios/hook-dispatch.ps1` 의 `$hdExpect` 이벤트 행과 `bundled=<N>` 기대 수도 함께 고친다**

## 골든을 돌리거나 케이스를 고칠 때

- [2026-11-25] **골든 부분 실행은 `pwsh -Command "& ./hooks/evals/run-hook-evals.ps1 -Filter a,b"` 로 부르고, `-Filter` 에는 그룹명(`warn-commit-secrets-1`)이 아니라 hook 기본명(`warn-commit-secrets`)을 쓴다** — `pwsh -File <스크립트> -Filter a,b` 는 쉼표 목록을 문자열 하나로 바인딩해 「-Filter 매칭 실행 케이스 0건」 으로 끝난다. (실측)

- [2026-11-25] **시나리오 파일 앞쪽 `Test-ScenarioUnit <N>` 블록에서 정의한 변수는 다른 샤드 그룹에서 비어 있다 — 케이스가 쓰는 값은 그 케이스 블록 안에서 정의한다** (실측)

- [2026-11-21] **`hooks/evals/hook-cases.json` 에 `guard-bash.ps1` 케이스 1개를 더하면 골든 기준선은 2 오른다(디스패처 경로로 한 번 더 돈다) — 기준선 세 곳은 무인자 실행의 `결과: N/N` 으로 맞춘다** (실측)

- [2026-11-16] **전체 골든은 그룹 합 ÷ `-MaxParallel` 하한에 닿아 있어 샤드 재분배로 줄지 않고 상한을 올리면 오히려 느려진다 — 줄일 수 있는 것은 `-Filter` 부분 실행의 최대 샤드다** — 샤드 안 블록별 소요는 `run-scenario.ps1 -Names <샤드> -OutJson <파일>` 을 돌리며 OutJson 줄이 도착하는 시각으로 잰다. (실측)

- [2026-11-15] **골든의 느린 git 래퍼(`git.cmd` + `findstr`)에는 `/c:show`·`/c:grep` 처럼 낱말만 쓴다** — `Invoke-TimedGit` 가 인자마다 따옴표를 붙여 넘겨 공백으로 둘러싼 낱말(`/c:" show "`)은 걸리지 않는다. `/c:show` 는 `rev-parse --show-toplevel` 에도 걸리니 상한(`KARINA_COMMIT_GIT_TIMEOUT_MS`)을 넉넉히 둔다. (실측)

## PowerShell·python 스크립트를 쓸 때

- [2026-11-17] **PowerShell 에서 `Add-Type` C# 메서드의 `string` 인자에 `$null` 을 넘기면 `""` 이 간다 — C# 쪽은 `string.IsNullOrEmpty` 로 가르고, 메서드 호출을 `try`/`catch` 로 감싸 오류 종료 코드로 바꾼다** (실측)

- [2026-12-15] **PowerShell 에서 `$x = if (…) { @() } else { @(…) }` 나 함수 반환(`return @(…)`)으로 받으면 원소 하나짜리 배열이 그 원소로 풀린다 — 배열이 필요하면 `[string[]]$x = @()` 로 선언한 뒤 분기 안에서 대입하고, 함수는 `return ,@(…)` 로 반환해 풀리지 않게 한다(그때 호출부를 `@()` 로 감싸면 한 겹 더 싸인다)** — 풀린 원소가 해시테이블이면 `.Count` 가 키 수를 내 `결과: 2/2` 처럼 개수가 틀린다. (실측)

- [2026-11-22] **pwsh 7.6 에서는 큰 문자열을 받는 .NET 메서드(`[regex]::Replace`·`Matches`·`IsMatch`·`StringBuilder.Append`)가 호출 하나에 초 단위다 — 큰 diff 를 다루는 hook 은 `-replace`·`-match`·`-split`·`-join` 연산자를 쓴다** (실측)


## 계획·acceptance 를 쓸 때

- [2026-11-22] **task 검증 줄은 Files 의 경로마다 `docs/verification-mapping.md` 의 해당 행을 찾아 그 행의 명령을 전부 옮긴다** — 경로 하나라도 행 대조를 건너뛰면 그 행의 검사가 회차 끝 전체 검증에서야 돈다. (실측)

## 새 스크립트를 만들 때

- [2026-11-26] **새 스크립트는 그 rationale 문서를 먼저 쓴다 — 스크립트 머리의 포인터 주석은 그 `.md` 가 디스크에 있어야 주석 게이트의 「실재하는 `.md` 경로」 예외를 받는다** — 순서가 거꾸로면 첫 Edit 가 막힌다. (실측)
