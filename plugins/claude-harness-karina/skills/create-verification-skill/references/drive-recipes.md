# 조작 방식 (생성할 검증 스킬의 Launch·Drive·Evidence·Cleanup)

> `../SKILL.md` 1·2단계가 레포에 쓸 하네스가 없을 때 읽는다. **레포에 이미 있는 하네스가 언제나 먼저다** — 여기는 그것이 없을 때 지킬 함정(웹·CLI·HTTP)과 Windows 데스크톱의 조작 방식이다. 격리 불가 앱까지 전부 karina 가 더했다. **「격리 불가 앱」 절만은 하네스 유무와 무관하게, 1단계 Isolate 의 답이 아니오일 때 읽는다.**

## 목차

- 웹 · CLI · HTTP 의 함정
- Windows 데스크톱 (WinUI · WPF · WinForms · gpui 등)
- 격리 불가 앱 (단일 인스턴스 · 공유 데이터 폴더 · 같은 이름의 실사용 판)

## 웹 · CLI · HTTP 의 함정

- **레포에 있는 하네스(Playwright·Cypress 스펙, expect·PTY 도우미, API 테스트·`.http` 파일)를 먼저 쓴다** — 없으면 일반 도구로 조작하되 아래 넷을 지킨다.
- **사용자가 쓰는 브라우저 프로필로 붙지 않는다** — 남의 세션을 조작한다. 임시 프로필을 쓰고 Cleanup 이 지운다.
- **Windows 의 Git Bash 에는 tmux 가 없다 — 대화형 TUI 면 비대화 모드·파이프 입력 옵션을 레포에서 찾고, 없으면 그 경로를 지도에 `verified-unreachable` 로 적는다** — 없는 도구를 전제한 Drive 는 첫 실행에서 실패한다.
- **운영 엔드포인트에 쓰는 요청을 보내지 않는다 — 대상이 로컬 인스턴스인지 Doctor 가 먼저 확인한다** — 검증이 운영 데이터를 바꾼다.
- **요청의 인증 값은 환경변수 이름으로만 적는다** — 생성한 스킬은 커밋되는 파일이다.

## Windows 데스크톱 (WinUI · WPF · WinForms · gpui 등)

- **하네스** — 레포에 FlaUI·WinAppDriver·Appium(Windows) UI 테스트가 있으면 그 러너와 셀렉터를 쓴다.
- **없으면 orca-computer-use 가 있는지 먼저 본다** — Orca CLI 를 `ORCA_CLI_COMMAND` 환경변수 → (`ORCA_DEV_REPO_ROOT` 가 있으면) PATH 의 `orca-dev` → PATH 의 `orca` 순으로 고르고, 그 CLI 의 `skills get orca-computer-use` 가 exit 0 이면 그 CLI 의 `computer` 명령으로 조작한다. 이 순서의 정본은 Orca 스킬 스텁 「Resolve the CLI for this session」 이다. 명령·옵션·창 선택·좌표 환산도 그 출력을 따르고 여기에 옮겨 적지 않는다 — Orca 판이 바뀌면 사본이 낡는다.
  - 접근성 트리가 있는 앱은 요소를 이름·역할로 찾는다. 요소 번호는 실행마다 바뀌므로 지도·헬퍼에 적지 않고, 조작할 때마다 직전 트리에서 다시 얻는다.
  - 접근성 트리가 없는 창(gpui·게임 엔진·canvas 렌더 — 트리에 OS 창 틀만 잡힌다)은 직전 스크린샷에서 자리를 읽어 좌표로 조작한다. 지도에는 좌표값 대신 자리를 찾는 기준(창의 어느 영역에 있는 어떤 라벨·아이콘)을 적는다.
- **orca-computer-use 가 없으면 .NET UI Automation 을 PowerShell 에서 쓴다** — `Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes` 는 Windows PowerShell 5.1 과 pwsh 7 양쪽에서 로드된다(2026-10-18 pwsh 7.6.7 실측). 헬퍼는 `helpers/uia.ps1` 처럼 **`helpers/` 에 둔다** — `.claude/` 아래 `scripts/*.ps1` 은 karina 하니스 hook 이 막는다. 파일은 UTF-8 BOM 으로 저장한다. **접근성 트리가 없는 창은 이 경로로 조작할 수 없다** — 그 기능의 경로를 지도에 `verified-unreachable` 로 적고 생성 보고에 사유(orca-computer-use 없음)를 싣는다.
  ```powershell
  Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
  $A = [System.Windows.Automation.AutomationElement]
  $C = [System.Windows.Automation.PropertyCondition]
  $win = $A::RootElement.FindFirst('Children', $C::new($A::AutomationIdProperty, 'MainWindow'))
  $btn = $win.FindFirst('Descendants', $C::new($A::AutomationIdProperty, 'SaveButton'))
  $btn.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke()
  ```
- **Launch** — 빌드 산출물의 exe 를 `Start-Process -PassThru` 로 띄워 PID 를 남긴다. 준비 판정은 짧은 간격으로 잰다 — Orca CLI 경로면 **그 CLI 의 창 목록에 대상 창이 나타나는가**, UI Automation 경로면 **기대 AutomationId 를 가진 최상위 창이 나타나고 사용 가능(`IsEnabled`)한가**다. MSIX 로 패키징된 앱(WinUI 기본)은 `Start-Process "shell:AppsFolder\<AUMID>"` 로 띄우므로 `Start-Process` 의 PID 가 앱이 아니다 — 최상위 창의 UIA `ProcessId` 속성으로 PID 를 얻어 Cleanup 이 쓰게 한다. 접근성 트리가 없는 창도 최상위 창 요소는 있어 이 속성을 읽을 수 있다.
- **Doctor** — Orca CLI 경로를 고른 스킬은 실행마다 그 CLI 의 `skills get orca-computer-use` 가 exit 0 인지 다시 본다. 스킬을 만든 PC·시점과 돌리는 PC·시점이 다를 수 있다. 실패하면 조작하지 않고 그 사실을 보고한다.
- **Drive** — 접근성 트리가 있는 앱은 `AutomationId` → `Name` + `ControlType` 순으로 찾는다. UI Automation 경로는 패턴을 쓴다: 버튼 `InvokePattern` · 입력 `ValuePattern.SetValue` · 목록 항목 `SelectionItemPattern.Select` · 체크박스 `TogglePattern` · 펼침 `ExpandCollapsePattern`. 트리가 있는 앱에서 좌표 클릭·`SendKeys` 는 마지막 수단이고, AutomationId 가 없는 컨트롤이 많으면 그것이 지도 `Gotchas` 와 제품 쪽 보고 대상이다(XAML 의 `AutomationProperties.AutomationId`). 접근성 트리가 없는 창은 좌표가 유일한 수단이라 결함 보고 대상이 아니다.
- **Evidence** — 대상 창의 스크린샷(Orca CLI 경로면 그 CLI 의 스크린샷, UI Automation 경로면 `System.Drawing` 으로 창 `BoundingRectangle` 을 캡처 — 앱 제목이 보이게) + 트리가 있으면 조작 전후의 트리 덤프(이름·AutomationId·ControlType·값) + 부수 효과(쓴 파일·레지스트리·DB)를 앱 밖에서 다시 읽은 결과. 접근성 트리가 없는 창은 조작 전후 스크린샷과 부수 효과가 증거다.
- **Cleanup** — Launch 가 남긴 PID 만 `Stop-Process -Id` 로 내린다. 같은 이름의 다른 인스턴스(사용자가 연 앱)는 건드리지 않는다.
- **함정**
  - UI Automation 은 **같은 사용자 세션의 보이는 데스크톱**에서만 돈다 — 잠긴 화면·서비스 세션·원격 데스크톱 최소화에서는 요소를 못 찾는다. Doctor 가 데스크톱이 잠기지 않았는지 본다.
  - 앱이 관리자 권한으로 돌면 일반 권한 스크립트가 그 창을 조작하지 못한다(UIPI).
  - WinUI 3 의 일부 컨트롤은 트리가 늦게 채워진다 — 찾기 전에 기대 요소의 출현을 기다린다.
  - DPI 배율이 스크린샷 좌표를 바꾼다 — 좌표를 하드코딩하지 않고 조작할 때마다 직전 스크린샷에서 읽는다. 스크린샷 픽셀과 클릭 좌표의 환산은 Orca CLI 경로면 orca-computer-use 출력을 따르고, UI Automation 경로면 캡처를 `BoundingRectangle` 기준으로 한다.
  - **접근성 트리가 없는 창의 click·scroll 응답 `ok`(`verification.state: unverified` — 합성 입력)는 증명이 아니다** — 결과는 조작 뒤 스크린샷과 앱 상태 읽기(앱 CLI·저장 파일)로 판정한다.
  - **Read 도구가 큰 스크린샷을 줄여 보이면(머리에 「Multiply coordinates by N」) 표시 좌표에 그 축소비 N 을 곱해 원본 픽셀로 되돌린 뒤 캡처 배율로 나눠 클릭 좌표를 낸다** — 축소비를 빼면 클릭이 엉뚱한 자리에 간다. orca-computer-use 출력은 이 축소를 모른다.
  - **입력이 없으면 프레임을 다시 그리지 않는 렌더러(gpui·게임 엔진 등)는 판정이 걸린 장면을 두 번 찍어 같은지 본다** — 한 장은 조작 전 프레임일 수 있다.

## 격리 불가 앱 (단일 인스턴스 · 공유 데이터 폴더 · 같은 이름의 실사용 판)

두 인스턴스를 나란히 띄울 수 없거나, 데이터 폴더를 옮길 수 없거나, 사용자가 실제로 쓰는 판이 같은 실행 파일 이름으로 떠 있는 앱이다. 생성할 스킬의 「전제」 절에 해당하는 것을 적고, Launch 와 Drive 가 아래를 지킨다.

- **이미 떠 있는지는 실행 경로·프로세스 이름이 아니라 앱 자신의 단일 인스턴스 수단(명명 뮤텍스·락 파일·포트)으로 판정한다 — 빌드 전과 띄우기 직전에 두 번 보고, 떠 있으면 Launch 를 거부하고 그 사실을 보고한다. 끄지 않는다** — 산출물을 다른 폴더에 복사해 띄운 인스턴스는 경로 필터에 안 보인다. 그것을 놓친 Launch 는 단일 인스턴스에 막혀 exit 0 으로 물러나고, 뒤이은 조작이 남이 띄운 앱에 닿는다(Karina 2026-10-25).
- **Launch 가 실패한 뒤에는 조작 CLI 로 아무 명령도 보내지 않는다** — 그 CLI 가 붙는 것은 지금 떠 있는 남의 인스턴스다.
- **같은 실행 파일 이름의 실사용 판이 있으면 조작 지목과 종료를 모두 Launch 가 남긴 PID 로만 한다** — 이름으로 지목하거나 `taskkill /IM <이름>` 으로 내리면 사용자가 쓰는 판을 잡거나 죽인다. 에이전트 자신이 그 판 안에서 돌고 있을 수도 있다.
- **데이터 폴더를 옮길 수 없으면 이번 실행이 만든 것(탭·창·항목)만 조작·단언·정리한다** — 개발자가 쌓은 기존 상태는 실행마다 달라, 그 수나 이름을 단언하면 판정이 흔들리고 지우면 사용자 데이터를 잃는다. 기존 상태를 바꿔야 하는 시나리오는 먼저 사본을 떠 두고 끝나면 되돌린다.
