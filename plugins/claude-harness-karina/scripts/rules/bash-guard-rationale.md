# `guard-bash` 판정 근거

> `guard-bash.ps1`의 주석에서 옮긴 판정 근거다. 스크립트에는 각 자리에 이 문서의 절을 가리키는 1줄만 남겼다.
> **문면을 요약하지 않고 이동만 했다** — 이관은 이동이지 요약이 아니다.

## §1 검사 15종을 한 프로세스에서 수행하는 이유

```
# guard-bash.ps1 — PreToolUse hook: Bash/PowerShell 도구 호출 시 15종 검사를 한 프로세스에서 수행
#
# 담당 조항(정본: `skills/DESIGN.md`의 hook 담당 조항 표):
#   E2 외부·비가역 작업 승인 · E3 커밋 시크릿 · E7 task 체크박스 갱신 · E18 Windows Bash 도구 역슬래시 축소(heredoc·python -c 차단 · 그 밖 경고) · E19 task 완료 커밋의 소스 감사 누락 경고 · E21 python 으로 소스에 새 코드·주석 쓰기 차단 · E22 앱 조작 검증 레포의 BASE worktree 경고.
#   부수 경고 셋(전역 탐색·위험값 대입·참조 문서 통째 읽기)은 대응하는 독립 hook이 없고 이 파일이 유일한 실행 경로다.
#
# block-destructive는 여기 합치지 않는다 — 끌 수 없는 마지막 방어선이라 이 파일의 로드 실패가
#   그쪽에 영향을 주면 안 된다(별도 스크립트 유지 — hooks.json 에서는 hook-dispatch 묶음의 첫 스크립트다).
#
# 출력 계약:
#   - 차단(task 체크박스·시크릿) 발생 → 그 사유만 stderr + exit 2. warn 경고는 출력하지 않는다
#     (차단된 커밋이라 안전 회귀가 아니며, 차단 해소 후 재시도에서 노출된다).
#   - 차단 없음 → warn 경고를 stderr로, additionalContext는 단일 JSON으로 병합해 stdout + exit 0.
#
# 트레이드오프(수용): 차단 게이트가 이 파일에 있어 이 파일 자체가 못 뜨면 검사가 모두
#   미수행된다(fail-open). 커밋 판정 라이브러리 둘의 부재는 그 검사만 빼고 stderr 로 가시화한다.
```

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 아래 검사 함수 8종(2026-11-02 에 더한 `Invoke-WarnTaskAudit` 은 `task-audit-rationale.md`, `Invoke-BashBackslash` 는 이 문서 §21)의 판정 근거는 이 문서가 정본이다(v1.225.0에 삭제된 `bash-hook-lib.ps1` 의 주석을 옮긴 것).

## §2 검사 15종을 한 프로세스에 담는 구조

v1.225.0이 Bash 계열 hook 을 `guard-bash.ps1` 하나로 통폐합하며 공유 모듈 `bash-hook-lib.ps1` 을 삭제했다.
종전에는 검사 로직을 그 모듈에 두고 ① 검사마다 standalone 래퍼 ② 단일 디스패처
두 경로가 그것을 dot-source 했는데, **지금은 실행 경로가 하나뿐이라 그 이중화가 필요 없다.**
dot-source 는 다섯 남아 있다 — 커밋 시점 검사인 `guard-commit-secrets.ps1`·`guard-stale-docs.ps1`·`guard-task-audit.ps1`·`guard-commit-comments.ps1`(아래)과, python 호출이 든 명령에서만 읽는 `python-newcode.ps1`(§22).

현행 구조:

- **검사 15종 중 11종이 `guard-bash.ps1` 안의 함수다** — `Invoke-WarnExternalOps` ·
  `Invoke-RequireTaskCheckbox` · `Invoke-BlockPlanWrite` · `Invoke-BlockInstalledAssetWrite`(§23) · `Invoke-WarnGlobalFind` · `Invoke-BashBackslash` · `Invoke-WarnDangerousAssignment` · `Invoke-BlockPythonNewCode`(I/O — 인자 `.py` 파일 읽기 — 만 여기 있고 판정은 `python-newcode.ps1` 의 순수 함수다, §22) · `Invoke-WarnBaseWorktree`(§24) · `Invoke-WarnScreenVerifier`(§25) · `Invoke-WarnReferenceCat`(§26).
  **나머지 넷 — `Invoke-WarnCommitSecrets`(`guard-commit-secrets.ps1`) · `Invoke-WarnStaleDocs`
  (`guard-stale-docs.ps1`) · `Invoke-WarnTaskAudit`(`guard-task-audit.ps1`) · `Invoke-BlockCommitComments`(`guard-commit-comments.ps1` — 근거는 `comment-gate-rationale.md` §4) — 은 별도 파일에 있고 dot-source 한다** — 커밋 시점 검사는 스캔 캡·
  우회 변수·시크릿 패턴 연동을 담아 크기가 따로 놀고, 분리해 두어야 골든이 그 파일만 단독
  프로브할 수 있다. **dot-source 는 명령에 `commit` 이 있을 때만 하고 존재는 매 호출 확인한다** —
  근거는 `stale-docs-rationale.md` §2. 로드 실패는 침묵하지 않는다 — `guard-bash.ps1` 이
  `Test-Path`·`Get-Command` 로 확인해 stderr 로 알리고 그 검사만 건너뛴다(비차단 fail-open).
  파일 끝의 `$checks` 배열이 함수명 ↔ **rule 이름**을 짝지어 순서대로 부른다.
- **rule 이름은 옛 hook 이름을 그대로 쓴다** — `warn-external-ops` 등 다섯은 hook 으로는
  사라졌지만 이벤트 로그·골든 필터가 그 이름으로 돌아 식별자로 살아 있다. **삭제 자산으로
  오인하지 말 것**(`evals/check-stale-refs.py` 의 DEAD 목록이 이 다섯을 뺀 이유).
- **함수 계약**: 파싱된 `$data`(hook stdin JSON) → 결과 객체
  `@{ Block = [bool]; Stderr = [string[]]; Context = [string] }`.
  **`Block = $true`(exit 2)를 내는 경로는 아홉이다** — `guard-bash.ps1` 5곳(`bash-backslash` ·
  `block-plan-write` 의 plan.md 스크립트 쓰기 · `block-installed-write` 의 설치본 자산 셸 쓰기 ·
  `require-task-checkbox` · `block-python-newcode`) + `warn-commit-secrets` 2곳(`guard-commit-secrets.ps1`
  의 시크릿 검출·스캔 캡 초과) + `block-commit-comments` 1곳(`guard-commit-comments.ps1` 의 새 주석 차단)
  + `warn-task-audit` 1곳(`guard-task-audit.ps1` 의 (RED) task 완료 커밋 RED 줄 누락 — `task-audit-rationale.md` §2).
  `check-block-coverage.py` 는 경로가 아니라 차단 사유 문자열을 세어 「guard-bash 경로 6 · guard-commit-secrets 경로 2 ·
  guard-commit-comments 경로 1 · guard-task-audit 경로 1」(합 10)을 낸다 — `block-python-newcode` 한 경로가 python·셸 두 사유를
  내기 때문이다. 15검사 중 차단하는 것은 이 8종이고, 나머지 경고 전용 7종은 `Block` 을 세우지 않는다.
  출력·exit 번역은 파일 하단의 단일 caller 가 하고, 각 함수는 「판정 → 결과」만 낸다.
- **한 검사의 예외는 나머지를 막지 않는다** — `foreach` 안에서 `try/catch` 로 격리하고
  안전측으로 통과시킨다. 열다섯 중 하나가 깨져 전체가 침묵하는 것을 막는다.
- **`New-HookResult` 생성기는 `guard-bash.ps1` 에 있다** — 커밋 판정 라이브러리는 커밋 명령에서만
  불러오므로 거기 두면 나머지 아홉 검사가 돌 수 없다. 라이브러리를 단독 dot-source 하는 골든
  프로브는 같은 정의를 직접 둔다.
- **`block-destructive.ps1` 은 여기 합치지 않는다** — 「끌 수 없는 마지막 방어선」이라
  공유 로드 실패에 결합시키지 않고 판정 파일은 dot-source 하지 않는 별도 스크립트로 둔다(결정 B) — 부르는 것은
  이벤트 로그 `hook-event-log.ps1` 하나이고 `try` 로 격리해, 그 로드가 실패해도 판정은 그대로 돈다. `hooks.json` 에서는
  `hook-dispatch.ps1 -Blocking` 묶음의 첫 스크립트로 같은 프로세스에서 돈다 — 디스패처가 실패하면 `onFailure: block`
  으로 막힌다(`hook-dispatch-rationale.md` §1).

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 공용 헬퍼 `New-HookResult`·`Remove-HeredocBodyForJudge` 를 `guard-bash.ps1` 에 두는 이유 — 커밋 판정 라이브러리 둘은 커밋 명령에서만 dot-source 되므로(로드 루프) 거기 두면 나머지 검사가 돌 수 없다. · `Remove-HeredocBodyForJudge` 를 쓰는 쪽은 `guard-commit-secrets.ps1`·`guard-stale-docs.ps1` 둘이다 — 여기 두면 한쪽 파일이 없어도 다른 쪽의 스트립이 유지된다. · `Remove-HeredocBodyForJudge` 는 `$script:HeredocBlockRx` 가 없으면(단독 dot-source) 스트립 없이 그대로 돌려준다 — fail-open 이되 보수측(본문까지 판정)이다. · heredoc 블록 정규식 `$script:HeredocBlockRx` 를 커밋 판정 라이브러리가 함께 쓸 수 있는 것은 dot-source 라 같은 스코프이기 때문이다.

## §3 warn-global-find: 루트 전역 탐색 경고

```
# ---- warn-global-find: 루트 전역 탐색 경고 (회수 불가능한 고아를 애초에 막는다) ----
# 왜 차단이 아니라 경고인가: 루트부터 훑어야 하는 정당한 경우를 배제할 수 없다. 다만 그 명령은
#   Bash 도구 시한 안에 끝나지 않는다 — 2.1.331 에서는 시한을 넘긴 전경 명령이 백그라운드로 넘어가 끝날 때까지
#   돌고(2026-11-24 관측), 세션이 먼저 끝나면 자식 find가 고아로 남을 수 있다 — 2026-08-20에(그때 판은 캡에서 셸만 죽였다)
#   `find / …` 12건이 15~20시간을 돌며 코어 3개를 먹고 있었고, 그중 다수는 커널에 갇혀
#   `Stop-Process`·`taskkill`이 모두 무효였다(회수로 닫히지 않는다). 그래서 예방이 본류다.
# 범위: `find`의 시작점만 본다 — "느린 명령 일반"을 다루는 틀을 만들지 않는다(무엇이 느린지는
#   인자·대상에 달려 있어 일반화하면 오탐이 폭증한다. 실측된 고아는 전부 find였다).
# 판정: 세그먼트별 첫 실효 토큰이 find일 때만, 그 뒤 첫 비플래그 인자를 탐색 시작점으로 본다.
#   `xargs find /`는 첫 토큰이 xargs라 대상이 아니다(의도된 미탐 — 인자 조합이 무한해 안전하게
#   판정할 수 없고, 실측 12건이 전부 직접 호출이었다). 인용부호 안의 find도 첫 토큰이 아니라 제외된다.
```

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 연결·파이프로 나눈다 — `cd /tmp && find / …`처럼 뒤 세그먼트에 있는 것도 잡아야 한다. · 첫 실효 토큰이 find여야 한다(경로 붙은 형태와 .exe도 인정). · 그 뒤 첫 비플래그 인자가 탐색 시작점이다(`find -L / -name x`처럼 플래그가 앞설 수 있다).

## §4 전역 탐색 경고의 대상 범위

```
        # 루트·홈 최상위·드라이브 루트만 대상. `/usr`·`./src`·`~/.cargo/registry`는 범위가 한정돼 통과한다.
        # 트레일링 슬래시를 허용한다 — git-bash에서 `~/`·`/c/`가 일상 표기이고, 슬래시 하나 차이로
        #   경고가 통째로 빠지면 이 검사의 존재 이유가 무너진다(실측: 종전 패턴이 `~/`·`/c/`를 놓쳤다).
```

## §5 warn-dangerous-assignment: 위험 경로를 담은 변수를 삭제 명령에 쓰는 형태 경고

```
# ---- warn-dangerous-assignment: 위험 경로를 담은 변수를 삭제 명령에 쓰는 형태 경고 ----
# 왜 차단이 아니라 경고인가: block-destructive는 정규식이라 `X=/; rm -rf $X`처럼 값이 변수를
#   한 번 거치면 미탐한다(그 파일 헤더가 "의도된 트레이드오프"로 선언한 사각). 그 hook은
#   "끌 수 없는 마지막 방어선"이라 차단 범위를 넓히면 오차단의 대가가 크고 되돌리기도 어렵다.
#   그래서 차단 동작은 그대로 두고, 같은 명령줄에 드러난 형태만 실행 전에 알린다.
# 범위(비추상화 선언): 데이터플로 분석을 하지 않는다. **같은 명령줄 안의 대입만** 본다 —
#   앞선 도구 호출에서 만든 변수·파일에서 읽은 값·명령치환(`X=$(echo /)`)은 대상 밖이다.
#   범위를 넓히면 오탐이 늘고, 경고 피로가 생기면 경고 자체가 없는 것과 같아진다.
# 판정: 세그먼트를 앞에서부터 훑으며 대입을 기록하고, 세그먼트의 첫 실효 토큰이 삭제 계열일 때
#   그 인자의 변수 참조를 본다. 값은 **그 사용 지점까지의 마지막 대입**이다 — 같은 줄에서
#   변수가 재대입되면 뒤 대입이 앞 대입을 덮는다(`X=/tmp/a; X=/; rm -rf $X`는 `/`로 본다).
```

## §6 위험값의 정의

```
    # 위험값: 루트·홈 최상위·드라이브 루트. warn-global-find의 탐색 시작점 판정과 같은 형태이지만
    #   재는 대상이 다르므로(그쪽은 인자, 이쪽은 대입값) 공통 함수로 묶지 않는다.
    #   `C:\`도 인정한다 — PowerShell 도구 경로에서 드라이브 루트의 일상 표기다.
```

**회차 44 — `git restore` 를 `$localOps` 에 더했다.** `checkout -- <path>`·`checkout .` 과 등가의 워킹트리 폐기인데 목록에 없어 무경고였다(검토 실측). `--staged` 단독은 인덱스만 되돌려 워킹트리 손실이 없으므로 제외하고, `--staged --worktree`·`-W` 동반은 포함한다.

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 삭제 계열만 본다 — chmod·chown 같은 권한 변경까지 넓히면 정상 스크립트에서 자주 발화한다. · ① 대입 기록 — bash `NAME=값` / PowerShell `$NAME = 값`. 선언 접두어는 벗긴다. · ② 사용 판정 — 접두어를 벗긴 첫 토큰이 삭제 계열일 때만.

## §7 메시지성 값 스트립

```
    # 메시지성 값 스트립 — 그 값 속 push/merge/tag 텍스트가 실제 경고를 삼키지 않게(값만 제거, 플래그 토큰 보존).
    #   `gh`도 대상인 이유: 릴리즈 노트에 회차 서사를 적으면 `--notes "…git merge…"`가 통째로
    #   경고를 유발한다(v1.113.1 릴리즈 발행 때 실관찰). `-m`은 종전대로 `git`에만 건다 —
    #   `gh`의 짧은 플래그는 의미가 명령마다 달라 일괄 스트립하면 판정 대상까지 지운다.
```

## §8 순서: 원 hooks.json 순서에서 block-destructive

```
# 순서: 원 hooks.json 순서에서 block-destructive(별도 스크립트)만 앞으로 뺀 나머지 3종 + warn-global-find(v1.183.0 신설)
#   + bash-backslash(v2.72.0 신설 — warn-global-find 바로 뒤 · v3.13.0 에 차단을 더하며 `warn-` 접두를 뗐다) + warn-dangerous-assignment(v1.199.0 신설). 뒤 셋은 대응하는 독립 hook 스크립트가 없고 이 디스패처가
#   유일한 실행 경로다. **새 검사는 경고 출력 순서를 지키는 자리에 넣는다** — 경고를 내는 검사 사이에 끼우면 기존 출력 순서가 바뀐다. `block-plan-write` 는 차단 전용(경고를 내지 않는다)이라 `require-task-checkbox` 뒤에 두어도 순서가 움직이지 않는다.
```

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: stdin도 UTF-8로 디코딩 (v1.129.0) — Claude Code는 UTF-8 바이트로 보내는데 콘솔 기본 코드페이지(cp949)로 · 읽으면 한글 경로·명령이 깨진다(디스패처가 lib 함수로 넘기는 명령 원문까지 손상). 실패해도 종전 동작 유지. · PowerShell 도구는 따옴표 규칙이 bash 와 다르다(이스케이프는 백틱, `\` 는 리터럴) — 분리기에 넘긴다(회차 44). · 커밋 판정 라이브러리를 불러오지 않은(비커밋 명령) 또는 못 불러온 검사는 건너뛴다. · 한 검사의 예외는 나머지를 막지 않는다(런타임 격리 — 안전측 통과). · 차단: 차단 사유만 출력(warn 경고는 버림 — D4 트레이드오프), exit 2로 도구 차단. · 비차단: warn 경고 stderr 전부 + additionalContext 병합(Claude Code는 hook당 1 JSON 파싱). · 커밋 판정 라이브러리는 존재를 매 호출 확인하고(부재 경고를 커밋 때만 내면 고장이 오래 숨는다), dot-source 는 명령에 commit 이 있을 때만 한다 — 두 검사의 커밋 판정(`git\s+…commit\b`)이 참이면 명령에 commit 이 반드시 있어 이 조건은 그 판정의 상위 집합이다. · [이벤트 로깅] lib 함수·얇은 래퍼는 무수정(골든 격리 유지), 로깅은 디스패처 수준에서 결과 객체로 수행한다. 실패는 전면 격리(검사 판정 무영향).

## §10 block-plan-write: plan.md 를 대상으로 하는 쓰기 명령 차단

```powershell
# block-plan-write: plan.md 를 대상으로 하는 쓰기 명령 차단
```

**왜 차단인가.** `plan.md` 는 `.gitignore` 대상이라 잘못 쓰면 **`git show` 로 복구할 수 없다.** 2026-09-09 회차 50 이 Deferred 절을 python 으로 교체하다 `s.index("## Deferred / Follow-up")` 가 Goal 문단의 **인용 문자열**을 먼저 잡아, 그 지점부터 Progress Log 직전까지를 통째로 지웠다 — 파일이 29줄만 남았다. 그 상태로 커밋 두 개가 지나갔다: 절이 사라지자 「등재 마커 실재」 축의 서식 게이트가 `DEFERRED_SECTION_RX` 실패로 **아무것도 안 본 채 exit 0** 을 냈고, `require-task-checkbox` 도 체크박스를 못 읽어 통과했다. **경고로는 부족하다** — 자율 루프가 경고를 보고도 진행하면 같은 유실이 반복되고, 그 유실은 되돌릴 수단이 없다.

**`guard-write` 가 아니라 여기인 이유.** `guard-write` 는 `Write|Edit|MultiEdit|NotebookEdit` 매처라 **스크립트 경로를 원리상 보지 못한다.** 사고 명령은 `Bash` 도구의 python 인라인이었다. 대장의 처방 후보가 hook 을 잘못 지목했고 회차 51 계획이 정정했다.

**판정은 「쓰기 구문의 대상 인자가 `plan.md` 인가」 하나다.** 초안은 *"명령에 `plan.md` 언급 ∧ 쓰기 신호 존재"* 의 논리곱이었는데, 그러면 `sed -i '/plan.md …/d' docs/plans/deferred.md` 가 걸린다 — 쓰기 대상은 `deferred.md` 인데 패턴 문자열에 `plan.md` 가 있다. **대장에 리터럴 `plan.md` 가 20회 있고**, 그 줄을 지우는 것이 정상 작업이다(계획 리뷰 BLOCKER).

**변수 역참조가 필요하다.** 사고 명령의 형태가 `p='plan.md'` → `open(p,'w')` 라 `open()` 의 첫 인자는 식별자였다. 리터럴만 매치하면 **재현 케이스가 그대로 샌다.** `Invoke-WarnDangerousAssignment` 가 쓰는 `$assigned` 해시 방식을 그대로 쓴다.

**대상 특정 8종** — ⓐ `open(…, 'w'|'a')` 의 첫 인자 ⓑ `>`·`>>` 의 대상(따옴표로 감싼 경로는 공백이 있어도 하나로 읽는다) ⓒ `sed -i` 의 **마지막 위치 인자**(패턴 안은 대상이 아니다) ⓓ `Set-Content`·`Out-File`·`Add-Content`·`tee` 의 대상 ⓔ `cp`·`mv` 의 마지막 인자 ⓕ `Copy-Item`·`Move-Item`·`Rename-Item`(ⓔ는 별칭 텍스트만 매치한다) ⓖ `[System.IO.File]::WriteAll*`·`AppendAllText` 의 첫 인자 ⓗ pathlib `Path(…).write_text`·`write_bytes` 와 `Path(…).open('w'|'a')` 의 `Path` 인자(모드 없는 `open()`·`read_text` 는 읽기라 통과).

**대상 판정은 「경로 구분자 뒤 `plan.md` 로 끝나는 인자」다(2026-11-07 미탐 보완)** — 처음 판은 `plan.md`·`./plan.md` 꼴만 막아 `../plan.md`·절대경로·백슬래시 경로가 샜는데, 문서(`plan/SKILL.md` Step 5)는 스크립트 쓰기 전부를 막는다고 적었다. 구분자는 `[\\/]` 로 둘 다 받는다. gitignore 아닌 추적 파일 `evals/fixtures/minimal-repo/plan.md` 도 함께 막히지만 그것을 스크립트로 쓰는 코드가 없고 Edit 로 고칠 수 있다.

**임시 폴더의 픽스처 `plan.md` 도 셸 명령으로는 쓰지 못한다 — Temp 면제를 두지 않는다(2026-11-20 사용자 결정)** — 골든·재현용 픽스처를 임시 폴더에 만들 때 막히는 마찰(14일 로그 `block-plan-write` 31건 중 Temp 꼴 3줄)을 풀려고 Temp 대상 면제를 넣었다가 뺐다. 면제는 hook 이 명령 문자열만 보고 그 쓰기가 실제로 어느 파일에 닿는지를 실행 전에 맞혀야 성립하는데, 그 답은 hook 이 다 알 수 없는 둘(셸이 명령을 읽는 방식 · 파일시스템 상태와 Git Bash 의 경로 해석)에 달려 있다. 완료 리뷰가 열한 번 연속으로 레포나 Temp 밖 쓰기가 면제를 받는 새 꼴을 재현했다 — `cd`·변수 추론, 따옴표 뒤 꼬리, 같은 명령의 링크 생성, 굽은 따옴표, heredoc 본문 따옴표, Temp 에 미리 있는 junction·하드링크·Cygwin식 심링크(system 속성 쿠키 파일·`.lnk`)·`plan.md.exe`. 한 꼴씩 막는 방식은 끝을 보장하지 못해 면제 자체를 없앴다. 대신 차단 메시지가 통과 방법을 준다 — Write 도구로 그 경로에 쓰거나(쓰기 hook 넷이 Temp 의 `plan.md` 를 통과시킨다), 쓰는 코드를 Write 도구로 만든 스크립트 파일 안에 두고 그 파일을 실행한다(이 검사는 명령 문자열만 본다). 대상 판정(`Get-ShellWriteHits` 와 대상 정규식)은 면제를 넣기 전 그대로다 — 면제 작업 중에 얹은 미탐 보완(리다이렉트 낱말 읽기 · 따옴표 없는 대입 수집)은 앞 판이 막던 꼴을 놓치는 회귀를 세 번 냈고(완료 리뷰 13·14·15차), 요청에 없던 변경이라 전부 되돌렸다. **한계** — 가르지 못하는 꼴: `cp <다른 곳>/plan.md .` 처럼 이름이 `plan.md` 인 원본을 폴더로 복사·이동하는 명령과 언어 API · `open(file=…, mode='w')` 키워드 인자 · `'plan' + '.md'` 로 이름을 조립하거나 글롭(`pla?.md`)으로 숨기는 꼴 · `tee` 의 둘째 대상 · 검사 대상 밖 명령 `dd of=`·`install`·`rsync`·`xargs` · 8.3 짧은 이름(`PLAN~1.MD`) · PowerShell 이 파이프로 들어온 객체의 `PSPath` 를 경로에 묶는 꼴(`Get-Item <레포>/plan.md | Set-Content -Value x`) · 이름 끝의 점·공백(`plan.md.` — Windows 가 뗀다) · 드라이브 상대 `C:plan.md` · `>&`·`>|` 리다이렉트와 줄 연속 뒤 대상 · 따옴표 조각을 이어 붙인 대상(`./"plan.md"` · `""plan.md`) · 따옴표 없이 대입한 변수 대상(`P=plan.md; echo x > $P`) · 리다이렉트 대상 따옴표 안의 명령 치환(`> "$(true >plan.md)"`) · 대상에 `;`·`>`·`<` 가 바로 붙은 꼴(`>plan.md;ls` · `>plan.md>/dev/null` · `>plan.md<a.txt`) · 따옴표 조각 뒤 맨 글자(`"a"/plan.md`) · 명령 치환 대상(`> $(echo plan.md)`).

**단어 경계를 두는 이유** — `plan-template.md`·`docs/plans/deferred.md`·`myplan.md`·`plan.md.bak` 이 부분문자열로 걸리면 정당한 작업이 막힌다. 회차 51 자신이 앞의 두 파일을 다 다뤘다.

**한계 — pathlib 은 호출식 안의 인자만 본다.** `p = Path('plan.md')` 뒤 `p.write_text(…)` 처럼 변수를 거치면 못 본다 — `$assigned` 는 문자열 대입만 기록한다.

**읽기는 막지 않는다** — `grep`·`cat`·`sed -n`·`awk`, 그리고 **`plan.md` 를 읽어 다른 파일로 내보내는 형태**(`head -12 plan.md > other.txt`)까지 통과한다. 오차단이 나면 실측·조사 자체가 막힌다.

**리다이렉션 토큰은 대상 인자가 아니다** — `2>&1` 은 `&` 에서 세그먼트가 갈려 `2>` 가 마지막 토큰이 되므로 ⓒ~ⓕ 는 `^\d*[<>]` 토큰을 뺀 마지막 인자를 본다(2026-10-13 실해: `sed -i … plan.md 2>&1 | head` 가 통과해 plan.md 를 고쳤다).

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 변수 대입 기록 — 이름을 거쳐 지시하는 형태를 역참조한다(§10). · 인자가 plan.md 를 가리키는가 — 리터럴이거나 값이 plan.md 인 변수 이름이거나(§10). · ⓐ open(…,'w') 의 첫 인자 · ⓑ 리다이렉션 대상. · ⓑ 는 데이터 싱크 heredoc 본문을 걷은 명령을 본다 — 본문 속 `> plan.md` 는 실행되지 않는 문자열이다. · ⓐ·[System.IO.File] 는 원문을 본다 — 싱크 본문의 open(w) 는 뒤에 실행될 수 있어 걷으면 차단 범위가 준다(§16). · ⓒⓓⓔⓕ 쓰기 동사는 **세그먼트의 첫 실효 토큰일 때만** 본다 — 어디에 있든 찾으면 · `grep -n 'Copy-Item' plan.md` 같은 조회가 막힌다(완료 리뷰 BLOCKER). · 리다이렉션 토큰은 인자가 아니다 — `2>&1` 의 & 에서 세그먼트가 갈려 `2>` 가 마지막 토큰이 된다 · PowerShell 은 named parameter 가 표준이라 -Path 계열 값을 먼저 읽는다.

## §11 최상위 구분자 분리(따옴표 인식)

단순 `-split` 는 **따옴표 안의 구분자에서 쪼개** 인용이 깨진다. `sed -i "s|a|b|" plan.md` 를 `|` 로 나누면 마지막 조각의 첫 토큰이 `"` 가 되어, 쓰기 동사를 첫 실효 토큰으로 판정하는 `block-plan-write` 가 이 형태를 놓쳤다(회차 51 실측 — 쓰기 32형태 중 유일한 MISS). 그래서 정규식이 아니라 **문자 단위 상태 스캔**으로 인용 구간을 지나며 나눈다. 개행도 최상위 구분자다 — 아니면 둘째 줄의 명령이 `^` 앵커 패턴을 벗어난다.

**`$PsQuoting`** — PowerShell 도구 입력이면 `\` 를 이스케이프로 보지 않는다. bash 규칙으로 읽으면 드라이브 루트를 큰따옴표로 감싼 인자(`"C:\"`) 뒤에 `;` 로 이어 붙인 파괴 명령에서 `\"` 가 인용을 열어 둔 채로 남아 `;` 분리가 안 되고, echo 스트립이 뒤 명령까지 지워 `exit 0` 이었다(회차 44 실측 — PowerShell 에서 `"C:\"` 는 닫힌 문자열이다). PowerShell 의 큰따옴표 안 이스케이프는 백틱이므로 그쪽을 대신 소비한다.

**분기별 근거** — 작은따옴표 안은 bash 에서 이스케이프가 없어 다음 `'` 까지 전부 리터럴이다. 인용 **밖**의 백슬래시도 다음 문자를 이스케이프한다 — `\"` 가 인용을 열어 구분자 분리를 깨뜨리던 미탐을 그 분기가 막는다.

**의도적 복제** — 이 함수는 `block-destructive.ps1` 과 `guard-bash.ps1` 두 곳에 같은 본문으로 있고, `guard-bash.ps1` 쪽 정의 위에는 그 사실을 적은 주석이 없다(여기가 정본이다). `block-destructive` 는 `AGENTS.md` 「DO NOT」의 마지막 방어선이라 **외부 파일 의존을 만들지 않는다** — 공유 모듈로 빼면 dot-source 실패 시 차단이 통째로 사라지고 그 경로를 재는 것이 없다. 복제의 드리프트는 `check-harness-consistency.py` 의 「복제 사본 동기」 축이 잡는다.

**분해·스트립 결과는 한 명령 안에서 캐시한다(`Get-TopLevelSegments`·`Get-HeredocSinkStripped`)** — 검사 열셋 중 넷 이상이 같은 명령을 `Remove-HeredocDataSink` 뒤 `Split-TopLevel` 로 다시 나눠, 데이터 싱크가 아닌 12KB heredoc(`python - <<EOF`) 하나에 큰 입력 분해가 다섯 번 돌았다. 캐시 뒤 한 번이고, 콜드 첫 실행 중앙값이 851→790ms 다(2026-11-14 교대 9회 — 체인 run_dc17831b plan 1). 키는 (모드, 입력) 이고 비교는 서수(대소문자 구분)다 — PowerShell `@{}` 는 대소문자를 무시해 `Rm` 과 `rm` 이 한 칸이 된다. 캐시 값은 파이프라인으로 펼쳐 돌려주므로 호출자는 새 배열을 받는다 — `Remove-DataQuotes` 가 `$segs[$i]` 를 제자리에서 덮어도 다음 검사의 입력은 바뀌지 않는다. **함수 본문이 아니라 호출부를 바꾼 이유** — 본문을 고치면 위 복제 사본 축이 block-destructive 까지 번진다.

## §12 셸 접두어를 벗긴 토큰 배열

`Get-EffectiveTokens` 는 세그먼트를 토큰으로 쪼갠 뒤 **셸 접두어**(`sudo`·`time`·`nohup`·`env`, 그리고 `VAR=값` 형태의 일회성 환경 대입)를 벗기고 **그 뒤부터**를 돌려준다. 첫 원소가 곧 진짜 명령이고, 나머지가 인자다. 실효 토큰이 없으면 빈 배열이다.

**세 검사가 같은 판정을 쓴다** — `warn-global-find`(첫 토큰이 `find` 인가) · `warn-dangerous-assignment`(첫 토큰이 삭제 계열인가) · `block-plan-write`(첫 토큰이 쓰기 동사인가). 회차 52 이전에는 이 네 줄이 세 곳에 복제돼 있었고, 그중 한 곳만 `[A-Za-z_]\w*=` 로 적고 둘은 `[A-Za-z_][A-Za-z0-9_]*=` 로 적어 **같은 판정이 다른 표기로 갈려 있었다**(등가이긴 하나, 한쪽을 고칠 때 나머지가 따라가지 않는 구조다).

**「첫 실효 토큰만 본다」가 이 판정의 핵심이다** — 동사를 세그먼트 어디서나 찾으면 `grep -n 'Copy-Item' plan.md` 같은 조회가 막힌다(회차 51 완료 리뷰 BLOCKER).

## §13 판정 데이터·문면 외부화와 로드 실패 격리

`warn-external-ops` 의 판정 패턴(`externalOps` 14 · `localOps` 6)과 경고 문면은 `rules/external-ops.json` 이 정본이다. **순수 데이터라 hook 스크립트에 두지 않는다** — 그것이 `guard-bash.ps1` 을 문서 예산 상한 위로 밀어 올렸고, 「상한을 올리는 것은 처방이 아니다」이므로 데이터를 내렸다.

**경고 문면은 승인 갈래 둘로 나뉜다(2026-10-17 권한 개정).** push·merge·`gh pr create`·`gh pr comment`·`gh pr merge` 는 `"approval": "context"` 로 표시하고 「승인된 plan·발동된 스킬 안이면 묻지 않고 진행 · 그 밖의 일반 작업이면 승인」 문구(`contextBody`)를 단다. 태그·릴리즈·배포는 「plan·스킬 안에서도 승인」 문구(`alwaysBody`)를 단다. **목록에서 빼지 않은 이유는 hook 이 plan·스킬 맥락을 모르기 때문이다** — 빼면 일반 작업의 push 경고까지 사라진다. 같은 세그먼트의 `--help` 는 `--dry-run` 처럼 조회로 보아 경고하지 않는다(`gh release create --help` 오탐).

**로드 실패는 그 검사만 건너뛴다.** `Invoke-WarnExternalOps` 는 디스패처 안의 **함수**이므로 `catch` 에서 `exit` 을 쓰면 안 된다 — PowerShell 의 `exit` 는 함수 스코프를 무시하고 프로세스 전체를 즉시 종료하며, 디스패처의 `try { & $c.fn $data } catch {…}` 로도 가로채지지 않는다. 그러면 `require-task-checkbox`·`block-plan-write` **차단 게이트까지 함께 꺼진다**. 그래서 종료 수단은 `return New-HookResult` 다. 같은 자리의 구 가드(`guard-commit-secrets` 부재 시 `exit 0`)는 6검사 전부를 끄는 형태이며, 이 가드는 그것을 답습하지 않는다.

**`-ErrorAction Stop` 이 없으면 `catch` 가 걸리지 않는다.** `Get-Content` 의 파일 부재는 non-terminating error 라 `try/catch` 를 그냥 지나가고, `$ops` 가 `$null` 이 되어 루프가 0회 돌고 **조용히 통과**한다. 회차 52 의 골든 EOJ1 이 그 침묵을 red 로 잡았다.

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 셸 구분자(&&·;·|·개행)로 세그먼트를 나눠 세그먼트별로 판정(다른 세그먼트의 --dry-run 텍스트가 앞 경고를 삼키지 않게). · 조회성 세그먼트(실제 반영 아님)는 건너뛴다 — 같은 세그먼트의 dry-run·help 만 인정한다. · 외부 작업 판정에 넘기는 것은 `$cmd` 가 아니라 `$scanCmd` 다(근거는 §7 인용의 문단 끝).

**검사 범위(코드 구획 제목에서 옮김 — 2026-10-17)**: warn-external-ops 는 외부·비가역 작업(push·merge·gh pr — plan·스킬 안이면 진행 / tag·gh release·배포 — 항상 승인)·로컬 비가역(reset --hard 등) 경고 를 본다.

**승인된 plan 회차가 진행 중이면 `approval: context` 군(push·merge·PR 생성·코멘트·병합) 경고를 내지 않는다(2026-11-14 — 체인 run_dc17831b plan 1)** — 그 군은 「승인된 plan·발동된 스킬 안이면 묻지 않고 한다」는 작업이라, 회차 안에서는 경고가 아무것도 바꾸지 않고 소음만 됐다(2026-11 hook-events — warn-external-ops 경고 2,172건 중 스킬·plan 안 정상 push·PR 약 1,360건, 코디네이터 집계). 판정은 `scripts/plan-round.ps1` 의 `Test-ActivePlanRound` 다 — cwd 위로 찾은 `plan.md` 에 `> 승인: <날짜>` 가 있고 `> 완료: <날짜>` 가 없거나 그 날짜가 오늘이면 진행 중이다(push 는 회차 끝 push 전 확인 뒤라 완료 기록이 이미 있다). 파일만 보므로 낡은 세션 마커에 속지 않고, 어제 끝난 회차·승인 전 초안은 그대로 경고한다. **`None` 군(tag·release·배포)과 `localOps`(워킹트리 폐기)는 늘 경고한다** — 승인 범위 밖이거나 되돌릴 수 없는 작업이다. 한 명령에 두 군이 섞이면 전부 경고한다. plan 탐색(`Find-SinglePlanUpwards`·`Test-WorktreeGitFile`)도 같은 파일로 옮겨 guard-write·post-write-checks 가 사본 없이 쓴다. **그 파일이 없으면 커밋 명령을 막는다** — task 체크박스 게이트가 plan 을 못 찾아 통과시키면 설치 손상이 차단 게이트를 끈다(§18 의 커밋 판정식 부재와 같은 처리).

**worktree 와 실행 마커(2026-11-24).** 생략 판정은 `Find-SinglePlanUpwards` 대신 `plan-round.ps1` 의 `Find-RoundPlan` 을 쓴다 — 시작점에서 plan 을 못 찾고 위에 worktree `.git` 파일(`gitdir: <본>/.git/worktrees/<이름>`)이 있으면, worktree 루트 기준 상대 경로를 본 레포 루트에 붙인 자리에서 다시 찾고, 없으면 worktree 루트의 부모에서 위로 찾는다(`<하니스 루트>/.claude/worktrees/<이름>` 배치). 그리고 그 세션의 `loop-continue` 실행 마커(`~/.claude/.state/loop-continue/<sid>.active`)가 있으면 plan 을 못 찾아도 생략한다. 왜: 생략 도입(11-14) 뒤에도 context 군 경고가 77건 남았고 63건이 병렬 그룹 worktree 의 `git merge --ff-only` 였다 — plan 은 gitignore 라 worktree 에 없고, 탐색이 worktree `.git` 파일에서 멈췄다. push 14건은 모노레포 루트·plan 밖 cwd 에서 났다(사용자 답 「실행 중엔 생략」). 공용 `Find-SinglePlanUpwards` 는 커밋 체크박스 게이트·G4·worktree 위임 경고도 써서 바꾸지 않는다. **인터프리터 표준입력 heredoc 본문(`python -`·`node -` 등 `<<` 앞이 python·py·node·ruby·perl)도 이 검사에서 뺀다** — 본문은 셸 명령이 아니라 프로그램 텍스트라 문자열 속 `git push` 가 경고를 냈다(2026-11-24 이벤트 로그 집계 스크립트). 셸(`bash <<`)의 본문은 그대로 잰다. 차단 검사의 heredoc 처리는 바꾸지 않았다.

## §14 완료 커밋 제목 판정

완료 커밋은 **제목(첫 줄)** 이 `{유형}: T<N> — …`(글로벌 「Git」 의 다섯 유형 · 회차 44 정본) 또는 구형 `T<N>: …` 일 때만 판정한다 — 본문이나 괄호 안의 `T<N>` 언급으로 오탐하지 않기 위해서다.

**종전 정규식은 구형만 받아 사문화돼 있었다** — 최근 40커밋이 전부 신형이라 게이트가 한 번도 발화하지 않았다(회차 44 실측).

`-m "$(cat <<'EOF' … EOF)"` 형태는 **첫 줄이 heredoc 여는 줄이라 제목이 아니다** — 그다음 줄이 제목이다(회차 44 실측 미탐).

**`-m` 밖의 제목도 읽는다**(`Get-CommitMessage` — 메시지 전문을 돌려주고 체크박스 검사는 그 첫 줄을 제목으로 쓴다) — `-F <파일>` 은 그 파일 첫 줄, `-F -` 는 같은 명령에서 commit 여는 줄을 가진 heredoc 본문 첫 줄이나 here-string 본문 첫 줄, PowerShell `-m @'…'@` 는 here-string 본문 첫 줄이다. 종전에는 `-m` 만 읽어 `-F` 커밋이 체크박스 검사를 조용히 건너뛰었다(2026-10-08 실해 — T 완료 커밋 6개). **플래그 위치는 heredoc·here-string 본문을 걷은 명령의 commit 세그먼트에서만 찾고 값은 원문에서 읽는다** — 원문 전체에서 찾으면 본문 속 ` -m 이면` 같은 문장이나 앞 명령의 `grep -F` 를 플래그로 잡는다. `-F` 경로는 `git -C` → cwd 기준이고 Git Bash 의 `/tmp`·`/c/…` 를 `%TEMP%`·`C:\…` 로 바꾼다. **경로의 `$NAME`·`${NAME}` 는 같은 명령 안의 `NAME="…"`·`NAME='…'`·`NAME=값` 대입으로 펼치고(`Expand-ShellPathVars` — 못 푼 `$` 가 남으면 못 읽은 것으로 본다), 같은 명령의 `cat > <그 경로> <<'X'` 본문이 있으면 파일 대신 그 본문을 메시지로 받는다** — 2026-11-21 Karina 체인 plan 3 에서 `S="<scratchpad>"; … git commit -F "$S/msg.txt"` 가 13회 「제목을 읽지 못해」 로 체크박스 검사를 건너뛰었다(역슬래시 차단이 heredoc `-m` 을 막아 `-F` 로 몰리는 흐름 · 골든 RF18~21). **대입에 없는 이름은 환경변수 다섯(`TEMP`·`TMP`·`HOME`(없으면 `USERPROFILE`)·`USERPROFILE`·`LOCALAPPDATA`)으로 풀고, 맨 앞 `~` 는 `HOME` 으로 펼치며, 대입 값 안의 `$X` 도 앞선 대입·그 다섯으로 푼다(2026-11-22 미탐 보완 · 골든 RF22~29)** — implement 규칙대로 `git commit -F "$TEMP/karina-plugin/scratch/commit-tN.txt"` 를 낸 세션에서 「제목을 읽지 못해」 가 13회 나 체크박스 검사가 한 번도 돌지 않았다. 목록 밖 이름(`$PATH` 등)은 풀지 않는다 — 환경변수 하나로 안전 hook 판정이 바뀌는 범위를 늘리지 않는다(`docs/decisions.md` 2026-11-15 `TMPDIR`). 대입은 펼칠 문자열보다 앞에 놓인 것만 쓴다 — 뒤 대입은 쓰는 시점의 셸에 아직 없다. **실행되지 않을 수 있는 대입은 풀지 않는다 — 대입 앞 구간(heredoc 본문·따옴표 문자열을 지운 것)에서 괄호·`$(`·`{}`·`if`/`while`/`until`/`for`/`case` 블록 깊이가 0 이 아니거나(키워드(`select` 포함)와 `}` 는 명령 위치 — 명령 시작·구분자·`then`/`do`/`else` 뒤 — 에서만 세어 `echo fi` 같은 인자는 깊이를 바꾸지 않고, 뒤에 공백이 오는 `{` 는 위치와 관계없이 열어 `f() { … }`·`function f { … }` 본문도 묶음으로 보며(공백 없는 `${…}`·`{a,b}`·`{1..3}`·`x{,.bak}` 는 변수·중괄호 확장이라 한 낱말 — bash 도 공백이 붙은 `{` 만 묶음 예약어로 읽는다), `case` 안의 패턴 끝 `)` 는 괄호를 닫지 않는다 · 골든 SN-cond-case·if-echo-fi·brace-echo·func·func-kw·select·after-case·brace-var·brace-exp*·group-closed), 대입 문장의 앞 구분자가 `;`·줄바꿈이 아니면(`&&`·`||`·`|`·단독 `&`) 그 변수는 못 푼 것이다(`Test-ShellAssignUnconditional` · 2026-11-22 미탐 보완 · 골든 SN-cond-*·RF30)** — 3.54.0 펼치기가 `S=src; (S="$TEMP"); cat > "$S/X.cs"`·`false && S="$TEMP"` 의 대입을 믿어 소스 쓰기를 임시 폴더로 면제했다. 대입 바로 앞 토큰만 보면 `if false; then echo; S=…; fi` 가 새고, 앞 구간 전체의 토큰 유무로 보면 `ls | head; S=…` 가 막혀 깊이와 앞 구분자를 함께 본다. 커밋 `-F` 경로에서는 같은 판정이 그런 대입이 가리킨 파일을 읽어 내던 차단을 「제목을 읽지 못해」 경고로 돌린다(오탐 수정 — 3.54.0 전 동작). **단 펼치기 전에 `-F` 경로 원문(따옴표 제거)을 같은 명령의 heredoc `cat >` 대상 원문과 먼저 견주고, 같으면 그 본문을 메시지로 받는다(2026-11-26 미탐 보완 · 골든 RF31~34)** — 같은 변수를 같은 꼴로 가리키면 변수 값이 무엇이든 같은 파일이라 대입이 조건부인지와 무관하다. Karina 세션 1518c748 에서 `cd X && S=… && cat > $S/msg.txt <<'MSG' … git commit -F $S/msg.txt` 가 `&&` 뒤 대입이라 펼치기가 실패해 「제목을 읽지 못해」 가 25회 났고 T12~T14 완료 커밋의 체크박스 검사가 빠졌다. heredoc 뒤에 경로 속 변수를 다시 대입하면 다른 파일을 가리킬 수 있어 원문 대조를 쓰지 않는다. **끝내 못 읽으면(변수 `-m` · 본문 없는 `-F -` · 없는 파일) 막지 않는다** — 값을 모르는 채 막으면 T 번호 없는 일반 커밋까지 막힌다. plan 파일이 있을 때만 경고하고(없는 레포에서 경고하면 소음이다), 작은따옴표 값은 치환이 없는 리터럴이라 변수로 보지 않는다.

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 돌려주는 값: 메시지 전문 문자열(2026-11-02 부터 — 그 전에는 제목만) · $null(메시지 플래그 없음 — 편집기 커밋) · $false(끝내 못 읽음 — 호출자가 경고). · 플래그 위치는 heredoc·here-string 본문을 걷은 명령의 commit 세그먼트에서만 찾고(본문 속 ` -m `·다른 명령의 `-F` 배제), · 값은 원문에서 읽는다. · 원문에서 commit 여는 줄을 가진 heredoc 본문 · here-string 본문의 첫 줄 · MSYS 경로 변환 — Git Bash 의 /tmp 는 %TEMP%, /c/… 는 C:\… · 메시지 값이 작은따옴표면 치환 없는 리터럴이라 그대로 읽고, 값이 변수(`$X`·`${X}`)면 값을 알 수 없어 `$false` 다.

## §15 미완료 마커 매칭

미완료 마커 `[ ]`·`[/]`·`[-]`·`[~]` 와 해당 task 번호를 함께 본다. 불릿은 작성 게이트의 불릿 집합 정본 `$planBulletRx`(`guard-write.ps1` — `-`·`*`·`+`·번호 `1.`·`1)`)의 사본으로 받고, 템플릿 정본의 하위 항목 `- [ ] **T<N>-<M>**`(볼드)도 받는다. **완료는 `[x]`·`[X]` 뿐이다** — 집합은 작성 게이트 `$planTaskRx` 와 같고, 종전에는 `[ ]`·`[/]` 만 보아 `[-]` 가 남은 task 의 완료 커밋이 통과했다(미탐 보완 — 2026-11-06 임시 레포 실측). 불릿도 종전에는 `-`·`*` 만 보아 `1. [ ] T3`·`+ [ ] T3` 이 남은 T3 완료 커밋이 통과했다 — 2026-11-13 하니스 검토가 잡아 사본으로 바꿨다(미탐 보완 · 사본은 「복제 사본 동기」 축의 불릿 정규식 묶음).

**코드 펜스 안은 보지 않는다** — 매칭 전에 `$planFenceRx`(펜스 규칙 정본 `loop-continue-rationale.md`「§4 미완 판정식과 plan 탐색」 · `check-plan.ps1` 과 같은 판정)로 펜스 구간을 지운다. plan 에 서식 예시로 실은 `- [ ] **T3-9**` 가 실제 task 완료 커밋을 막던 오탐을 닫는다(오탐 수정). 리터럴은 네 hook 의 사본이고 「복제 사본 동기」 축이 잰다.

**T<N> 완료 커밋의 대상은 T<N>-1…T<N>-k 전부라 하나라도 미완료면 차단한다**(회차 44 D2). `T$taskNum(-\d+)?\b` 라 **T1 이 T10 을 오매치하지 않는다.** **하위 ID 완료 커밋(`기능: T4-1 — …`)은 그 줄만 본다** — 제목 정규식이 `T(\d+)` 이던 판은 `T4-1` 의 `-` 를 제목 구분자로 먹어 T4 로 읽었고, 미완 검사가 형제 `T4-2` 에 걸려 하위 항목 단위 커밋을 막았다(2026-11 hook-events 「기능: T4-1 —」 차단 · 체인 run_dc17831b plan 1). 이제 제목에서 `T(\d+(?:-\d+)?)` 로 하위 ID 를 통째로 잡고, 하위 ID 면 `T4-1(?![\w-])` 로 그 줄만(`T4-10` 은 아니다), 상위 ID 면 종전대로 모든 하위 줄을 본다. 같은 제목 정규식의 사본이 `guard-task-audit.ps1` 에 있어 함께 바꿨고, `skills/plan/scripts/check-plan.ps1` 의 사본은 커밋을 task 단위로 묶는 용도라 `T4-1` 을 T4 로 읽는 것이 맞아 두었다.

**차단 안내는 「Edit 로 [x] → 별도 호출로 commit」 이다** — 종전 안내의 두 번째 해결책(`CLAUDE_HARNESS_QUICK` 을 Claude Code 시작 전에 설정)은 세션 재시작이 필요해 루프 안에서 쓸 수 없었고, 실제 막힘 다수는 편집과 commit 을 한 명령에 묶어 hook 이 편집 전 plan 을 본 형태였다. 우회 변수 동작 자체는 남긴다.

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: 단일 plan 파일 상향 탐색의 시작점 — plan 위치는 루트 plan.md 하나다. · 끝내 못 읽음 — 막지 않고, plan 이 있을 때만 알린다(QUICK 이면 검사 전체를 건너뛴다) · require-task-checkbox의 단일 plan 파일 상향 탐색 헬퍼(래퍼·디스패처 공유).

## §16 heredoc 본문이 분할을 깨뜨린다

`Split-TopLevel` 은 heredoc 을 모른다 — 그 본문의 `;`·`|` 를 최상위 구분자로 잘라, 쪼개진 조각의 첫 실효 토큰이 heredoc **본문의 단어**가 된다. 그러면 쓰기 동사 판정이 그 자리에서 발화해 **정상 명령이 막힌다**(2026-09-10 실측: `cat <<'EOF' > notes.md` / 본문 `hello; cp notes.md plan.md` / `EOF` 가 `exit 2`. 대상은 `notes.md` 인데 `;` 뒤 조각이 `cp … plan.md` 로 섰다).

**데이터-싱크만 스트립한다.** `cat` + `>` 리다이렉트 또는 `tee` 로 가는 본문은 **기록될 데이터라 실행되지 않으므로** 여는 줄만 남기고 지운다. `bash`·`psql` 같은 **실행자로 가는 본문은 보존한다** — 허용목록 방식이라 모르는 명령은 보존이 기본이고, 그러지 않으면 미탐이 생긴다.

**싱크 판정은 여는 줄의 마지막 최상위 세그먼트로 하되 heredoc 을 받는 세그먼트(`<<` 를 가진 조각)가 `cat`·`tee` 일 때만이고, 대상이 실행 가능 스크립트(`.sh`·`.py`·`.ps1` 등)면 스트립하지 않는다** — `mkdir … && cat > f <<EOF` 도 싱크이고, `cat > run.sh` 본문은 뒤에 실행될 수 있다. 받는 세그먼트 조건은 `bash <<EOF | tee log` 처럼 마지막 조각만 `tee` 인 실행 본문을 데이터로 지우던 미탐을 막는다(2026-10-17 계획 리뷰 실측) — 마지막 세그먼트 판정에 조건을 하나 더할 뿐이라 종전(마지막 세그먼트) 판정보다 싱크가 늘지 않는다. block-plan-write 는 ⓑ 리다이렉션 검사만 스트립한 명령을 보고 ⓐ `open(w)`·`[System.IO.File]` 는 원문을 본다 — 파일로 쓰고 실행하는 형태를 놓치지 않으려는 것이고, 데이터 싱크 본문 속 `open('plan.md','w')` 까지 막히는 오탐은 수용한다(2026-10-13 D5).

**`block-destructive.ps1` 의 같은 스트립을 복제 이식했다.** 그쪽은 함수가 아니라 최상위 인라인 코드라 판정 블록은 「복제 사본 동기」 축의 함수 본문 대조(`_ps_function_body`)가 잡지 못하고, **정규식 리터럴만** 그 축의 리터럴 묶음(`$heredocRx` ↔ `$script:HeredocBlockRx`)이 잰다. 그래서 이쪽은 별도 함수 `Remove-HeredocDataSink` 로 두었다 — `Split-TopLevel` 본문에 넣으면 그 축이 두 파일의 갈림으로 읽는다. **`block-destructive.ps1` 사본은 종전 판정(여는 줄이 `cat`·`tee` 로 시작)을 유지한다** — 위 마지막 세그먼트·받는 세그먼트·실행 확장자 판정은 이쪽에만 있어 두 판정이 갈리고, 정규식 리터럴은 같아 그 축은 갈림을 잡지 않는다.

**앞 명령이 붙은 싱크를 새로 인정하는 개정은 철회했다(2026-10-18)**: `N=x.md && cat > "$N" <<'EOF'` 처럼 앞 명령이 붙은 데이터 본문(릴리즈 노트 속 force push 예시)을 block-destructive 가 막는 오탐과, 이쪽에서 싱크 뒤에 명령이 이어진 꼴(`cat > notes.md <<'EOF' && echo done`)의 오탐을 고치려 했다. 그러나 싱크를 넓히는 판정은 완료 리뷰 다섯 차례 동안 매번 같은 명령 안에서 본문을 실행하는 bash 구성(`cat >>`·`2>&1 | bash`·`>(bash)`·tee 다중 인자·한 줄 heredoc 둘·따옴표 안 `<<EOF`·`bash x.*`·`git -c alias…'!sh y.md'`·`${X@P}` 전개·앞 줄 `trap`)을 새로 통과시켰다 — 이름·문법 허용목록 어느 쪽도 bash 의 전개·트랩·함수를 원리상 닫지 못한다. 차단 hook 은 종전 판정보다 덜 막으면 안 되므로 받는 세그먼트 조건(미탐 보완)만 남기고 되돌렸다. 두 오탐은 남으며, 파일 내용은 Write 도구로 쓰면 피한다. 다시 시도하려면 이 목록부터 골든으로 세운다.

**스트립 함수는 둘이고 합치지 않는다** — `Remove-HeredocDataSink`(실행 판정)와 `Remove-HeredocBodyForJudge`(커밋 판정 전용). 정규식은 같고 묻는 것이 다르다 — 대조표는 `commit-secrets-rationale.md`「§3a 커밋 판정에서 heredoc 본문을 빼는 이유」가 정본이다.

**코드에서 옮긴 주석(2026-10-17 — 예산 처방 ③ 이동)**: `block-destructive.ps1` 의 같은 스트립을 복제 이식했다(그쪽은 최상위 인라인 코드라 「복제 사본 동기」 축이 정규식 리터럴만 잰다). · 싱크 판정은 마지막 세그먼트로 하되 heredoc 을 받는 세그먼트가 `cat`·`tee` 일 때만이고, 스크립트(.sh·.py 등)로 쓰는 본문은 걷지 않는다.

## §17 데이터 명령의 따옴표 문자열

```
    # 데이터 명령 세그먼트의 따옴표 문자열 스트립 — 근거는 `rules/bash-guard-rationale.md` §17
```

외부 작업 경고는 세그먼트 텍스트에 `git push`·`gh pr merge` 같은 이름이 있으면 발화한다. 그래서 `git grep -l 'gh pr merge'`·`rg "git push" docs` 처럼 **명령 이름을 검색 패턴·인자 값으로 쓰는 조사 명령**에도 경고가 떴다(2026-10-17 계획 체인 전체 약 17회). §7 의 메시지성 값 스트립은 `-m`·`--body` 같은 플래그 값만 걷어 이 꼴을 덮지 못한다.

**걷는 것은 데이터 명령(`dataCommandRx` — grep·rg·echo·printf·`git grep`·`git log` 등) 세그먼트의 따옴표 문자열뿐이고, 셋이 모두 참일 때만이다** — ① 따옴표 안에 `$(`·백틱이 없다(명령 치환은 실행된다) ② 표준출력 리다이렉트가 없다 — 리다이렉트마다 대상을 보고, 대상이 `/dev/null`·`$null`·`NUL` 인 것만 뺀다(줄 끝 `2>/dev/null` 이 앞의 `> deploy.sh` 를 가리지 않게 — 2026-10-18 완료 리뷰) (`2>`·`2>&1`·`>/dev/null` 은 세지 않는다 — 파일로 쓴 문자열은 뒤에 실행될 수 있고, `.git/hooks/pre-push` 처럼 확장자가 없는 실행 파일도 있어 null 장치 밖의 대상은 확장자로 가르지 않는다) ③ 출력이 파이프로 이어지면 받는 쪽도 전부 데이터 수신자(`dataReceiverRx` — head·wc·sort 등)다. 남는 사각: 단어에 붙은 숫자(`"…"2>f`·`x2>f`)는 bash 에서 표준출력 리다이렉트인데 판정은 fd 번호로 읽어 걷는다 — 부자연스러운 입력이고 경고 전용이라 수용했다(2026-10-18 완료 리뷰).

**허용목록이고 차단목록이 아니다** — 셸 이름을 막는 방식은 `| sudo bash`·`| /bin/sh`·`| xargs sh -c`·`| ForEach-Object { iex $_ }` 를 놓친다(2026-10-17 계획 리뷰 2R). 모르는 명령·모르는 수신자는 걷지 않아 그대로 경고한다. `bash -c "…"`·`ssh host "…"` 는 데이터 명령이 아니라 대상 밖이다.

**`Split-TopLevel` 본문은 고치지 않는다** — 파이프 수신자를 보려면 구분자가 필요한데, 그 함수는 「복제 사본 동기」 축의 사본이라 고치면 차단 hook 까지 번진다. 대신 원문에서 각 세그먼트 뒤 문자를 따로 본다(`Remove-DataQuotes`). 세그먼트 뒤가 `&&` 아닌 `&` 면(`&>`·`2>&1 > f`·`>&2`·백그라운드) 걷지 않는다 — `&` 에서 갈린 뒤의 리다이렉트·파이프를 다시 맞춰 읽지 않고 경고 쪽으로 둔다(2026-10-17 완료 리뷰 · `grep 'x' f 2>&1 | head` 의 경고 오탐은 수용). 두 목록은 판정 데이터라 `rules/external-ops.json` 에 둔다(§13).

## §18 커밋·add 판정식은 한 파일이다

```
# git-commit-match.ps1 — git 커밋·add 명령 판정식과 커밋이 도는 레포 해석 (dot-source 전용, hook 아님) — 근거는 `rules/bash-guard-rationale.md` §18
```

**커밋 판정은 세 검사(task 체크박스 게이트 · 커밋 시크릿 · 문서 낡음)가 같은 자리에서 쓴다.** 예전에는 같은 정규식이 세 파일에 여섯 벌 있었고 동기 검사도 없었다 — 2026-09-11 에 한쪽만 고쳐 판정이 실제로 갈렸다(`guard-stale-docs.ps1` 주석). 그래서 `scripts/git-commit-match.ps1` 하나에 두고 셋이 dot-source 한다.

**옛 식은 git 전역 옵션을 `-c`/`-C <공백 없는 값>` 만 건너뛰었다.** 그래서 다음이 커밋으로 읽히지 않아 세 검사가 통째로 꺼졌다(2026-10-30 재현).

- `git --no-pager commit` · `git -P commit` — 값 없는 플래그
- `git -C "D:/Personal Project/x" commit` — 따옴표로 묶인 공백 경로(값이 `\S+` 라 공백에서 끊겼다)

새 식은 `-c`/`-C <값>` · 값을 따로 받는 긴 옵션(`--git-dir`·`--work-tree` 등) · 그 밖의 `-x`/`--xx[=값]` 플래그를 건너뛰고, 값은 따옴표째 한 토큰으로 받는다.

**끝 경계는 `\b` 가 아니라 `(?![\w-])` 다** — `\b` 는 `commit-tree` 의 `-` 앞에서도 성립해, 스테이징에 시크릿이 있으면 `git commit-tree` 에도 커밋 경고가 났다.

**디스패처는 이 파일을 상시 dot-source 하고, 없으면 `commit` 이 든 명령을 막는다(fail-closed — 판정식이 없어 커밋인지 가를 수 없으니 넓게 막는다).** task 체크박스 게이트가 이 정의로 커밋을 알아보므로, 조용히 통과시키면 설치 손상이 차단 게이트를 끈다. 커밋이 아닌 명령은 그대로 통과한다. lib 둘(시크릿·문서 낡음)의 부재는 종전대로 경고만 한다(`stale-docs-rationale.md` §2) — 그 둘은 경고 검사다.

**커밋 경로의 git 은 `Invoke-CommitGit` 하나로 띄운다(2026-11-14 — 체인 run_dc17831b plan 1)** — 네 커밋 검사가 `& git` 을 따로 불러 한 커밋 판정에 `rev-parse --git-dir` 이 두 번, HEAD 대비 unified diff 가 두 모양으로 돌았고, 어느 호출에도 시간 상한이 없어 git 이 멈추면 hook 이 60초 timeout 뒤 `onFailure: block` 으로 막혔다. 이제 (폴더, 인자) 를 키로 결과를 캐시하고(같은 뜻의 호출은 인자 모양을 하나로 맞췄다 — `-c core.quotepath=off diff --unified=0 --no-color --no-ext-diff HEAD|--cached [-- 경로]`), 호출마다 `scripts/timed-git.ps1` 의 `Invoke-TimedGit` 으로 상한(`KARINA_COMMIT_GIT_TIMEOUT_MS` 아니면 20000ms)을 건다. **한 hook 안에서 어느 호출이든 시간 초과가 나면 그 뒤 모든 검사의 호출을 바로 시간 초과로 돌려준다(「git 이 멈췄다」 는 사실만 공유 — 대기 합은 공유하지 않는다)** — 검사마다 첫 호출이 상한을 기다리던 판(30초)은 멈춘 git 앞에서 시크릿·새 주석 검사가 30초씩 기다려 64초로 hook timeout 60초를 넘겼다(완료 리뷰 재현 — 같은 회차). 공유 뒤 같은 재현이 24초이고, 상한 20초는 hook 기동·나머지 검사 몫을 남긴 값이다. 시간 초과 결과는 캐시하지 않는다. **상한은 호출당이고 검사당 합이 아니다** — 합(15초)으로 잡았던 첫 판은 경로 50개를 나열한 정상 커밋(경로마다 `ls-files`·diff)이 상한에 닿아 막혔고, 병렬 골든 부하에서는 호출 하나가 10초를 넘겨 정상 커밋이 막혔다(같은 회차 골든). **시간 초과의 처리는 검사가 정한다** — 차단 검사 둘(시크릿·새 주석)은 재시도 안내로 막아 지금(60초 뒤 차단)과 같은 결과를 빨리 내고, 경고 검사 둘(낡음·task 감사)은 건너뛴다고 알린다. 시간 초과가 아닌 실패(레포 아님·git 부재)는 종전 경로 그대로다. `timed-git.ps1` 은 디스패처가 커밋 명령일 때 커밋 라이브러리와 같은 루프로 읽어(매 Bash 호출에 읽으면 콜드 16ms) 로드 실패가 보인다. 콜드 첫 실행 커밋 판정 시간은 BASE 1200ms · HEAD 1248ms(교대 9회, 범위 겹침)로 줄지 않았다 — 호출당 `Process.Start` 와 그 파일 로드가 줄인 호출 몫을 먹는다.

## §19 커밋 검사는 커밋이 도는 레포를 본다

```
# 커밋이 도는 레포 폴더 — 근거는 `rules/bash-guard-rationale.md` §19
    # 커밋이 도는 레포(`-C`·앞선 `cd`)의 plan 을 본다 — 근거는 `rules/bash-guard-rationale.md` §19
        # 커밋이 도는 레포(`-C`·앞선 `cd`)를 스캔한다 — 근거는 `rules/bash-guard-rationale.md` §19
    # 커밋이 도는 레포(`-C`·앞선 `cd`)에서 루트를 찾는다 — 근거는 `rules/bash-guard-rationale.md` §19
```

**세 검사(task 체크박스 게이트 · 커밋 시크릿 · 문서 낡음)는 hook 입력의 `cwd` 가 아니라 커밋이 실제로 도는 레포를 판정한다.** `git -C ../B commit` 이나 `cd ../B && git commit` 은 B 에 커밋한다. `cwd` 로만 보면 두 방향이 다 틀린다(2026-10-30 재현).

- B 에 스테이징된 개인키를 놓친다 — 시크릿 차단이 꺼진다
- `cwd` 의 시크릿·미완료 task 때문에 깨끗한 B 커밋에 경고하거나 막는다

`karina:chain-plan` 코디네이터처럼 세션 폴더 밖 worktree 에 `-C` 로 커밋하는 흐름에서 실제로 생긴다.

**`Resolve-GitCommitDir` 가 정하는 순서**: `cwd` 에서 시작해, 커밋 앞에 나온 `cd`·`pushd`·`Set-Location`·`Push-Location` 대상을 차례로 결합하고, 그다음 커밋 명령의 `-C` 값을 차례로 결합한다(git 은 `-C` 여럿을 앞에서부터 잇는다). 결과 폴더가 없으면 `cwd` 로 돌아간다 — 판정할 수 없는 경로로 검사를 끄느니 종전대로 보는 편이 낫다.

`-F <파일>` 의 상대 경로도 이 폴더 기준이다 — git 은 `-C` 로 옮긴 뒤 경로를 푼다. 그래서 `Get-CommitMessage` 가 따로 하던 `-C` 결합을 지웠다(두 번 결합된다).

## §20 worktree 의 `.git` 파일은 레포 경계다

```
# worktree 의 `.git` 파일(`gitdir: …/worktrees/…`)만 레포 경계로 본다 — 서브모듈(`…/modules/…`)은 아니다 — 근거는 `rules/bash-guard-rationale.md` §20
```

**plan 상향 탐색은 `.git` 폴더에서 멈추는데, worktree 의 `.git` 은 폴더가 아니라 `gitdir: <원본>/.git/worktrees/<이름>` 한 줄짜리 파일이다.** 그래서 worktree 안 커밋이 경계를 지나 부모 레포의 `plan.md` 를 잡고, 그 plan 의 미완료 task 로 워커 커밋을 막았다(2026-10-30 재현 — `.claude/worktrees/wt1` 에서 `기능: T2 — …` 커밋이 부모 plan 의 `[ ] T2` 로 차단).

**경계로 보는 것은 첫 줄이 `gitdir:` 이고 경로에 `/worktrees/` 가 든 파일뿐이다.** 서브모듈 루트도 `.git` 파일(`gitdir: ../.git/modules/<이름>`)을 갖는데, 서브모듈에서 연 세션은 지금까지 상위 레포 plan 으로 판정돼 왔다. 그 동작은 바꿀 근거가 없어 그대로 둔다.

같은 판정이 `guard-write.ps1` 에도 있다(`write-gate-rationale.md` §25) — 두 파일의 상향 탐색이 갈리면 쓰기는 통과하고 커밋은 막히는 조합이 생긴다.

## §21 Windows Bash 도구의 역슬래시 축소

**Windows 의 Bash 도구는 명령 문자열의 역슬래시 둘(`\\`)을 bash 에 넘기기 전에 하나로 줄인다 — 작은따옴표·따옴표 heredoc 안에서도 그렇다.** 실측(2026-11-02, win32): `printf '%s\n' 'a\\b'` → `a\b`(bash 원래 동작이면 `a\\b`) · `python - <<'PY'` 안 `x = 'C:\\'` → `SyntaxError: unterminated string literal … perhaps you escaped the end quote?`. hook 이 받는 `tool_input.command` 에는 줄기 전의 `\\` 가 그대로 있어(이벤트 로그 대조) 실행 전에 그 자리를 짚을 수 있다. PowerShell 도구는 보존한다(`'a\\b' | Format-Hex` → `61 5C 5C 62`).

**트리거는 셋이다** — ① heredoc 본문(따옴표 유무 무관)의 역슬래시 둘 ② heredoc 본문을 걷은 나머지의 작은따옴표 문자열 안 역슬래시 둘 ③ 같은 나머지의 큰따옴표 문자열 안 역슬래시 넷 이상. **큰따옴표 안 둘은 대상이 아니다** — 도구가 하나로 줄인 뒤에도 bash 큰따옴표 규칙의 결과가 원래와 같다(`echo "a\\b"`·`echo "C:\\"` 실측 — 각각 `a\b`·`C:\`). 넷은 원래 둘로 남을 것이 하나가 된다.

**Windows(`$env:OS -eq 'Windows_NT'`)에서만 낸다** — macOS·Linux 는 실측하지 않았고, 축소가 도구 자체인지 Windows 의 인자 전달층인지 갈리지 않았다. `$IsWindows` 를 쓰지 않는 이유는 PowerShell 5.1 에 그 자동 변수가 없어(폴백 경로) 경고가 조용히 꺼지기 때문이다.

**트리거 ① 과, ②·③ 중 `python`·`python3`·`py` 의 `-c` 인자인 것은 차단(`exit 2`)이고, 나머지 ②·③ 은 경고다(이벤트 이름 `bash-backslash`).** 처음(v2.72.0)에는 전부 경고였다 — 문면 규칙이 3개 파일 6자리에 있었는데도 재발해(사용자 보고 — 워커 4회) 문면을 경고 hook 으로 올렸다(`skills/DESIGN.md` §5 E18). 경고로도 막지 못했다: 2026-11-11~12 Karina 체인(plan 4~11) 워커 전사에서 `\\` 가 든 Bash 명령 73회 중 65회에 경고가 붙었고, 그중 40회는 같은 세션에서 이미 경고를 받은 뒤였으며, 실제로 깨진 13회는 모두 python heredoc 이나 `python -c` 였다. 경고는 결과와 함께 와 첫 호출을 막지 못한다. 그래서 사용자 지시(2026-11-13 「차단으로 올림」)로 실해가 난 두 꼴만 차단으로 올렸다(`docs/harness-conventions.md` 「안전 임계 hook 의 차단 동작 변경」 ⑤). **그 밖(grep·sed·printf 의 따옴표 패턴)은 경고로 남긴다** — 같은 달 이벤트 로그에서 경고 273회 중 144회가 그 꼴이었는데 실해는 없었고, 따옴표 파싱이 차단 경로에 들어가면 오탐이 곧 막힘이 된다. 같은 명령을 다시 내도 통과하지 않는다.

**쓰기형 `sed`·`perl`(`-i`·`-i.bak`·`-Ei` 같은 묶음·`--in-place`)이 있는 세그먼트의 작은따옴표 문자열에 역슬래시 둘이 있으면 차단한다(2026-11-19 사용자 지시 「쓰기형만 차단」 — 비안전 차단 신설 ⑤).** 읽기형은 결과가 화면에 나와 틀리면 보이지만, 쓰기형은 줄어든 패턴이 맞지 않으면 아무 말 없이 적용되지 않거나 다른 자리를 고친다. 2026-11-14~19 전사에서 작은따옴표 `\\` 가 든 `sed -i` 가 12회(WorkTools 9 — 예 `sed -i 's/\\r\\n/\\r?\\n/g'` 는 bash 가 `\r\n` 을 받아 의도한 리터럴과 맞지 않는다) 있었다(reflect 0dbc67aa). 큰따옴표 둘은 위 이유로 대상이 아니고, 읽기형(`sed -n`·grep·printf)은 2026-11-13 기각대로 경고로 남는다. 세그먼트는 `&&`·`||`·`;`·`|`·줄바꿈으로 나누고 따옴표를 걷은 나머지에서 명령·옵션을 본다 — 파싱이 실패하면 통과시킨다(fail-open). 기존 heredoc·`python -c` 차단 판정 뒤에 둔다.

**차단 메시지는 명령이 `git commit` 이면 「Write 로 메시지 파일을 만들어 `git commit -F <파일>`」 한 줄을 더 낸다(2026-11-20)** — 14일 로그의 이 차단 41건 중 3건이 커밋 heredoc 이었고, 종전 안내(「python <파일> 로 실행」)는 커밋 본문에는 맞지 않았다.

**입력에 `agent_id` 가 실리면(서브에이전트) heredoc·`python -c` 차단과 경고에 「경로는 `/` 로 쓰고, python 안의 역슬래시 글자는 `chr(92)` 로」 한 줄을 더 낸다(2026-11-29 · reflect ccb4d5d6)** — 처방의 Write·PowerShell 도구가 `screen-verifier`(tools: Bash, Read, Glob, Grep, Skill) 같은 에이전트에 없어, Karina plan 4 검증 에이전트 둘이 차단 뒤 Write 를 불러 「No such tool available: Write」 를 2회 받았다. `$(printf '\134')` 는 따옴표 heredoc·작은따옴표 `python -c` 안에서 치환되지 않아(차단이 걸리는 두 자리) 쓰지 않는다. 쓰기형 `sed`·`perl` 차단에는 싣지 않는다 — 파일을 고치지 않는 검증 에이전트가 갈 자리가 아니다. `agent_type` 은 `--agent` 메인 세션에도 실려 거름 필드로 쓰지 않는다(`reply-language-rationale.md`).

## §22 block-python-newcode: python·셸 명령(sed·printf·echo·cat·tee)으로 소스 파일에 새 코드·주석을 쓰는 명령 차단

**왜 막는가.** 새 주석 편집 게이트(`comment-gate-rationale.md`)는 Edit·Write 에만 닿는다 — python 스크립트가 소스 파일을 직접 쓰면 그 게이트를 거치지 않는다. 2026-11-11~12 Karina 체인(plan 4~11) 워커는 `src/*.rs` 에 쓰는 python 명령을 476회 냈고, 그중 새 항목(그 시각 직전 커밋에 없던 `fn`·`struct`·`const` 이름)을 넣은 것이 174회, 본문에 `///` 가 든 것이 92회였다. 커밋 게이트 차단 24회 중 16회가 이 경로로 들어온 주석이었다. 규칙(`skills/implement/references/code-style.md`「새 코드·주석 줄」 — 새 코드·주석은 Edit·Write)이 문면으로 있었는데도 났다. 사용자 지시(2026-11-13 「차단으로 올림」)로 비안전 차단을 들였다(`docs/harness-conventions.md` 「안전 임계 hook 의 차단 동작 변경」 ⑤).

**판정 (`python-newcode.ps1` 의 `Test-PythonNewCodeScript` — 입력 문자열만 본다).** 셋을 모두 채우면 막는다. ⓐ 쓰기 연산(`write_text`·`write_bytes`·`.write(`·`open(…,'w'/'a'/'r+'…)`) ⓑ 주석 게이트 대상 확장자(`comment-lines.ps1` 의 `$script:CommentSlashExts`·`$script:CommentHashExts` — 그 두 줄만 텍스트로 읽는다, 파일 전체를 dot-source 하면 138ms 가 든다)로 끝나는 한 줄 문자열 리터럴이 있고 그 경로가 시스템 임시 폴더가 아니다 ⓒ 여러 줄 리터럴(삼중따옴표 또는 `\n` 이스케이프가 든 리터럴) 안에 선언 줄이나 대상 계열의 주석 줄이 있는데, 그 줄이 스크립트의 다른 리터럴에 (앞뒤 공백 뺀 같은 줄로) 없고, 선언 줄이면 그 이름의 선언이 다른 리터럴에도 없다. 스크립트에 `'''`·`"""`·`\n` 이 하나도 없으면 ⓒ 가 성립할 수 없어 리터럴 정규식을 돌리기 전에 통과시킨다 — 흔한 한 줄 치환에서 판정 첫 호출이 중앙값 62ms 에서 10ms 로 준다(2026-11-13 v3.13.1 BASE·HEAD 교대 5쌍). 뒤 두 조건이 기계적 치환을 통과시킨다 — 검색 리터럴에 있는 줄을 그대로 옮기거나, 같은 이름의 시그니처를 다른 줄 모양으로 다시 쓰는 것이다. 이름 조건을 「이름이 다른 리터럴 어디에든 있다」로 넓히면 새 함수의 호출부를 넣는 리터럴이 그 함수를 기존 항목으로 만들어 감지율이 90% 에서 84% 로 떨어졌다. **치환·검색 호출(`re.sub`·`re.subn`·`re.compile`·`re.search`·`re.match`·`re.fullmatch`·`re.findall`·`re.finditer`·`re.split`·`.replace`)의 첫 리터럴 인자는 ⓒ 의 판정 대상에서 뺀다 — 다른 리터럴의 「이미 있는 줄·이름」 대조 재료로는 남긴다** — 그 인자는 찾거나 지울 대상이지 쓰이는 값이 아니다. 2026-11-18 Tiny Swords 에서 `re.subn(r'        private sealed class MemoryStore : IProgressStore\r?\n…','',t)` 로 클래스를 지우는 명령이 패턴의 선언 줄로 막혔다(reflect 0a1cf723 · 골든 「Tiny Swords 원문」). 대조 재료에서까지 빼면 old 에 있던 선언을 new 로 옮기는 이름 치환이 새 선언으로 읽힌다. 변수에 담은 리터럴도 그 변수가 치환·검색 호출의 첫 인자(`s.replace(old, new)`)로 쓰이면 같이 뺀다.

**지역 선언·attribute 줄도 선언 줄로 센다(2026-11-19 미탐 보완 · reflect 0a1cf723)** — `<타입> <이름> =`(제네릭·배열·nullable 꼴 포함, `return`·`else`·`let`·`var` 같은 키워드로 시작하면 제외)·`var`/`let`/`let mut <이름>`(`let _`·`let a::b` 경로 패턴 제외)과 한 줄 전체가 `[Name(…)]`·`#[name…]`·`#![…]` 인 줄이다. 다른 리터럴에 같은 이름의 지역 선언이 있으면 기존 항목이다 — 줄 모양만 바꾼 재작성을 통과시키고, 같은 이름을 다시 선언하는 섀도잉 추가는 놓친다. 넣기 전에 2026-11-13~19 전사의 python 명령 3,731건을 BASE·HEAD 판정 함수로 재생했다 — 첫 판(이름 대조·변수 패턴·`let _` 제외 없음)은 새로 막힘 11건 중 7건이 기존 줄의 수정·제거(오차단)였고, 좁힌 판은 새로 막힘 3건이 전부 새 항목(새 지역 변수 2 · 새 필드의 attribute 1)이고 오차단 0, 치환 첫 인자 제외로 풀린 기존 차단 2건(지우는 치환)이다.

**입력 수집 (`guard-bash.ps1` 의 `Invoke-BlockPythonNewCode`).** 명령에 `python`·`python3`·`py` 토큰이 있을 때만 `python-newcode.ps1` 을 읽는다. heredoc 은 그 줄에 python 토큰이 있거나 `> *.py` 로 쓰는 것의 본문, `-c` 는 따옴표 인자 전체(세그먼트를 `;` 로 자르기 전에 읽는다 — 인자 안의 `;` 에서 잘리던 첫 판이 있었다), 그 밖은 python 뒤 첫 `.py` 인자 파일을 `cwd` 기준으로 읽는다(1MB 초과는 건너뜀). **그 파일이 git 에 커밋돼 있고 바뀌지 않았으면(`git status --porcelain --ignored` 가 exit 0 에 출력 없음) 읽지 않고 통과시킨다** — 이 검사가 막는 것은 이번에 쓴 스크립트이고, 커밋된 도구(eval 러너 등)의 픽스처 문자열은 새 코드가 아니다. 2026-11-13 `run_verify_evals.py`·`test_exit_code.py`·`trigger_eval.py` 실행이 각자 임시 레포 픽스처에 쓰는 `// see foo.md`·`# body-only`·`def load(path):` 리터럴로 막혔다(골든 PN-tracked). **추적 파일의 수정본이면(`git status` 한 줄이 `[ MARC][ MD] `) `git show HEAD:./<파일>` 을 기준선으로 넘겨, 판정은 HEAD 에 이미 있던 리터럴 줄을 건너뛴다** — 쓰기 연산·대상 확장자는 현재 본문 전체로 본다. 고친 eval 러너를 바로 돌리는 흐름이 그 파일의 기존 픽스처 문자열로 막혔다(2026-11-13 당시 체인 대기 골든 러너(지금은 삭제)·`run_digest_evals.py` — 골든 PN-modified 오탐 수정 · 새 문자열을 더하면 차단은 PN-modified-newcode). 미추적·무시된 파일과 레포 밖 파일은 전체를 판정한다. PowerShell 도구도 같은 판정이다.

**전사 재생(2026-11-13 · 판정 함수 직접 호출).** 전사 분류(`newcode`·`comments`)로 새 코드 166건 중 150(90.4%) · 그중 주석 든 123건 중 111(90.2%) · 새 코드도 주석도 없는 226건 중 13(5.8%)을 막았다. 그 13건 중 11건은 그 시각 직전 커밋에 없던 필드·함수(전사 분류가 필드를 새 코드로 세지 않았다)라 막는 것이 맞고, 기존 항목에 걸린 오차단 후보는 2건이다.

**맨 필드 줄과 셸 쓰기도 본다(2026-11-21 미탐 보완 · reflect 686903a0).** Karina 체인 run_994f7987 plan 3 에서 python 의 `dir: std::path::PathBuf,`(pub 없는 필드), `sed -i '140s|…|…\n…|'` 다줄 치환과 `112s|/// …|/// …|` doc 주석 교체, `printf '\npub fn probe…' >> src/…rs` 가 막히지 않았다 — 레포 conventions 에 「새 코드는 Edit」 을 적은 직후 sed 로 재발했다. 그래서 ⓐ `//` 계열 대상이면 `이름: 값` 꼴 줄(`default`·`case`·`else` 와 `::` 경로 제외)을 필드 줄로 세고 지역 선언처럼 이름을 대조한다. 같은 리터럴의 앞 줄들이 연 괄호 `(` 안(괄호 깊이 > 0)의 줄은 세지 않는다 — 여러 줄 시그니처의 매개변수(`x: u32,`)·이름 붙은 인자가 같은 꼴이라, 첫 판은 기존 델타 음성 「여러 줄 시그니처 치환」 둘을 막았다 — `#` 계열에는 `.yaml`·`.toml` 이 있어 키 줄이 전부 필드로 읽히므로 넣지 않는다. ⓑ `python-newcode.ps1` 의 `Get-ShellNewCodeWrites` 가 `sed -i` 의 `s` 치환(대체부)·`a`/`i`/`c` 본문, `printf`·`echo` 의 `>`/`>>` 내용, `cat`·`tee` heredoc 리다이렉트 본문을 대상 확장자 파일(임시 폴더 밖)에 한해 뽑고, `Test-ShellNewCode` 가 python 과 같은 줄 분류(`Test-NewCodeLine`)로 판정한다. 「이미 있는 줄」 재료는 sed 검색 패턴이다 — 같은 줄·같은 이름의 지역 선언·필드·선언이 패턴에 있으면 기존 항목이라 `origin_url: None,` → `origin_url: remote\n.github_slug…` 같은 값 치환은 통과한다. 줄바꿈이 없는 `s` 치환은 대체부가 통째 주석 줄일 때만 본다 — 한 줄 값 치환이 기계적 치환의 본꼴이다. 차단 문구는 수단을 가르려고 「셸 명령으로…」 로 따로 둔다(골든 SN-*).

**`s` 치환의 역참조와 패턴 앵커를 걷어 낸 뒤 판정한다(2026-11-27 미탐 보완 · 오탐 수정 · reflect e4e7d516 · 골든 SN-sed-backref*·SN-sed-anchor·SN-sed-amp).** Karina plan 10 의 `s/^(\s*)wide: (false|true),$/\1wide: \2,\n\1menu: None,/` 가 막히지 않았다 — 이스케이프 풀기가 `\1menu` 를 `1menu` 로 바꿔 필드 꼴(소문자·`_` 시작)에 안 맞았다. 그래서 대체부의 `\0`~`\9` 와 이스케이프 안 된 `&` 를 이스케이프 풀기 전에 지운다. 같은 자리의 오탐도 고쳤다 — 패턴의 `^`·`$` 와 공백 캡처(`(\s*)`·`([ \t]*)`)가 이름 앞뒤에 붙어 `s/^foo: x$/foo: y\nfoo: z/` 의 `foo` 를 기존 이름으로 받지 못해 막았다. 이제 그것을 지운 패턴이 「이미 있는 줄」 재료다.

**셸 쓰기 대상 경로는 변수를 펼친 뒤 임시 폴더 면제를 판정한다(2026-11-22 오탐 수정 · 미탐 보완 · 골든 SN-temp-*·SN-dotdot-*·SN-outside-env·PN-dotdot*).** screen-verifier 가 `S="$TEMP/…"; cat > "$S/Probe.cs" <<'X'` 로 진단 프로브를 쓰려다 막혔다 — 면제(`Test-PythonTempPath`)가 `$S` 를 풀지 않은 문자열과 대조했고, Write 도구가 없는 서브에이전트는 다른 길이 없어 원인을 확정하지 못했다. 펼치기는 입력 수집 층(`Invoke-BlockPythonNewCode`)이 §14 의 `Expand-ShellPathVars` 로 하고 판정 함수는 문자열만 받는다 — 못 풀면 원문 그대로 판정해 지금처럼 막는다. 조건·서브셸·묶음 안 대입은 풀지 않는다(§14 · 2026-11-22 미탐 보완). 같은 자리의 반대 방향 구멍도 닫았다 — `/tmp/../../repo/src/x.cs` 가 접두만 보고 면제됐다. 이제 조각에 `..` 이 든 경로는 임시 경로로 보지 않는다(python 쓰기 판정도 같은 함수를 쓴다). **사용자 Temp 는 `<드라이브>/Users/<이름>/AppData/Local/Temp/` 아래만 임시 경로다(Git Bash `/c/…`·WSL `/mnt/c/…` 포함 · 2026-11-22 미탐 보완 · 골든 SN-appdata-*·PN-appdata-mid)** — 앵커 없는 `/AppData/Local/Temp/` 는 `D:/proj/AppData/Local/Temp/src/x.cs` 처럼 프로젝트 안 같은 이름 폴더도 면제했다. 다른 사용자 이름 폴더(도입 케이스 `C:/Users/u/…`)는 그대로 둔다.

**임시 폴더 쓰기의 오차단은 면제를 넓히지 않고 차단 메시지의 통과 안내로 푼다(2026-12-02 · reflect 55011fd0 · 골든 SN-cd-temp·SN-py-temp-hint·SN-abs-temp·SN-py-abs-temp).** Karina plan 7 에서 `cd <scratchpad> && … && printf '…fn main…' > src/main.rs` 와 `pathlib.Path(<인자>) / "worker.js"` 로 `$TEMP` 사본에 쓰는 python 이 상대 대상이라 막혔다. 앞 `cd` 를 따라 대상을 푸는 면제는 `false && cd <TEMP>; …`·`( cd <TEMP> ); …` 처럼 실행되지 않는 cd 를 실행된 것으로 세어 레포 쓰기를 통과시키고, 인자로 이은 python 경로는 명령 문자열로 알 수 없다 — `../../docs/conventions.md` 의 2026-11-20 항목(차단 hook 에 명령 문자열 면제를 넣지 않는다 · 사용자 답 「메시지 안내」). 두 메시지는 셸이면 `$TEMP/…`, python 이면 스크립트 안 리터럴의 절대 임시 경로를 안내한다 — python 판정은 리터럴 속 `$TEMP` 를 풀지 않아 문구가 갈린다.

**한계.** 경로를 `glob`·문자열 연결로 만들면 ⓑ 가 안 보여 통과한다(fail-open). 한 줄 리터럴만으로 새 코드를 넣는 스크립트, PowerShell here-string 을 python stdin 으로 넘기는 꼴, 다른 인터프리터(node·perl 등), 먼저 커밋한 뒤 실행하는 스크립트는 보지 않는다. 셸 쓰기는 `sed` 식 하나 안의 `;` 로 이은 여러 명령, 변수에 담은 내용(`printf '%s' "$X"`), 줄바꿈 없는 `s` 치환의 코드 줄은 보지 않는다. 같은 명령을 다시 내도 통과하지 않는다 — 판정이 틀렸으면 우회 변수 없이 멈추고 사용자에게 보고한다.

## §23 block-installed-write: 설치본 hook 자산을 대상으로 하는 셸 쓰기 차단

**왜 막는가.** 설치본 hook 자산(`.claude/` 아래 `scripts/*.ps1` · `scripts/rules/*.json` · `hooks.json`)의 개조는 `guard-harness` 경로 축이 Write·Edit 에서 막고(`harness-guard-rationale.md`), 삭제는 `block-destructive` 가 막는다(`destructive-rationale.md`「설치본 하니스 자산 삭제 차단」). 셸 쓰기(리다이렉트·cp/mv 목적지·Set-Content 계열·tee·sed -i·`[IO.File]::Write*`·python open(w)/pathlib)만 뚫려 있어, 같은 개조가 Bash·PowerShell 도구로는 그대로 지나갔다(2026-11-13 하니스 검토 — 미탐 보완).

**대상 판정은 `guard-harness` 경로 축의 사본이다** — `$installedWtRx`(`.claude/worktrees/<이름>` 까지 떼기 — `harness-guard-rationale.md` §8)와 `$installedAssetRx` 를 같은 글자로 두고 「복제 사본 동기」 축이 대조한다. 안전 임계 hook 은 외부 파일 의존을 만들지 않아(`skills/DESIGN.md` 2절 예외 ①) 공유 모듈로 빼지 않는다. 셸 인자는 상대 경로일 수 있어 판정 전에 `/` 를 앞에 붙이고 `\` 를 `/` 로 바꾼다 — `/.claude/scripts/x.ps1` 꼴은 정규식이 `/.claude/` 뒤에 또 `/` 를 요구해 맞지 않으므로 프로젝트 루트 `.claude/scripts` 는 `guard-harness` 와 같이 대상 밖이다.

**쓰기 구문 탐지는 `block-plan-write`(§10)와 같은 함수 `Get-ShellWriteHits` 다** — 대상 판정 스크립트블록만 받아, 두 검사가 같은 구문 집합을 본다. 한 검사에 두 대상을 섞지 않은 것은 차단 문구·rule 이름(이벤트 로그)이 대상을 가리켜야 해서다. `[IO.File]` 짧은 형(`[IO.File]::WriteAllText`)도 이때 함께 잡게 했다 — 종전에는 `[System.IO.File]` 긴 형만 보아 `plan.md` 쓰기에서도 짧은 형이 지나갔다.

**원본 쪽 이동은 여기가 아니다** — 설치본 자산을 `mv`·`Move-Item`·`Rename-Item` 의 원본으로 옮기는 것은 삭제와 결과가 같아 `block-destructive` 가 막는다. 이 검사는 목적지(마지막 인자·`-Destination`)만 본다.

**한계.** `Get-ShellWriteHits` 의 구문 집합 밖(다른 인터프리터의 쓰기·변수 두 겹 경유·경로 문자열 연결)은 보지 않는다. 읽기(`cat`·`cp` 원본 쪽)는 막지 않는다.

## §24 warn-base-worktree: 앱 조작 검증 레포의 `git worktree add` 에 화면 기준선 안내

**왜 경고인가.** `implement/references/screen-scenarios.md`「화면 시나리오 실행」 은 `기준선 일치` 화면의 기준선을 같은 작업 트리에서 편집 전에 찍고 BASE 빌드·worktree 를 쓰지 않게 한다. 그런데도 Karina 체인 run_c5849ef7 plan 9 가 T4·T5·T15 기준선을 BASE worktree(같은 빌드 산출물 폴더)로 찍었고, 그 뒤 HEAD 판이 BASE 쪽 lib 를 물어 거짓 실패(우클릭 메뉴 안 뜸)를 쫓았다 — BASE 빌드 368초와 진단·재빌드 약 480초. Karina `docs/conventions.md` 기록 기준 3회째 재발이라 `DESIGN.md` §5 의 재발 예외(E22)로 hook 에 올렸다. 등가 검증·성능 측정(`PERF-MEASUREMENT.md`)의 worktree 는 정당하므로 막지 않고 경고만 낸다.

**판정.** 최상위 세그먼트(heredoc 본문 제외)를 따옴표 묶음을 한 토큰으로 읽어, 머리의 `(`·`&`·환경변수 대입(`NAME=값`)을 벗긴 첫 토큰이 `git`·`git.exe` 이고 전역 옵션(`-c`/`-C <값>` · 그 밖의 `-` 로 시작하는 한 토큰)을 건너뛴 자리가 `worktree add` 이며, 기준 폴더에서 위로 `.git` 경계까지 처음 만난 `AGENTS.md` 의 `- **Verify (앱 조작)**:` 값이 있고 「없음」 으로 시작하지 않으면 경고한다(`check-plan.ps1` `Test-VerifySkill` 과 같은 판정). 기준 폴더는 cwd 에서 시작해 같은 명령의 앞 세그먼트 `cd`·`pushd`·`Set-Location <경로>` 를 차례로 따르고, `-C <값>` 이 있으면 거기에 그 값을 더한다 — 해석하지 않으면 같은 명령이 cwd 에 따라 경고·무출력으로 갈린다(2026-11-19 실측 — `cd <레포>;` 뒤 · `git.exe` · `--no-pager` · 환경변수 접두 · 괄호 꼴이 전부 무출력이었다). 세그먼트 머리가 `git` 이어야 하므로 `grep 'git worktree add'` 같은 데이터 문자열은 걸리지 않는다. AGENTS.md 는 명령에 `worktree add` 가 있을 때만 읽는다.

**`chain-parent-` 로 시작하는 추가 경로는 제외한다** — `karina:chain-plan` 코디네이터가 계획마다 처방하는 감사 worktree(`chain-plan/references/continuation.md`「코디네이터 검증」)라, 경고하면 체인 계획 수만큼 거짓 경고가 난다. 보는 것은 `worktree add` 뒤에서 값을 받는 옵션(`-b`·`-B`·`--reason`)의 값이 아닌 첫 위치 인자의 마지막 구성 요소뿐이다 — 브랜치 이름이 `chain-parent-` 로 시작하는 것(`-b chain-parent-x`)은 제외하지 않는다.

`cd` 대상이 Git Bash 꼴(`/c/…`)이면 드라이브 경로로 바꿔 읽고, 폴더가 아니면 그 `cd` 를 무시해 직전 기준 폴더로 판정한다 — 바꾸지 않으면 cwd 로 뜨던 경고가 `cd` 한 번에 사라진다.

**한계.** 경로를 변수로 넘기는 `cd "$R"`·`-C "$R"` 는 그 문자열 그대로 찾아 대개 AGENTS.md 를 못 찾고 침묵한다(fail-open — 경고 전용). 앞선 도구 호출에서 옮긴 폴더는 hook 입력의 cwd 로만 안다.

## §25 warn-screen-verifier: implement 루프 중 메인 세션의 Verify 스킬 직접 실행에 screen-verifier 안내

**왜 경고인가.** `implement/references/screen-scenarios.md`「화면 시나리오 실행」 은 task 루프의 화면 조작을 `karina:screen-verifier` 에 맡긴다 — 앱 출력·스크린샷이 메인 컨텍스트에 쌓이지 않고, 판정이 통과 조건과 대조된 JSON 으로 돌아온다. 그런데도 Karina 체인 plan 5 워커(ac63cf7d · 2026-11-22 reflect)는 screen-verifier 를 한 번도 부르지 않고 메인이 검증 스킬의 `helpers/launch.ps1` 을 직접 실행했다(전사 요약에 `launch.ps1` 이 든 줄 22). 문면만으로 막지 못한 회귀라 경고로 그 자리에 알린다. 시한 초과로 screen-verifier 를 쓸 수 없는 경우와 디버깅 재현은 정당하므로 막지 않는다.

**판정.** 서브에이전트 호출(`agent_id` 있음)이 아니고, 명령에 `skills/`·`skills\` 가 있고, `loop-continue` 의 implement 발동 마커(`~/.claude/.state/loop-continue/<sid>.active` — `loop-continue-rationale.md` §6)가 있고, cwd 에서 위로 `.git` 경계까지 처음 만난 `AGENTS.md` 의 `- **Verify (앱 조작)**:` 값이 「없음」 이 아니면(§24 와 같은 함수 `Get-VerifyAppSkill`), 그 값에서 `skills/<이름>` 을 뽑는다. 최상위 세그먼트마다 따옴표 묶음을 한 토큰으로 읽어 머리의 `(`·`&`·환경변수 대입을 벗긴 첫 토큰이 그 폴더 아래 스크립트(`.ps1 .sh .py .cmd .bat .js`)이거나, 첫 토큰이 인터프리터(`pwsh`·`powershell`·`bash`·`sh`·`python`·`py`·`node`·`cmd`)이고 뒤 인자 중 하나가 그런 스크립트면 경고한다. 같은 명령의 앞 세그먼트(또는 같은 세그먼트 머리)의 대입 `NAME=값` 을 기억해 두고, 후보 토큰의 `$NAME`·`${NAME}` 을 그 값으로 풀어 본다 — 실해 14건 중 10건이 `S=.claude/skills/verify-karina/helpers; pwsh -File $S/launch.ps1` 꼴이라, 풀지 않으면 경로를 그대로 쓴 4건만 걸렸다(완료 리뷰 재현). 첫 토큰이 `grep`·`cat` 같은 읽기 명령이면 인자를 보지 않으므로 스킬 파일을 읽기만 하는 호출은 걸리지 않는다. 대상은 스크립트 이름(`launch.ps1`)이 아니라 폴더다 — 검증 스킬마다 파일 이름이 다르고 하니스 규약에는 이름이 없다. AGENTS.md 는 앞의 세 조건을 통과한 뒤에만 읽는다.

**한계.** AGENTS.md 는 hook 입력의 cwd 로만 찾는다 — cwd 가 그 레포 밖이면 절대 경로로 실행해도 침묵한다. 변수를 다른 도구 호출이나 `source <파일>` 로 정한 경우는 값을 모르므로 침묵한다. 앞 세그먼트의 `cd <스킬 폴더>` 뒤 상대 경로 실행은 폴더 이름이 명령에 남지 않으면 침묵한다(fail-open — 경고 전용). 마커는 implement 발동 때 서고 plan 발동 때 지워지므로, 같은 세션에서 implement 회차를 끝낸 뒤 디버깅으로 검증 스킬을 돌리면 경고가 뜬다 — 메시지가 그 경우를 「그대로 진행」 으로 안내한다.

**세션당 전문 1회.** 전문은 세션 첫 경고에만 내고, 그 뒤는 `[SCREEN VERIFIER WARNING] (이 세션 반복 — 전문은 첫 경고) …` 한 줄이다. 첫 경고 때 `~/.claude/.state/screen-verifier-warn/<sid>` 마커를 쓰고, 마커가 있으면 한 줄로 낸다(마커 쓰기 실패는 다음에도 전문 — fail-open). 디버깅 재현처럼 정당하게 스크립트를 되풀이 돌리는 동안 같은 세 줄이 매번 컨텍스트에 실려, Karina 세션 5eab2c76(2026-11-28 reflect)이 같은 경고를 25회 받았다. 한 줄은 남겨 둔다 — 경고 자체를 끄면 루프 안의 직접 실행이 다시 보이지 않는다. 마커는 `session-context` 의 30일 정리 목록이 걷는다(`session-context-rationale.md` §38 · 골든 SV-first·SV-repeat·SV-other).

**기동·점검·정리만 든 반복은 알리지 않는다(2026-12-02 · reflect 55011fd0 · 골든 SV-repeat-lifecycle·SV-repeat-cleanup·SV-repeat-mixed·SV-repeat-computer·SV-repeat-name·SV-first-cli).** 반복(세션 마커가 있을 때)에서 명령이 맞힌 스킬 스크립트가 전부 확장자를 뺀 이름이 `launch`·`doctor`·`cleanup` 과 정확히 같고(대소문자 무시 · `create-verification-skill` 의 Launch·Doctor·Cleanup 단계) 명령에 `computer`·`shot` 낱말이 없으면 아무것도 내지 않는다. Karina plan 7 implement 루프에서 메인이 `karina-cli plugin …` CLI 실기를 위해 `launch.ps1`·`cleanup.ps1` 만 돌린 호출에 반복 한 줄이 31번 실렸고 전부 무시됐다. 첫 경고는 기동 스크립트에도 그대로 낸다 — 이 경고가 생긴 실해(ac63cf7d)가 메인의 `launch.ps1` 직접 실행이라, 첫 경고까지 끄면 그 회귀를 다시 연다. 전문 셋째 줄이 CLI 실기용 기동·정리를 「그대로 진행」 으로 적는다. 이름 대조라 기동 스크립트 이름이 다른 검증 스킬(`launch-app.ps1` 등)에서는 반복 한 줄이 그대로 남는다(경고 전용 — 정확도보다 회귀 방지 쪽).

## §26 warn-reference-cat: 스킬 참조 문서·SKILL.md 를 셸로 통째 읽으면 Read 안내

**왜 경고인가.** `plan/SKILL.md` 는 참조 문서를 목차로 보고 필요한 절만 Read 로 읽게 하고, `implement/SKILL.md` 는 루프 진입 문서를 Read 하라고 적는다. 그런데도 Karina-Mobile 세션(ee7ecb4d · 2026-11-23 reflect)이 plan·implement 진입 때 `loop-stop-patterns.md`·`loop-pacing.md` 등을 `cat` 으로 통째 읽어 출력 49KB 가 파일로 빠지고 24KB 를 Read 로 다시 읽었다 — 앞선 실측(43KB 출력 뒤 23KB 재독)에 이은 재발이다. 문면은 무엇을 읽을지를 정하지만 어긴 것은 수단이라, 수단이 쓰이는 자리에서 알린다. 짧은 문서를 `cat` 하는 것은 해가 없어 막지 않는다.

**판정.** 명령을 `&&`·`||`·`;`·줄바꿈으로 나눈 조각마다, 파이프(`|`)가 없고 첫 토큰이 `cat`·`gc`·`Get-Content` 이며(뒤 둘은 `-TotalCount`·`-Head`·`-Tail`·`-First`·`-Last` 가 없을 때만) 인자 중 하나가 역슬래시를 `/` 로 바꿔 `(^|/)skills/<이름>/(references/<파일>|SKILL).md` 로 끝나면 경고한다. 설치본(`~/.claude/plugins/cache/…`)과 레포 사본을 가리지 않는다 — 실해가 설치본 경로였다. 서브에이전트도 같은 비용을 치르므로 `agent_id` 로 거르지 않는다.

**한계.** 경로를 변수로 넘기거나(`cat $F`) `less`·`type`·`head -n 9999` 처럼 다른 명령으로 통째 읽으면 침묵한다(fail-open — 경고 전용). 파이프 판정은 따옴표 안 `|` 도 파이프로 보아 그 조각을 건너뛴다.
