---
name: plan
description: 코드 변경을 plan.md 하나로 계획한다 — 1문1답 인터뷰로 요구를 확정하고 영향 범위를 실측해 task 로 나눈다. 계획/설계/기능 추가/리팩토링/구조 변경/앱·도구 만들어줘(plan/design/refactor/build an app)와, 할 일을 여러 항목으로 나열하거나 한 문장에 변경이 둘 이상인 요청·새 함수·클래스를 만드는 변경·서술형 문제 제기(「…해야 해」), 승인 표지가 자리표시인 초안의 「계속」에 쓴다. 버그 보고는 karina-systematic-debugging 이 먼저다.
---

# Plan

승인 가능한 `plan.md` 하나를 만든다. 이 스킬은 **코드를 고치지 않는다** — 산출물은 `plan.md` 와, Step 1이 없을 때 만드는 `AGENTS.md`뿐이다.

- **`references/` 문서는 머리 목차를 보고 이번 Step 에 필요한 절만 읽는다 — `grep -n '^## '` 로 줄 번호를 얻어 Read 의 offset·limit 으로 읽는다** — 통째 `cat` 은 출력이 파일로 빠져 같은 내용을 Read 로 다시 읽게 된다.

- **Skill args 첫 줄 또는 이 세션 첫 프롬프트의 `할 일:` 다음 줄이 `[chain-plan 중계]` 이면 Step 1 전에 `references/relay-mode.md`「중계 모드」를 Read 한다** — `karina:chain-plan` 워커의 예외(인계 파일 Read·실측 요지 재측정·`ask`)가 Step 1 부터 걸린다. 드문 조건(아키텍처 선언 부재·ask 만료·회차·이어받기·실행 시점 승인·사후 완료)은 `references/relay-edge-cases.md` 다.
- **Skill args 첫 줄이 `[plan-draft 초안]` 또는 `[plan-draft 진행]` 이면 Step 1 전에 `references/draft-mode.md` 를 Read 한다** — `karina:plan-draft` 가 넘긴 것이고, 초안 모드는 `plan.md` 대신 초안 파일을 쓰며 진행 모드는 승인 직후 초안을 지운다.

## 발동 경계

`description` 은 「무엇 + 언제」 두 문장이고, 세부 경계는 이 절이 정본이다(`../AUTHORING.md`「description 작성」).

- **발동한다** — 할 일을 여러 항목으로 나열한 요청과 한 문장에 변경이 둘 이상인 요청은 항목이 작아도 · 여러 파일·로직·시그니처를 바꾸거나 새 함수·클래스를 만드는 변경 · 승인 표지(`> 승인:` 줄)가 자리표시인 초안의 「계속」.
- **발동하지 않는 것** — 변경이 **하나뿐이면서** 한 줄 텍스트·라벨·색·크기, 오타, 주석, 설정값, 새 심볼 없는 3줄 이하 코드, **바꾸는 값의 종류가 하나뿐인** 단순 치환(몇 곳에 적용하든). 단 **값 치환에 조건 분기·동작 변경이 섞이면** 발동한다.
- **다른 스킬이 먼저다** — 버그·에러·크래시 보고는 `karina:karina-systematic-debugging`, AGENTS.md 자체를 다루는 요청은 서술형이라도 `karina:record-project-fact`, 「plan 1 … / plan 2 …」 처럼 계획 번호로 나눈 목록은 `karina:chain-plan`.

## 이 스킬을 건너뛰는 경우

**다음은 계획 없이 바로 편집한다 — 단 요청된 변경이 하나일 때만이다.** 계획을 세우는 비용이 변경 자체보다 크면 계획이 낭비이고, 변경이 둘 이상이면 순서와 영향 범위를 정해야 한다(「발동 경계」 의 「여러 항목으로 나열한 요청」).

- **무엇이 해당하는지는 「발동 경계」 의 「발동하지 않는 것」이 정본이다** — 여기 복창하면 정본이 둘이 되고 한쪽만 고쳐진다
- 사용자가 이미 원인을 진단하고 그 한 줄만 고치라고 지목한 경우 — 이것만 「발동 경계」 에 없다

**애매하거나 발동한 뒤 계획이 불필요하다고 판명되면 `references/interview.md`의 「계획 불필요 판정과 면제 표식」 순서로 묻는다** — 고칠 파일 경로를 먼저 확정하고, 질문 창의 질문에 그 경로를 적은 면제 표식 줄을 싣는다. 경로 없이 묻거나 표식을 빼면 `guard-write` 가 편집을 막는다.

**바로 편집해도 `guard-write` 가 한 요청 안의 작은 편집을 세어 누적 임계에서 막는다 — 「발동 경계」 의 단순 치환도 해당하고 계획 불필요 판정은 그대로이며, 막히면 위 순서로 묻는다**(근거 `../../scripts/rules/trivial-gate-rationale.md` 「§3 요청 단위 누적 판정」).

## Step 1. 컨텍스트 수집

1. **`AGENTS.md`** — 빌드·테스트 명령, 디렉터리 구조, 프로젝트 규약. **없으면 여기서 최소 생성한다** — 절차 정본은 `../AGENTS-BOUNDARY.md`「AGENTS.md 최소 생성」 이다.
2. **함정 문서·결정 이력** — 레포 `docs/conventions.md`(작업 함정 — 읽는 법은 `../REPO-CONVENTIONS.md` 「읽기」)와 레포 `docs/decisions.md`(보류·기각 이력 — 요청 키워드 grep 만, `../REPO-DECISIONS.md` 「읽기」). 아카이브는 후보가 있을 때만 grep 한다.
3. **그 레포의 Deferred 대장** (있으면 — 위치는 그 레포 `AGENTS.md` 의 `## Plan Location`) — `## 대기` 를 요청 키워드로 grep 해 겹치는 항목을 대장 겹침 후보로 낸다(`references/interview.md`「후보 목록」) — 혼자 흡수·제외하면 사용자가 못 본다. **중계 모드는 후보를 내지 않으므로 spec 재진술 `결과` 에 드는 겹침만 흡수하고 나머지는 Log 의 대장 행에 `→ 대장 유지` 로 남긴다.** **종결분(`deferred-closed.md`)은 후보가 있을 때만 후보 키워드로 grep 한다** — 후보를 거르는 조회다. **없는 레포에서는 그 사실을 Log에 1줄 남긴다** — 「없음」과 「확인 안 함」은 다르다.
   - **포함한 항목의 「착수 조건」은 지금 다시 잰다** — 등재 시점 값이라 낡았고, 믿고 task 를 세우면 실행 시점에 조건이 안 맞아 멈춘다. 잰 값을 착수 기준선에 적는다.
4. **진행 중 `plan.md`** — 있으면 이번 요청이 그것과 중복·모순되는지 먼저 확인한다.
- **`AGENTS.md`에 아키텍처 선언이 없으면 이번 계획이 확정한다 — 확정 경로는 `references/rare-paths.md`「아키텍처 선언 부재」 를 Read 한다** — 말없이 적용하면 의도적 비채택인지 누락인지 갈리지 않는다.

- **읽은 결과는 Investigation Log에 남긴다** — 다음 세션이 같은 근거를 재조회 없이 쓴다.

- **시작 시각은 Step 1 에서 한 번 정한다 — 이번 발동 직후 주입된 `[karina 작업 시작]` 줄의 `karina:plan` 시각이고, 줄이 없으면 첫 셸 호출에 `"<skill>/../implement/scripts/work-clock.ps1"`(`<skill>` 은 이 SKILL.md 의 폴더) 무인자를 얹는다 · 압축으로 잃었으면 `(압축 전 기록)` 줄 · 출력이 없으면 `시각 미확인` · Step 5 가 그 값을 `> 시작:` 에 적는다(호출형 `../implement/references/report-format.md`「소요 기록」 · 서식 `references/plan-template.md`「Goal」)** — 완료 보고의 소요는 이 시각부터 잰다. 모델은 현재 시각을 모르고, 뒤에서 다시 고르면 같은 세션 앞 계획의 줄을 집는다.

- **2번에서 읽은 함정은 Log 에 적고 끝내지 말고 그것이 쓰이는 시점의 자리로 보낸다** — 기준은 `../REPO-CONVENTIONS.md` 「읽기」, 서식은 `references/plan-template.md` 다.

## Step 2. 요구 인터뷰 (1문1답)

**남은 갈림길 목록이 빌 때까지 묻는다 — 질문은 언제나 한 번에 하나다(`references/interview.md` 2-2·2-5).** 몰아 던지면 각각을 대충 답하게 되고, 그 답으로 세운 계획이 실제 요구와 어긋난다.

- **인터뷰의 형식·정지 조건·재진술 항목은 `references/interview.md`의 「인터뷰 절차」에 있다** — 시작 재진술, 가설과 남은 갈림길, `GUESS:`를 붙인 한 질문, 표준 용어 되묻기, 정지 판정, 의도 재진술까지 그 문서가 정본이다.
- **사용자가 응답할 수 없는 실행에서는 인터뷰를 시작하지 않는다** — `/loop`·예약 실행·자율 루프 안에서는 질문이 답을 받지 못한 채 자기 추측으로 메워지고, 그 추측이 확정된 요구로 plan에 박힌다. 그런 자리에서는 계획을 쓰지 말고 요구가 확정되지 않았다는 것을 결과로 보고한다.
- **예외는 `karina:chain-plan` 워커의 중계 모드 하나다 — 판정·생략 범위·질문 경로는 `references/relay-mode.md`「중계 모드」가 정본이다** — 인터뷰는 코디네이터 세션에서 사용자와 끝났고, 이 세션은 그 재진술을 받아 쓴다.

## Step 3. 영향 범위 실측

**모든 사실 주장은 명령을 실행해 얻는다.** 산출물은 3열 표(`references/plan-template.md`「Investigation Log」가 서식 정본이다)이고, **명령 열이 빈 행은 plan에 주장으로 실을 수 없다.**

- **명령의 사정거리가 주장의 범위와 같은지 본다** — 다르면 그 행은 주장이 아니라 참고다. 단일 키워드 `grep` 은 *「그 문자열이 있다」*를 낼 뿐 *「그 규약의 사본이 있다」*를 못 낸다. 계수도 같다 — 문서 전체를 세는 명령으로 표의 행 수를 주장할 수 없다.
- **"없다"를 결론으로 쓸 때는 검색어 2개 이상으로 확인하고, 검색 **범위**를 대상 파일 집합으로 좁히지 않는다** — 이름으로만 찾으면 다른 이름의 같은 구현이 안 나오고, 경로를 좁히면 **나머지가 그 밖에 남는다**. 각 검색어·범위와 0건을 표에 적는다.
- **hit가 30건을 넘으면 전건 Read 대신 `grep -C`로 영향 여부를 가르고 그 근거를 출력 요지에 적는다** — 개수만 세면 영향 판단이 없는 것과 같다.
- **변경 대상을 가리키는 리터럴마다 `git grep -lF` 로 센 파일 수의 합이 30 을 넘으면 위치 탐색을 Explore 서브에이전트 하나에 맡긴다 — 조건·맡기는 것·메인에 남는 것·프롬프트는 `references/measure-delegation.md`「실측 위임」** — 탐색 출력이 이 세션에 쌓이면 인터뷰·리뷰·승인까지 버틸 컨텍스트가 실측에서 찬다. 합이 30 이하면 맡기지 않는다(`../DESIGN.md` 3-2 — 몇 번의 호출로 끝낼 일은 위임하지 않는다).
- **요청에 버그 항목이 섞였으면 그 항목은 근본 원인을 Log 행으로 받친 뒤에만 task 로 만든다** — `karina:karina-systematic-debugging` 을 Skill 도구로 부르지 않고 그 Phase 1~3 절차만 **읽기 전용 수단**(grep·기존 테스트 실행·로그 열람)으로 따르며 「통과 후 갈림」·Phase 4 로 가지 않는다. 프로브 편집이 필요하거나 받치지 못하면 「원인 규명 + 수정」 task 로 세운다(Files 는 원인 후보 범위). 원인을 모르는 수정이 task 로 박히면 그 스킬의 「원인 규명이 먼저」를 건너뛴다.
- **변경 대상의 호출자·구현체·직렬화·테스트·심볼 밖 소비자(설정·기능 플래그·DB 열·같은 데이터를 읽는 다른 언어·프로세스)를 task의 Files에 모두 적는다 — 재는 케이스가 없으면 어디에 만들지도 적는다. 호출하는 라이브러리는 소스를 읽고 고정 버전·로컬 패치 유무를 Investigation Log 행으로 적는다** — 빠진 파일은 구현 중에 발견되고 그때는 다른 task가 그 위에 쌓인다. 심볼 검색은 이름을 공유하지 않는 소비자를 내지 못한다(면제 5범주는 `references/plan-template.md`「작업 단계」). Files 는 고치는 파일 목록이라 버전을 적을 자리가 아니고, 라이브러리 동작 가정은 그 소스로 받쳐야 한다.
- **새 agent·skill·hook 처럼 레포가 등록 목록을 두는 종류를 만드는 task 는 `AGENTS.md` 가 가리키는 검증 매핑에서 그 종류의 「신설」 행을 찾아, 그 행이 요구하는 파일·명령을 Files·검증에 넣는다** — 신설 행은 파일 패턴 행과 따로 있어 바꾼 경로로만 찾으면 빠진다.
- **요청한 결함·변경과 같은 원인·같은 패턴의 다른 자리를 원인·패턴으로 grep 해 Files 에 넣는다 — 후보로 묻지 않는 요청 범위 안이다** — 한 자리만 고치면 같은 문제가 다른 자리에 남아 「남은 이슈」 로만 표시된다.
- **삭제 대상은 복구 경로를 실측해 대상마다 출력을 Log 에 남기고, 없는 것만(회피 설계가 없을 때) `## 승인 필요 항목` 에 올린다** — 여기서 빠진 복구 불가 삭제는 실행 중에 루프를 세우고, 커밋된 내용의 삭제는 올리지 않아야 plan 승인 한 번으로 덮인다(판정 명령 정본 `references/deletion-recoverability.md`「삭제 복구 경로 판정」).
- **실측이 끝나면 후보를 골라 권장 답대로 plan 에 넣고 승인 제시에 한 블록으로 보인다 — 따로 묻지 않는다(`references/interview.md`「후보 목록」)** — 인터뷰는 요청한 것만 물어 연관 수정이 완료 보고에서야 나온다. 중계 모드는 후보를 내지 않고, 후보 없는 작은 변경은 `references/light-plan.md`「경량 계획」 이다.

## Step 4. 작업 분해

- **task 하나는 한 번에 검증 가능한 크기로 자른다** — 검증이 붙지 않는 task는 완료 여부를 판정할 수 없다.
- **기본은 수직 슬라이스다 — task 하나가 관측 가능한 동작 하나를 끝까지 관통하게 자르고, 변경을 쉽게 만드는 prefactor 는 맨 앞 별도 task 로 둔다** — 계층별로 자르면 앞 task 는 빌드 통과로만 검증되고 동작은 마지막 task 에서야 잰다(mattpocock to-tickets).
- **Redesign as if the requirement had been a foundational assumption from the start.** — 새 요구를 기존 설계에 넣는 변경은 Step 3 실측 뒤 「처음부터 이 요구를 전제로 짰다면」 형태와 덧대는 형태를 견준다. 덧대는 형태가 플래그·특수 분기·두 번째 경로를 더하거나, 같은 대상에 우회가 이미 되풀이돼 있으면(*"Redesign instead of patching if workarounds repeat."*) 처음부터 짠 형태로 가는 구조만 바꾸는 task 를 prefactor 로 맨 앞에 두고 판정을 Decisions 에 적는다. 두 형태가 같으면 덧댄다(원문 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/principle-redesign-from-first-principles/SKILL.md` :9 · 같은 커밋 `architect/SKILL.md` :9 · MIT) — 덧댄 분기는 다음 요구가 올 때마다 하나씩 늘고, 구현 단계는 기존 코드 재구성을 plan 이 정한 구조 task 에만 허용해(`../implement/references/code-style.md`「도메인 모델 신호」) 계획이 세우지 않으면 아무도 세우지 않는다.
- **한 기계적 변경이 호출부 다수를 한 번에 깨 중간 task 가 초록일 수 없으면 expand(새 형태 추가) → 호출부 묶음 이전(묶음마다 task) → contract(옛 형태 삭제) 순서로 같은 회차에 둔다. expand 가 만든 임시 호환 코드(어댑터·이중 경로·옛 형태로 넘기는 위임)는 contract task 가 지우고, 그 Acceptance 에 잔존을 세는 명령을 `0 (착수 N)` 으로 건다** — 한 task 로 묶으면 실패를 가르지 못하고, 회차를 넘기면 옛 형태가 남는다(`../implement/references/code-style.md`「옛 API 정리」). 잔존을 세지 않으면 contract 가 옛 형태만 지우고 어댑터를 남겨도 통과한다 — *"Keeping every intermediate step fully stable often creates temporary compatibility code that becomes long-lived debt."*(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/principle-outcome-oriented-execution/SKILL.md` :11 · MIT — 원문의 「계획된 중간 파손 허용」은 들이지 않고 task 마다 초록을 지킨다).
- **각 task에 Files·acceptance·검증 명령을 적는다** — 없으면 완료를 판정할 수 없다(서식은 `references/plan-template.md` 「작업 단계」).
- **acceptance에 판정용 명령을 넣을 때는 지금 1회 실행해 현재값을 병기한다** — 형식은 `<기대값> (착수 N)`. 돌려보지 않고 적은 기대값은 구조상 도달 불가능한 경우가 있다.
- **테스트 수를 acceptance 에 걸 때는 「재야 할 갈래 목록」을 적고 수치는 하한으로만 쓴다** — 갈래 수로 어림한 개수는 구현이 갈래를 한 함수에 묶는 순간 도달할 수 없게 되고, 그때 기준을 낮추면 갈래가 빠졌는지 묶였는지 갈리지 않는다. 판정은 목록의 갈래마다 그것을 재는 케이스가 있는가다.
- **승인 필요 항목이 생기는 설계와 생기지 않는 설계(회피 설계)가 둘 다 가능하면 회피 설계를 고르고 그 근거를 Decisions 에 적는다 — 회피 설계가 없을 때만 `## 승인 필요 항목` 에 올린다** — 시그니처 확장·제약과 다른 해석처럼 스스로 고른 설계가 만든 승인 항목은 승인 단계에서야 드러나 실행을 세운다. 승인 필요의 기준은 글로벌 「범위 확인」과 `references/plan-template.md` 「승인 필요 항목」이고, 중계 모드에서 회피가 안 될 때의 확정 경로는 `references/relay-mode.md`「중계 모드」다.
- **요구 축소 — `> 요구:` 원문의 항목을 줄이거나, 원문이 방식을 지정한 항목을 다른 방식으로 바꾸거나, 범위 밖·Deferred·다음 회차로 보내는 것 — 는 사용자 답을 받은 뒤에만 한다. 어렵다·크다·승인이 필요하다는 이유로 혼자 고르지 않는다. 축소를 권장 선택지로 내지 않고, 사용자가 먼저 꺼낸 것·승인 필요 항목 중 회피 설계가 없는 것·실측으로 실현 불가가 드러난 것만 묻는다 — 처방 갈림·동작 변경·인터뷰 길이·크기는 축소 사유가 아니다(`references/interview.md` 2-3)** — 인터뷰에서, 그 뒤면 막힘형 질문이나 승인 제시로 묻고, 중계 모드는 `references/relay-mode.md`「중계 모드」의 `ask` 다. 답은 그 항목 줄 끝에 `(요구 축소 — 사용자 답: <요지>)`, 승인 제시로 묻는 것(위 세 경우뿐)은 `(요구 축소 — 확인 필요)` 로 적고(승인 표지를 채울 때 `사용자 답: 승인` 으로 바꾼다) 승인 제시 `요구 축소:` 줄에 싣는다. 후보의 요청 밖 항목 답과 원문이 방식을 정하지 않은 자리의 설계 선택은 대상이 아니다. 말없이 줄인 요구는 승인 화면에서 보이지 않아, 사용자는 원래 요청을 승인했다고 믿는다.
- **의존 관계를 적는다** — 뒤 task가 앞 task의 산출물을 전제하는지, 앞 task의 변경이 뒤 task의 Files를 무효화하는지.
- **이웃 task 의 Files 가 겹치거나 같은 화면을 보면 `references/task-merge.md`「합치기」 로 가른다** — 검증은 task 마다 돈다.
- **서로 독립인 이웃 task 2~3개는 `references/parallel-groups.md` 대로 `> 병렬 그룹:` 줄로 묶는다 — 조건이 하나라도 거짓이거나 확신이 없으면 묶지 않는다** — 묶은 task 는 실행 쪽이 동시에 돌리고, 틀리게 묶으면 병합 충돌로 순차 전환돼 더 느려진다.
- **task 번호는 `T1`·`T2`를 쓴다** — "Phase"·"단계"는 실행 스킬의 내부 단계명과 섞인다.

## Step 5. plan.md 작성

템플릿·작성 규칙은 `references/plan-template.md`다. 루트 `plan.md` 하나에 쓰고(덮어쓰기), 요구는 그 `> 요구:` 줄(원문 인용)과 `## Goal`(재진술)이 담는다 — 요구를 다른 파일에 따로 쓰지 않는다.

- **task가 많아 한 회차에 담기 어려우면 파일을 쪼개지 말고 회차를 나눈다** — 나머지는 `## Deferred / Follow-up`에 `[다음 회차]` 마커로 적는다(마커 규약은 `references/deferred-rules.md`). **회차를 나누기로 했으면 `references/round-split.md`「회차 분할」 을 Read 한다. Orca 터미널(`ORCA_TERMINAL_HANDLE`)이고 중계 모드가 아니면 그 절대로 `plan.md` 를 쓰기 전에 회차 체인 질문을 한 번 낸다** — 질문을 참조 문서에만 두면 그 Read 를 건너뛴 회차가 묻지 않고 `[다음 회차]` 로 간다.
- **`plan.md`는 `Write`(전체 교체)·`Edit`(부분 수정) 도구로만 고친다** — `cp`·python 쓰기는 `guard-bash` 가 `exit 2` 로 막고 근거는 그 차단 메시지가 낸다. 예외는 git 에 커밋된 `plan.md` 의 `sed -i '<식>' plan.md` 하나다(고치기 전 사본이 `%TEMP%\karina-plugin\scratch\plan-before-sed-*.md` 에 남는다). hook 이 막으면 그 메시지가 안내하는 경로만 쓴다 — 다른 수단으로 같은 효과를 내지 않는다(정본 `../implement/references/loop-exceptions.md`「실패 처리」).
- **쓰기가 실패하면 오류 원문을 그대로 내고 멈춘다** — 삼키면 **승인받은 계획이 디스크에 없다.**

## Step 6. 리뷰와 승인

- **먼저 승인이 필요한 항목(대상은 `references/plan-template.md`「승인 필요 항목」)이 `## 승인 필요 항목`에 있는지 확인한다** — `plan-reviewer` 는 회피 설계와 복구 불가 삭제 누락만 본다. 놓치면 실행 중 루프가 멈추고, 아래 검사·호출 판정 뒤로 미루면 둘이 더한 절을 못 본다.
- **리뷰어를 부르기 전에 `"<skill>/scripts/check-plan.ps1" "<plan.md>"` 를 work-clock 과 같은 호출형(`../implement/references/report-format.md`「소요 기록」)으로 돌려 exit 0 을 본다 — 고치기·오탐·미해소·미실행 처리와 리뷰어 전달물은 `references/review-rounds.md`「check-plan 처리」 다** — 문자열로 갈리는 판정은 결정적 검사가 먼저 걸러야 리뷰 라운드가 판단에만 쓰인다. 코드 뜻은 스크립트 머리 주석이 정본이다.
- **`karina:plan-reviewer` 는 `check-plan` 이 낸 `files <N>` 값이 4 이상이거나 `## 승인 필요 항목` 이 있을 때만 부른다 — 이 줄이 호출 조건의 정본이다(`check-plan` 미실행이면 부른다 · 경량 계획은 부르지 않는다 · 생략 표기 `references/review-rounds.md`「리뷰 라운드」)** — 전달: `plan.md` 경로, 대상 레포 경로, `AGENTS.md` 경로, 플러그인 루트(`../READONLY-SUBAGENTS.md`「플러그인 루트」). 부를 때마다 `plan.md` 스냅숏을 남긴다(순서 `references/review-rounds.md`「리뷰 라운드」).
- **리뷰어는 read-only 라 고치는 것은 이 세션이다.** **호출되지 않는 환경이면 그 사실을 plan 에 적고 승인 단계로 간다** — 리뷰 부재를 통과로 적지 않는다.
- **`plan-reviewer` 지적은 BLOCKER·MAJOR 를 고치고, 다시 부를지·3라운드 상한·기각·MINOR 는 `references/review-rounds.md`「리뷰 라운드」 대로이며, 남은 지적은 승인 제시 `남은 리뷰 지적:` 에 싣는다** — 지적이 남은 계획을 숨기고 승인받으면 그 결함이 구현 중에 드러난다.
- **`plan.md`를 쓴 뒤 화면에 요약을 내고 승인을 받는다** — 서식은 `references/interview.md`의 「승인 제시」. 중계 모드면 화면 대신 `ask` 로 보낸다(`references/relay-mode.md`「중계 모드」).
  - **승인 답이 `G`·`S`·`C` 면 `references/interview.md`「승인 제시」 의 그 갈래를 따른다(`G` 는 `references/grill.md`) — 셋 다 이 turn 에 `karina:implement` 를 부르지 않는다.**
- **승인 직후 `plan.md` `## Goal` 의 `> BASE:`(그때의 HEAD)와 `> 승인:` 줄(끝에 `· 다음 회차 <N>` — 그때 `[다음 회차]` 항목 수)을 채운다 — 중계 모드면 코디네이터의 승인 답을 받은 뒤다(서식 정본 `references/plan-template.md` 「Goal」)** — `karina:implement` 가 `> 승인:` 줄 없는 `plan.md` 를 승인 전 초안으로 보고 확인을 묻는다.
- **두 줄을 채우면 같은 turn에서 `karina:implement` 를 Skill 도구로 부른다(진행 모드면 그 전에 초안을 지운다 — `references/draft-mode.md`)** — 승인이 곧 실행 요청이라 「구현」을 다시 받지 않는다. 부르지 않고 그냥 이어 구현하면 `loop-continue` 의 발동 마커가 서지 않아, 루프가 중간에 멈췄을 때 계속을 주입하는 안전망이 꺼진다. 실행 중 멈추는 자리는 `karina:implement`의 「멈추는 넷 — 그리고 목록 밖의 넷」이 가른다.

## See also

- `karina:implement` — 승인된 plan을 끝까지 실행한다
- `karina:karina-systematic-debugging` — 버그·크래시는 원인 규명이 먼저다
- `../DESIGN.md` — 이 스킬의 문면이 따르는 설계 원칙
