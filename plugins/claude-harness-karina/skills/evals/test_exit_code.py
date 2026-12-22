"""
    python skills/evals/test_exit_code.py

변이 실증(2026-09-08): `exit_code`의 `unobserved` 산출을 0으로 고정하면 관측 실패 축
3건이 red 가 된다 — 판정식을 `failed`만 보도록 되돌린 것과 같은 상태다.
변이 실증(2026-10-04): `judge_case` 의 trigger 판정을 종전의 `skill in triggered` 로 되돌리면
ⓑ(다른 스킬이 먼저 뜬 오라우팅)·ⓒ 2건이 red 가 된다.
"""
import contextlib
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
from unittest import mock

_HERE = os.path.dirname(os.path.abspath(__file__))
_SPEC = importlib.util.spec_from_file_location(
    "trigger_eval", os.path.join(_HERE, "trigger_eval.py"))
_TE = importlib.util.module_from_spec(_SPEC)
_SPEC.loader.exec_module(_TE)


def _summary(**kw):
    """run 요약의 종료 코드 관련 필드만 담은 최소 딕셔너리."""
    base = {"failed": 0, "error": 0, "timeout": 0}
    base.update(kw)
    return base


CASES = [
    # (이름, run 요약 목록, 기대 exit)
    ("error 1건 → 관측 실패", [_summary(error=1)], 2),
    ("timeout 1건 → 관측 실패", [_summary(timeout=1)], 2),
    ("fail 만 → 품질 저하", [_summary(failed=1)], 1),
    ("전부 0 → 통과", [_summary()], 0),
    ("--isolation both 한쪽만 error", [_summary(), _summary(error=1)], 2),
    ("--isolation both fail 만", [_summary(failed=2), _summary()], 1),
]


def _neg(status, triggered, fired):
    """should-not-trigger 케이스 1건의 summarize 관련 필드만 담은 최소 딕셔너리."""
    return {"expect": "no-trigger", "status": status,
            "triggered": triggered, "fired": fired}


# 오발동 게이트 ②-b — `triggered` 가 채워진 `timeout` 을 대조에 포함하는가.
#   그 케이스는 **발동 관측이 이미 끝났고**(스킬이 떴다) 못 끝낸 것은 그 뒤의 턴뿐이라,
#   빼면 진짜 오발동이 관측 실패 뒤에 숨는다. 반대로 `triggered` 가 빈 순수 timeout 까지
#   넣으면 관측 실패가 품질 저하로 둔갑하므로 그쪽은 종전대로 뺀다.
# (이름, cases, 기대 judged_negative, 기대 false_trigger_rate)
SUMMARIZE_CASES = [
    ("triggered 채워진 timeout -> 대조 포함",
     [_neg("timeout", ["karina:plan"], True)], 1, 1.0),
    ("triggered 빈 timeout -> 대조 제외",
     [_neg("timeout", [], False)], 0, None),
    ("판정된 pass + triggered 채워진 timeout -> 분모 2",
     [_neg("pass", [], False), _neg("timeout", ["karina:plan"], True)], 2, 0.5),
    ("error 는 triggered 가 있어도 제외(관측 실패)",
     [_neg("error", ["karina:plan"], True)], 0, None),
]


def _case(expect, route_to=None):
    """판정에 쓰이는 케이스 필드만 담은 최소 딕셔너리 — 목표 스킬은 늘 `karina:plan`."""
    c = {"skill": "karina:plan", "expect": expect}
    if route_to:
        c["route_to"] = route_to
    return c


_IMPL, _DBG, _TARGET = "karina:implement", "karina:karina-systematic-debugging", "karina:plan"
_MAXT = "error_max_turns"

# 판정 갈래 — 「목록 안에 있는가」가 아니라 **첫 발동이 누구인가**로 가르는가.
#   종전 판정은 목표가 둘째로 떠도 PASS 였다(다른 스킬이 먼저 뜬 오라우팅을 못 잡는다).
#   ⓑ·ⓘ·ⓙ 가 그 사각을 재는 축이고, 판정을 `skill in triggered` 로 되돌리면 ⓑ 가 red 가 된다.
# (이름, case, triggered, stop_reason, timed_out, 기대 status, 기대 fired)
JUDGE_CASES = [
    ("ⓐ trigger·목표 첫 발동 -> pass", _case("trigger"), [_TARGET], None, False, "pass", True),
    ("ⓑ trigger·다른 스킬 먼저 -> fail", _case("trigger"), [_IMPL, _TARGET], None, False, "fail", False),
    ("ⓒ trigger·무발동·턴 소진 -> inconclusive", _case("trigger"), [], _MAXT, False, "inconclusive", False),
    ("ⓓ trigger·무발동·정상 종료 -> fail", _case("trigger"), [], "success", False, "fail", False),
    ("ⓔ no-trigger·목표 발동 -> fail", _case("no-trigger"), [_TARGET], None, False, "fail", True),
    ("ⓕ no-trigger·다른 스킬 발동 -> pass", _case("no-trigger"), [_IMPL], None, False, "pass", False),
    ("ⓖ no-trigger·무발동·턴 소진 -> pass", _case("no-trigger"), [], _MAXT, False, "pass", False),
    ("ⓗ no-trigger·route_to 첫 발동 -> pass", _case("no-trigger", _IMPL), [_IMPL], None, False, "pass", False),
    ("ⓘ no-trigger·route_to·제3 스킬 먼저 -> fail", _case("no-trigger", _IMPL), [_DBG, _IMPL], None, False, "fail", False),
    ("ⓙ no-trigger·route_to·목표 먼저 -> fail", _case("no-trigger", _IMPL), [_TARGET], None, False, "fail", True),
    ("ⓚ no-trigger·route_to·무발동·턴 소진 -> inconclusive", _case("no-trigger", _IMPL), [], _MAXT, False, "inconclusive", False),
    ("ⓛ no-trigger·route_to·무발동·정상 종료 -> fail", _case("no-trigger", _IMPL), [], "success", False, "fail", False),
    ("ⓜ timeout·trigger·목표 첫 발동 -> timeout·fired", _case("trigger"), [_TARGET], None, True, "timeout", True),
    ("ⓝ timeout·no-trigger·목표 발동 -> timeout·fired", _case("no-trigger"), [_TARGET], None, True, "timeout", True),
]


def _line(*blocks):
    """stream-json 의 assistant 한 줄."""
    return json.dumps({"type": "assistant", "message": {"content": list(blocks)}})


# 조기 종료 갈래 — **어느 스킬이든** 첫 Skill 호출에서 끊는가. 목표 스킬만 보면
#   no-trigger 케이스가 다른 스킬이 뜬 뒤에도 끝까지 돌아 첫 발동 판정과 비용이 갈린다.
# (이름, 줄, 기대)
STOP_CASES = [
    ("ⓞ Skill tool_use 줄(목표 아닌 스킬) -> 끊는다",
     _line({"type": "tool_use", "name": "Skill", "input": {"skill": _DBG}}), True),
    ("ⓞ 다른 tool_use 줄 -> 계속", _line({"type": "tool_use", "name": "Read", "input": {}}), False),
    ("ⓞ 텍스트 줄 -> 계속", _line({"type": "text", "text": "Skill 을 부를까 한다"}), False),
]

# 진단 부착 갈래 — FAIL 이면 원인 분류 재료(`tool_calls`)가 결과에 남는가. 진단이
#   「미발동」에만 붙으면 오발동·오라우팅 FAIL 은 원인을 가를 재료 없이 남는다.
# (이름, status, 기대 tool_calls 존재)
DIAG_CASES = [
    ("ⓟ fail 결과 -> 진단 있음", "fail", True),
    ("ⓟ pass 결과 -> 진단 없음", "pass", False),
]

DIAG_PRINT_CASES = [
    ("ⓥ fail 결과 -> 진단 줄에 세 필드", "fail", ["error_max_turns", "Read", "Skill", "되물음"]),
    ("ⓥ pass 결과 -> 진단 줄 없음", "pass", []),
]

# (이름, init 의 skills, 기대 누락 목록)
LOAD_CASES = [
    ("ⓠ 스킬 전부 로드 -> 누락 없음", ["karina:plan", "karina:implement", "other:x"], []),
    ("ⓠ 스킬 하나 빠짐 -> 그 이름", ["karina:plan", "other:x"], ["karina:implement"]),
]
# 수동 호출 갈래 — frontmatter 의 `disable-model-invocation: true` 스킬은 init 에서 빠질 수 있어 요구하지
#   않는다. 본문에만 그 문자열이 있거나 값이 false 인 스킬은 계속 요구한다(문자열 검색 구현을 가른다).
MANUAL_SKILLS = {
    "manual": "---\nname: manual\ndisable-model-invocation: true\n---\n본문\n",
    "body-only": "# body-only\n\ndisable-model-invocation: true\n",
    "false-value": "---\nname: false-value\ndisable-model-invocation: false\n---\n본문\n",
}
MANUAL_CASES = [
    ("ⓢ 수동 호출 스킬 미로드 -> 누락 아님",
     ["karina:plan", "karina:implement", "karina:body-only", "karina:false-value"], []),
    ("ⓢ 본문 문자열·false 값 스킬 미로드 -> 누락",
     ["karina:plan", "karina:implement"], ["karina:body-only", "karina:false-value"]),
]


def _call(mod, name, *args):
    """대상 함수를 부르되 예외·부재를 값으로 돌려 그 케이스만 FAIL 로 세게 한다 —
    한 갈래의 예외가 나머지 갈래의 판정을 가리지 않게 한다."""
    try:
        return getattr(mod, name)(*args)
    except Exception as e:  # 판정 대상의 결함을 FAIL 로 보이기 위한 것이라 넓게 받는다
        return f"<{type(e).__name__}: {e}>"


# stderr 배수 갈래 — `run_claude` 가 stderr 분량과 무관하게 첫 Skill 줄을 잡는가. stdout 만 읽고 stderr 파이프를
#   쌓아 두면 자식이 stderr 쓰기에서 막혀 Skill 줄이 오지 않고, 케이스가 watchdog 까지 붙잡혀 timeout 으로 버려진다.
#   claude 대신 stderr 200KB 를 먼저 쓰는 가짜 프로세스를 끼운다(모델 호출 없음). `kill_tree` 의 taskkill 도
#   `subprocess.run` → `Popen` 을 거치므로 claude 명령만 바꿔 끼운다.
_STDERR_FILL = 200_000


def _run_claude_drains_stderr():
    skill_line = _line({"type": "tool_use", "name": "Skill", "input": {"skill": "karina:plan"}})
    fake = ("import sys, time\nsys.stderr.write('e' * %d)\nsys.stderr.flush()\n"
            "print(%r, flush=True)\ntime.sleep(30)\n" % (_STDERR_FILL, skill_line))
    real_popen = _TE.subprocess.Popen

    def fake_popen(cmd, *a, **kw):
        if isinstance(cmd, list) and cmd[:1] == ["claude"]:
            cmd = [sys.executable, "-c", fake]
        return real_popen(cmd, *a, **kw)

    saved_timeout = _TE.CASE_TIMEOUT_SEC
    _TE.subprocess.Popen, _TE.CASE_TIMEOUT_SEC = fake_popen, 8
    try:
        with tempfile.TemporaryDirectory() as ws:
            lines, stderr, timed_out = _TE.run_claude("q", ws, None, None, None)
    except Exception as e:  # 판정 대상의 결함을 FAIL 로 보이기 위한 것이라 넓게 받는다
        return False, f"<{type(e).__name__}: {e}>"
    finally:
        _TE.subprocess.Popen, _TE.CASE_TIMEOUT_SEC = real_popen, saved_timeout
    caught = any(_TE.is_skill_call(l) for l in lines)
    ok = (not timed_out) and caught and len(stderr) >= _STDERR_FILL
    return ok, f"timed_out={timed_out} · Skill 줄={caught} · stderr {len(stderr)}자"


STDERR_PROBES = [_run_claude_drains_stderr]

_PARALLEL_JOBS = 3
_PARALLEL_CASES = 7


def _run_suite_parallel(mod=_TE):
    cases = [{"id": f"par-{i}", "skill": "karina:plan", "expect": "trigger",
              "workspace": "plain", "query": "q"} for i in range(_PARALLEL_CASES)]
    lock = mod.threading.Lock()
    state = {"now": 0, "peak": 0, "clash": False}
    in_use = set()

    def fake_run_case(case, cfg, model, effort, workspaces):
        held = {("cfg", cfg), ("ws", workspaces["plain"])}
        with lock:
            state["now"] += 1
            state["peak"] = max(state["peak"], state["now"])
            if held & in_use:
                state["clash"] = True
            in_use.update(held)
        mod.time.sleep(0.3 if case["id"] == "par-0" else 0.05)
        with lock:
            state["now"] -= 1
            in_use.difference_update(held)
        result = {"id": case["id"], "skill": case["skill"], "expect": "trigger", "status": "pass",
                  "fired": True, "triggered": ["karina:plan"], "duration_sec": 0.0}
        return result, {"model": "m"}

    saved = (mod.run_case, mod.build_workspace, mod.assert_plugin_loaded)
    mod.run_case = fake_run_case
    mod.build_workspace = lambda kind, dest: os.makedirs(dest, exist_ok=True)
    mod.assert_plugin_loaded = lambda init_ev, isolation: {"ok": True}
    try:
        out = mod.run_suite(cases, "isolated", None, "medium", _PARALLEL_JOBS)
    except Exception as e:
        return False, f"<{type(e).__name__}: {e}>"
    finally:
        mod.run_case, mod.build_workspace, mod.assert_plugin_loaded = saved
    order = [c["id"] for c in out["cases"]] == [c["id"] for c in cases]
    ok = order and state["peak"] == _PARALLEL_JOBS and not state["clash"]
    return ok, f"순서 유지={order} · 동시 최대 {state['peak']}(기대 {_PARALLEL_JOBS}) · 설정·워크스페이스 겹침={state['clash']}"


PARALLEL_PROBES = [_run_suite_parallel]


def _effort_run(argv):
    real_popen = _TE.subprocess.Popen
    init = json.dumps({"type": "system", "subtype": "init", "model": "m"})
    skill = _line({"type": "tool_use", "name": "Skill", "input": {"skill": "karina:worktree-cleanup"}})
    fake = "print(%r, flush=True)\nprint(%r, flush=True)\n" % (init, skill)
    seen = []

    def fake_popen(cmd, *a, **kw):
        if isinstance(cmd, list) and cmd[:1] == ["claude"]:
            seen.append(cmd)
            cmd = [sys.executable, "-c", fake]
        return real_popen(cmd, *a, **kw)

    out = io.StringIO()
    with mock.patch.object(_TE.subprocess, "Popen", fake_popen), \
            mock.patch.object(_TE.shutil, "which", lambda name: name), \
            mock.patch.object(_TE, "prepare_isolated_config", tempfile.mkdtemp), \
            mock.patch.object(_TE, "build_workspace", lambda kind, dest: os.makedirs(dest, exist_ok=True)), \
            mock.patch.object(_TE, "assert_plugin_loaded", lambda init_ev, isolation: {"ok": True}), \
            mock.patch.object(sys, "argv", ["trigger_eval.py", "--filter", "wt-pos-1", *argv]), \
            contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        try:
            _TE.main()
        except SystemExit:
            pass
    cmd = seen[0] if seen else []
    options = cmd[:cmd.index("--")] if "--" in cmd else []
    passed = options[options.index("--effort") + 1] if "--effort" in options else None
    return passed, out.getvalue()


def _effort_passed(argv, want):
    passed, _ = _effort_run(argv)
    return passed == want, f"claude 가 받은 effort={passed} (기대 {want})"


def _effort_in_header(want):
    _, out = _effort_run(["--effort", want])
    shown = [l.strip() for l in out.splitlines() if l.strip().startswith("effort:")]
    return shown == [f"effort: {want}"], f"머리의 effort 줄={shown}"


EFFORT_PROBES = [
    ("인자가 없으면 medium 을 명시해 넘긴다", lambda: _effort_passed([], "medium")),
    ("--effort 로 준 값을 질의 앞 옵션으로 넘긴다", lambda: _effort_passed(["--effort", "high"], "high")),
    ("실행 머리에 effort 를 찍는다", lambda: _effort_in_header("low")),
]


def _workspace_is_committed_repo(kind):
    with tempfile.TemporaryDirectory() as root:
        ws = os.path.join(root, kind)
        try:
            _TE.build_workspace(kind, ws)
            head = subprocess.run(["git", "-C", ws, "rev-parse", "--verify", "-q", "HEAD"],
                                  capture_output=True, text=True, encoding="utf-8", errors="replace")
            dirty = subprocess.run(["git", "-C", ws, "status", "--porcelain", "--untracked-files=all"],
                                   capture_output=True, text=True, encoding="utf-8", errors="replace")
        except Exception as e:  # 판정 대상의 결함을 FAIL 로 보이기 위한 것이라 넓게 받는다
            return False, f"<{type(e).__name__}: {e}>"
        ok = head.returncode == 0 and dirty.returncode == 0 and not dirty.stdout.strip()
        return ok, f"HEAD={'있음' if head.returncode == 0 else '없음'} · 미커밋 {len(dirty.stdout.splitlines())}줄"


with open(_TE.CASES_JSON, encoding="utf-8") as _fh:
    WORKSPACE_KINDS = sorted({c["workspace"] for c in json.load(_fh)["cases"]})


def main():
    failed = 0
    for probe in STDERR_PROBES:
        ok, detail = probe()
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] ⓡ stderr {_STDERR_FILL}자를 먼저 써도 첫 Skill 줄에서 끝난다: {detail}")
    for probe in PARALLEL_PROBES:
        ok, detail = probe()
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] ⓙ 동시 {_PARALLEL_JOBS} 로 돌려도 케이스 순서대로 내고 워커마다 설정 폴더·워크스페이스가 따로다: {detail}")
    for name, probe in EFFORT_PROBES:
        ok, detail = probe()
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] ⓧ {name}: {detail}")
    for kind in WORKSPACE_KINDS:
        ok, detail = _workspace_is_committed_repo(kind)
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] ⓦ 워크스페이스 {kind} 는 미커밋 없는 git 레포다: {detail}")
    for name, case, triggered, stop, timed_out, want_s, want_f in JUDGE_CASES:
        got = _call(_TE, "judge_case", case, triggered, stop, timed_out)
        ok = got == (want_s, want_f)
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] {name}: {got} (기대 {(want_s, want_f)})")
    for name, line, want in STOP_CASES:
        got = _call(_TE, "is_skill_call", line)
        ok = got == want
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] {name}: {got} (기대 {want})")
    for name, status, want in DIAG_CASES:
        result = {"status": status}
        _call(_TE, "attach_diagnostics", result, "success", ["Read", "Skill"], "끝")
        got = "tool_calls" in result
        ok = got == want
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] {name}: tool_calls {'있음' if got else '없음'}")
    for name, status, want_parts in DIAG_PRINT_CASES:
        result = {"status": status}
        _call(_TE, "attach_diagnostics", result, "error_max_turns", ["Read", "Skill"], "되물음")
        lines = _call(_TE, "diagnostic_lines", result)
        text = "\n".join(lines) if isinstance(lines, list) else str(lines)
        ok = isinstance(lines, list) and (all(p in text for p in want_parts) if want_parts else not lines)
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] {name}: {lines!r}")
    with tempfile.TemporaryDirectory() as plugin_dir:
        for skill in ("plan", "implement"):
            os.makedirs(os.path.join(plugin_dir, "skills", skill))
            open(os.path.join(plugin_dir, "skills", skill, "SKILL.md"), "w").close()
        for name, loaded, want in LOAD_CASES:
            got = _call(_TE, "missing_skills", loaded, plugin_dir)
            ok = got == want
            failed += 0 if ok else 1
            print(f"[{'PASS' if ok else 'FAIL'}] {name}: {got} (기대 {want})")
    with tempfile.TemporaryDirectory() as plugin_dir:
        for skill in ("plan", "implement", *MANUAL_SKILLS):
            os.makedirs(os.path.join(plugin_dir, "skills", skill))
            with open(os.path.join(plugin_dir, "skills", skill, "SKILL.md"), "w",
                      encoding="utf-8") as f:
                f.write(MANUAL_SKILLS.get(skill, ""))
        for name, loaded, want in MANUAL_CASES:
            got = _call(_TE, "missing_skills", loaded, plugin_dir)
            ok = got == want
            failed += 0 if ok else 1
            print(f"[{'PASS' if ok else 'FAIL'}] {name}: {got} (기대 {want})")
    for name, summaries, want in CASES:
        got = _TE.exit_code(summaries)
        ok = got == want
        failed += 0 if ok else 1
        print(f"[{'PASS' if ok else 'FAIL'}] {name}: exit {got} (기대 {want})")
    for name, cases, want_n, want_rate in SUMMARIZE_CASES:
        s = _TE.summarize(cases)
        got_n, got_rate = s["judged_negative"], s["false_trigger_rate"]
        ok = (got_n == want_n) and (got_rate == want_rate)
        failed += 0 if ok else 1
        mark = "PASS" if ok else "FAIL"
        print(f"[{mark}] {name}: judged_negative {got_n} (기대 {want_n})"
              f" · 오발동률 {got_rate} (기대 {want_rate})")
    total = (len(CASES) + len(SUMMARIZE_CASES) + len(JUDGE_CASES)
             + len(STOP_CASES) + len(DIAG_CASES) + len(DIAG_PRINT_CASES) + len(LOAD_CASES)
             + len(MANUAL_CASES) + len(STDERR_PROBES) + len(PARALLEL_PROBES)
             + len(EFFORT_PROBES) + len(WORKSPACE_KINDS))
    print(f"\n결과: {total - failed}/{total} PASS")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
