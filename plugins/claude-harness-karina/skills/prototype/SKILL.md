---
name: prototype
description: 화면·동작·전례 없는 아키텍처 결정을 버리는 시안으로 만들어 보고 증거로 고르게 한다.
disable-model-invocation: true
---

# Prototype

**You own the design decision, not the code. The prototype is a throwaway instrument.** — 실제 구현은 고른 방향으로 `karina:plan` 이 맡는다. 고르는 것은 사용자다(아래 ②).

> 출처는 Cursor pstack 의 poteto-mode Prototype 플레이북과 원칙 exhaust-the-design-space 다 — 고정 위치 `https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/poteto-mode/playbooks/prototype.md` 와 같은 커밋의 `pstack/skills/principle-exhaust-the-design-space/SKILL.md`. Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`).
>
> **원문과 다르게 한 것** — ① 원문의 dev server hot reload 는 들이지 않는다. 패키지를 설치하지 않으려고 `file://` 로 열거나 설치가 필요 없는 `python -m http.server` 로 띄운다 ② 고르는 것은 사용자다. 모델은 권장안만 낸다 ③ 원문의 Feature 플레이북 인계는 `karina:plan` 시작 제안으로 바꿨다 ④ 원문이 구조 설계로 넘기는 `architect` 스킬은 들이지 않았다. 아키텍처 결정은 아래 「시안 만들기」의 스케치로 정한다 ⑤ 원문의 *"Speed over polish … no planning"* 은 그대로다 — 시안 코드의 품질·테스트·추상화는 보지 않는다 ⑥ 임시 폴더 자리는 `../TEMP-FILES.md` 를 따른다.

## 절차

1. **Scope the decision the prototype exists to make: which layout, which interaction, which density, or for an empirical fork which behavior, timing, or approach. No decision means no prototype.** — 구조 결정도 범위에 든다. 만들 것이 정해진 요청이면 `karina:plan` 으로 넘긴다.
2. **Gather references when the design space is open. Search for prior art, summarize a moodboard of themes, palettes, and layouts, let the user pick directions before building. Skip when the direction is set.**
3. **아래 「시안 만들기」대로 만들고 확인한다.**
4. **아래 「보고」대로 보고한다.**

## 시안 만들기

이 절은 다른 문서(plan 인터뷰·구현 루프)가 그대로 가져다 쓰는 단위라, 사용자에게 묻는 단계를 담지 않는다.

- **Build throwaway in an isolated scratch dir, separate from production source.** — 화면 시안은 `%TEMP%\karina-plugin\plan-variants\<YYYYMMDD-HHmm>\`, 동작·아키텍처 스케치는 `%TEMP%\karina-plugin\scratch\` 다(`../TEMP-FILES.md`). 레포 파일을 쓰지 않는다 — 시안이 운영 코드에 섞이면 버릴 수 없다.
- **결정 종류마다 가장 가벼운 수단을 쓴다**
  - 화면 — *"vanilla HTML/CSS/JS or the lightest stack that renders the idea, CDN deps"*. **정적 그림으로 두지 않고 결정에 걸린 조작은 눌러 볼 수 있게 한다** — 버튼·탭·입력·목록 선택이 화면을 실제로 바꾸게 한다(가짜 데이터·메모리 안 상태로 충분하고 저장·서버는 붙이지 않는다). 결정과 무관한 조작까지 다 살리지 않는다 — 시안은 이어 고쳐 가는 것이라 한 번에 전부 동작할 필요가 없고, 아직 안 붙인 컨트롤은 눌렀을 때 `미구현` 표시만 낸다.
  - 동작·타이밍 — *"For a behavioral or timing decision, the smallest script that exercises the question."*
  - 아키텍처 — *"Build 2-3 competing prototypes and compare side by side before committing."* (exhaust-the-design-space) — 타입·시그니처·모듈 배치 스케치로 쓰고, 비교 기준은 호출자가 떠안는 복잡도다. 운영 코드는 쓰지 않는다.
- **When comparing alternatives, build them behind one switcher (buttons or a keypress), each variant labeled.** — 결정 종류를 가리지 않는다. 화면은 스위처 한 페이지, 동작·방식 비교는 변형 2~3개를 한 스크립트 안에서 같은 입력으로 돌려 이름표를 단 출력을 나란히 낸다. 따로 연 파일·따로 돌린 실행끼리는 같은 조건으로 견주기 어렵다.
- **Propose variations the user didn't ask for, throw an approach away and try another.** — 사용자가 말한 안 하나만 만들면 견줄 대상이 없어 고르는 것이 아니라 승인이 된다. 요청 밖 변형은 이름표에 「제안」 을 붙인다.
- **Verify on the matching surface.** — 화면은 변형마다 인터랙션을 조작하고 스크린샷을 찍는다. 수단은 세션에 있는 브라우저 조작 도구(예: `orca-cli` 의 내장 브라우저·`claude-in-chrome`), 없으면 headless Edge/Chrome `--screenshot`, 그것도 없으면 HTML 경로를 보이고 사용자가 연다. 동작은 타이밍 로그·출력을 찍어 본다. *"The observation is the test here, not an assertion."*
- **패키지 설치·DB·임시 폴더 밖 쓰기를 하지 않는다** — 네트워크는 CDN 읽기만이다. 상태를 바꾸지 않는 읽기라 승인 대상 외부 호출로 보지 않는다.

## 보고

- **변형 · 증거 · 트레이드오프 · 권장안 · 임시 경로를 싣는다** — 증거는 화면이면 스크린샷 경로, 동작이면 관측한 출력·타이밍이다. 경로의 사용자 홈·임시 폴더 앞부분은 `%TEMP%\…` 로 적는다.
- **시안은 버리는 산출물이라고 적는다** — 그대로 운영 코드로 옮길 것이 아니다.
- **고르는 것은 사용자다** — 권장안에 이유 한 구를 붙이되 혼자 확정하지 않는다.
- **끝에 한 줄로 묻는다 — 고른 방향으로 `karina:plan` 을 시작할지.**
- **문장은 `../WRITING.md` 의 한글 문체 규칙을 따른다** — 사용자가 이 보고만 보고 고른다.
