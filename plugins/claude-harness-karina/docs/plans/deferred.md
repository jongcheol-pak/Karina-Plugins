# Deferred 대장

> 미처리 Deferred의 추적 대장 — **`## 대기`를 담는다**. 기각 종결은 `deferred-closed.md` 이고, 그 파일은 기각 이동과 대장 이관 때의 30일·100개 정리 때만 연다.
> 항목은 `- [등록일] {요지 1줄} (출처) (실해: YYYY-MM-DD {관측 요지})` — **이 형식의 정본은 이 줄이다.** 실해 필드는 필수이고 `check-harness-consistency.py` 의 「등재 근거 실측」 축이 `## 대기` 전건을 잰다.
> **등재 판정 규칙**(등재 하한선·회차 순증 금지·리뷰 지적의 필터 패스)의 정본은 `plan/references/deferred-rules.md` 다.
> **항목 상한은 600자다**(정본은 `skills/BUDGET.md`). **종결은 사유로 갈린다 — 반영·해소·병합은 항목을 지운다. 기각만 `deferred-closed.md` 로 `- [등록일 → 종결일] **요지** — 기각: 사유` 1줄로 옮기고, 종결일이 30일 넘게 지났거나 100개를 넘는 오래된 기각은 대장 이관 때 지운다(규칙 `plan/references/deferred-rules.md`).**
> `karina:plan` Step 1이 계획 때 `## 대기`를 조회하고, `karina:implement`가 완료 때 신규분을, `karina:reflect` 가 사용자가 고른 항목을 append한다.

## 대기


### 대장 운영

### hook · 안전망 (차단·경고·골든 러너)

- [2026-10-23] **chain-plan 코디네이터 검증 명령을 `run-verify.py` 밖에서 띄우면 guard-bash 가 경고** — `continuation.md`「코디네이터 검증」 은 명령마다 래퍼로 띄우라고 하지만 코디네이터가 어기면 감시가 빠진다. 명령줄로 잴 수 있는 것은 「래퍼를 거쳤는가」뿐이다(규칙대로면 `cargo` 는 스크립트 파일 안에 있다). 체인 실행 중 판정·`run_in_background` 판정과 골든 실증이 필요하다 (출처: 2026-10-23 karina-ea 요청 ④ — 사용자 「4는 대장」) (실해: 2026-10-23 run_34c092d3 plan 6 검증이 정리 명령과 검증 셋을 시한 없이 한 백그라운드에 묶어 80분 넘게 섰다)
- [2026-11-14] **차단 로그에 막은 줄 미리보기** — hook-events 의 block 이벤트(`scripts/hook-event-log.ps1` `Write-HookEvent`)는 차단 사유 첫 줄과 명령 앞부분만 남겨, 오탐 리뷰 때 어느 줄이 걸렸는지 다시 재현해야 한다. 막힌 판정 줄(예: 체크박스 미완 줄·새 주석 줄)을 이벤트에 함께 남기는 안 — 넘김 사유 ② 기능 추가 — 사용자 보류 (출처: 체인 run_dc17831b plan 1 후보 라운드 ③ — 사용자 「보류」) (실해: 2026-11-14 사용자 보류 결정(deferred-rules 사용자 결정 예외) — 2026-11 hook-events 차단 리뷰에서 제기 · 재현 비용은 재지 않았다)
- [2026-11-23] **골든 러너의 블록 단위 선택** — `hooks/evals/run-hook-evals.ps1` `-Filter` 는 시나리오 그룹 단위라 새 케이스 몇 건의 RED·GREEN 확인에도 guard-bash 1030 케이스를 매번 다 돈다. 2026-12-15 회차가 `-Case <정규식>` 을 더했지만 실행을 건너뛰는 것은 `hook-cases.json` 무상태 케이스뿐이다(`-Filter guard-bash -Case <하나>` 실측 319초) — 남은 것은 자기 픽스처를 새로 만드는 `Test-ScenarioUnit <k>` 블록을 고르는 인자다. RED·GREEN 반복은 블록만, task 닫기는 그룹 필터, 회차 끝은 무인자 전체로 둔다(`docs/golden-runner.md` · `harness-conventions.md`「골든 부분 실행의 판정 자격」) (출처: reflect 9720e31f) (실해: 2026-11-23 `-Filter guard-bash` 단독 111·109·111초 포함 필터 실행 약 890초 · 시험 Bash 합 1897초 · 2026-12-02 reflect 55011fd0 회차 `-Filter guard-bash`(1124 케이스) 140·158·151·354·205초 — 새 케이스 10건 RED·GREEN 에)
- [2026-11-24] **hook 지연 처방 선택** — 셸 hook 의 slow 줄이 `startup_ms`·`load_ms`·검사별 ms·디스패처 스크립트별 ms 를 싣게 됐다(`scripts/rules/event-log-rationale.md` §2 「지연 분해 필드」). 동시 세션 부하가 있는 날을 포함해 7일 쌓인 뒤 그 분포로 상주 프로세스·컴파일 실행 파일·무거운 검사 건너뛰기 중 하나를 고른다(2026-11-12 런타임 교체 기각을 다시 열지 포함) (출처: 2026-11-24 검토 권장 수정 회차 — 사용자 「진행」(계측 먼저)) (실해: 2026-11-24 14일 5초 초과 4,632건 · 최대 61.9초 · 한가할 때 묶음 1.3초)
- [2026-12-04] **주석만 고친 Edit 의 문구 수정도 막기(guard-comment §5 확장)** — §5 는 같은 Edit 짝에 코드 변경이 있을 때만 예외 밖 주석 문구 수정을 막고, 차단 문구가 「코드 편집과 주석 편집을 나눠 내세요」 로 우회를 안내한다. 2026-11-20 「사용자 결정 없음」 으로 기각된 차단 범위 확대(안전 임계 guard-harness 미탐 보완)라 사용자 판단이 선행한다 — 걷으면 골든 221·237·268 이 차단으로 바뀐다 (출처: 하니스 회차 2026-12-04 완료 리뷰) (실해: 2026-12-04 MOA launch.ps1 머리 주석 2줄을 주석만의 Edit 로 고쳐 써 회차 끝 comment-reviewer 가 지움 — 이 함정 세 번째)
- [2026-12-23] **`plan.md` 를 읽기만 한 명령이 쓰기로 막힌다** — `scripts/guard-bash.ps1` `Get-ShellWriteHits` 가 변수 대입을 명령 전체의 마지막 값으로 풀어, 다른 파일을 쓴 `open(p,'w')` 뒤에 `p='plan.md'` 읽기가 오면 앞의 쓰기를 `plan.md` 쓰기로 본다. 쓰기 지점 앞의 가장 가까운 대입으로 풀고 오탐·미탐 골든을 한 쌍 더한다 · 넘김 사유 ①(안전 임계 hook — 사용자 판단) (출처: 2026-12-23 리뷰어 effort 비교) (실해: 2026-12-22 `interview.md` 를 고친 명령이 차단됨)






### 하니스 스킬 (plan · implement · 리뷰어 · 템플릿)


- [2026-10-19] **체인 실행 시점 승인·기존 것을 깨는 변경 대기의 재알림** — 사용자 몫 ①·④ 로 넘긴 질문은 상한 없이 기다리고 처음 한 번만 `PushNotification` 으로 알린다. 일정 시간(예: 30분)마다 다시 알리는 장치를 둔다(`chain-plan/references/user-relay.md`「사용자에게 넘기기」) (출처: 계획 체인 run_60c0ebe3 plan 6 후보 라운드 — 사용자 「보류」) (실해: 2026-10-19 사용자 보류 결정(deferred-rules 사용자 결정 예외) — 첫 알림을 놓치면 ①·④ 질문이 열린 채 체인이 선다)
- [2026-10-19] **record-project-fact 의 커밋·PR 단계** — `karina:record-project-fact` 가 AGENTS.md 를 고친 뒤 커밋·PR 단계가 없다(`record-project-fact/SKILL.md` 의 커밋 언급은 사본 폴더 주의 2줄뿐). 디버깅 직접 수정 경로처럼 `karina-systematic-debugging/references/commit-push.md`「커밋」 의 커밋을 쓸지, 작업 중간 기록이라 커밋을 미룰지 정한다 (출처: 디버깅 커밋·PR 회차 후보 라운드 — 사용자 「보류」) (실해: 2026-10-19 사용자 보류 결정(deferred-rules 사용자 결정 예외) — AGENTS.md 기록이 커밋 없이 작업 트리에만 남는다)
- [2026-11-11] **병렬 그룹 조건 완화** — `chain-plan/references/parallel.md`「병렬 그룹」 의 넷(의존 없음·바뀌는 파일 겹침 없음·검증이 새 체크아웃에서 돈다·동시 상한 2) 중 무엇이 실제 체인에서 그룹을 막는지 먼저 재고, 막는 조건만 완화한다(상한 상향 · ignored 파일 복사 — 시크릿 이동 검토 필요) · 넘기는 셋 ②(규칙 문턱 변경) (출처: 2026-11-11 체인 병목 감사 — 사용자 「대장 등재」) (실해: 2026-11-11 미관측 — 사용자 지시 등재(deferred-rules 사용자 결정 예외) · 전사에서 실제 병렬 그룹 형성 사례 0건이라 체인이 계획 합만큼 직렬로 돈다)
- [2026-11-16] **독립 task 의 worktree 병렬 실행 효과 비교** — 병렬 실행 기능은 v3.51.0 에 들어갔다(a335de17 · plan `> 병렬 그룹:` 줄). 남은 것은 순차 실행과 worktree 서브에이전트 병렬 실행의 경과 시간·병합 충돌·재검증 횟수·누락 결함 비교다. 착수 조건: 코드 task 병렬 그룹이 있는 실회차의 Progress Log `병렬 그룹` 줄과 같은 크기 순차 회차를 견준다 · 넘기는 셋 ②(사용자 지시 — 실험이 먼저) (출처: 2026-11-16 Codex 탭 의논 — 사용자 「5는 대장 등재」) (실해: 2026-11-16 미관측 — 사용자 지시 등재(deferred-rules 사용자 결정 예외) · 2026-11-10 순차 위임은 380분 중 도구 11분이었으나 병렬 비교는 없다)
- [2026-11-20] **계획 참조 문서 통독을 줄이는 절 분리** — `karina:plan` 세션이 `skills/plan/references/plan-template.md`·`relay-mode.md` 를 통째로 읽는 비용을 절 분리(Step 별로 읽는 절을 가르기)로 줄인다 — 넘김 사유 ②(문서 구조 변경 · 사용자 「보류」) (출처: 체인 run_8ec4012a plan 2 후보 11 — 사용자 「보류」) (실해: 2026-11-20 사용자 보류 결정(deferred-rules 사용자 결정 예외) — 계획 세션이 Step 마다 그 두 문서를 통독한다는 체인 감사 지적 · 절감량은 재지 않았다)

### llm-wiki · vault

- [2026-11-11] **vault 하니스 페이지가 폐지된 위키 결정 큐를 현행으로 서술한다** — `20_projects/personal/claude-harness-karina/feat-llm-wiki-queues.md` 와 허브의 큐·pending 서술을 다음 하니스 위키 ingest 가 걷는다 — 넘김 사유: 다른 종류의 세션(기능 서술 갱신은 위키 ingest 절차 B 몫) · 체인 승인의 재진술이 「위키 허브·feature 페이지의 일반 기능」 을 범위 밖으로 정했다. (출처: 계획 체인 plan 2) (실해: 2026-11-11 feat-llm-wiki-queues.md 의 큐 서술 6줄이 폐지 뒤에도 남음)

### eval · 측정

- [2026-11-14] **「완료 순서」 문면 대조 검사 축** — `implement/references/final-review.md`「완료 순서」 와 `push-flow.md`·`report-format.md` 가 서술하는 회차 끝 순서(리뷰·4번·plan 커밋·push 전 확인·push)를 `check-harness-consistency.py` 축으로 대조한다 — 넘김 사유 ②(새 검사 축) (출처: 체인 run_dc17831b plan 2 후보 라운드 — 사용자 「보류」) (실해: 2026-11-14 사용자 보류 결정(deferred-rules 사용자 결정 예외) — 게이트 NOTES 를 local-gate.md:48 은 Deferred 로, :77 은 「남은 이슈」로 보내 순서 서술이 갈렸다 — plan 2 T4 가 문면만 고침)
- [2026-11-13] **참조 깊이 검사 축** — 스킬 문서가 참조 문서를 거쳐 다시 참조 문서를 가리키는 깊이(`skills/BUDGET.md`「나눈 뒤에 지킬 것」)를 `check-harness-consistency.py` 축으로 잰다 — 지금은 문면 규칙뿐이다 — 넘김 사유 ②(새 검사 축) (체인 run_7c21af27 plan 2 보류 — 사용자 지시) (실해: 2026-11-13 plan/SKILL → rare-paths「승인 답 갈래」 → interview「승인 제시」 깊이 2 를 하니스 검토가 사람 눈으로 찾음 — plan 2 T8 이 고침)
- [2026-11-13] **rationale 차단 경로 수 대조 검사** — `scripts/rules/bash-guard-rationale.md` §2 의 「`Block = $true` 경로는 N」·검사 수 서술을 `hooks/evals/check-block-coverage.py` 출력과 대조하는 검사 — 넘김 사유 ②(새 검사) (체인 run_7c21af27 plan 2 보류 — 사용자 지시) (실해: 2026-11-13 그 문단이 「다섯·10검사 중 4종」 으로 낡아 실제 8경로·12검사와 어긋남 — plan 2 T2 가 고침)
- [2026-11-13] **사용자 몫 범주 단일 정본 검사기 축** — chain-plan 의 넘김 범주(사용자 몫 다섯 — `chain-plan/SKILL.md`「답하는 기준」·`references/user-relay.md`「사용자 몫」)가 다른 참조 문서에 범주 미지정 넘김으로 새로 생기는지 `check-harness-consistency.py` 축으로 잰다 — 지금은 문면 규칙뿐이다 — 넘김 사유 ②(새 검사 축) (체인 run_7c21af27 plan 3 보류 — 사용자 지시) (실해: 2026-11-13 compaction.md「압축 뒤 복원」 이 범주 없이 「사용자 몫으로 넘긴다」를 둬 여섯째 범주가 된 것을 하니스 검토가 찾음 — plan 3 T3 가 문면만 고침)
- [2026-11-26] **인터뷰 중 사실 조회를 서브에이전트에 맡기고 기다리지 않기** — 계획 인터뷰에서 실측이 필요한 사실은 서브에이전트에 맡기고, 그 사실에 기대지 않는 갈림길은 먼저 묻는다(grilling *"Don't block on it"*) — 넘김 사유 ②(새 기능 · 사용자 「보류」) (출처: 2026-11-26 계획 인터뷰 개선 회차 후보 3 — 사용자 승인 「보류」) (실해: 2026-11-26 사용자 보류 결정(deferred-rules 사용자 결정 예외) — 한 번에 한 질문이 되어 이득이 줄었고 Step 3 실측 위임이 있다 · 사실 조회 대기 시간은 재지 않았다)
- [2026-12-23] **계획의 검증 줄을 매핑 표와 기계로 대조** — `docs/verification-mapping.md` 첫 칸의 경로 패턴에 task Files 가 걸리면 그 행의 `python`·`claude` 명령이 검증 줄에 있는지 `check-harness-consistency.py --plan` 이 잰다. 표는 파싱되지만 조건부 명령(「lint.py 수정 시」·frontmatter `description`)이 오탐을 내 빼는 규칙이 먼저 필요하다 · 넘김 사유 ②(계획 승인을 막는 검사 신설 — 사용자 지시 필요) (출처: 2026-12-23 v3.89.0 완료 리뷰) (실해: 2026-12-23 계획이 명령 둘을 빠뜨려 계획 리뷰가 잡음 — 같은 함정의 재발)
