# Notes verification map

> 생성할 기능 지도의 형태 예시다 — `../../SKILL.md` 3단계가 가리킨다. 원문은 pstack `create-verification-skill/references/feature-map-example/README.md`(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/skills/create-verification-skill/references/feature-map-example/README.md`) · Copyright (c) 2026 Lauren Tan · MIT(`https://github.com/cursor/plugins/blob/aa9d1dfec8a1e0a24e6cd71fb4f85d8ce66e75cb/pstack/LICENSE`). 원문 영문을 그대로 두었다 — 단 `NOTES_DATA_DIR` 과 증거 경로는 원문 `/tmp/notes-verify-$RUN_ID` 를 하니스 보관 루트 규약(`../../../TEMP-FILES.md`)의 찾는 순서에 맞춰 바꿨고, 「Features」 색인을 링크 목록에서 `닿는 코드` 열이 있는 표로 바꿨다(그 경로는 예시로 지은 것이다).

This directory is the maintained source for verifying the user-facing behavior of Notes. Read the index before driving the app, then use the matching feature file as the recipe.

## Baseline preconditions

- Launch Notes at `http://127.0.0.1:4173` with a disposable data directory.
- Set `NOTES_DATA_DIR="${LOCALAPPDATA:-$HOME/.local/share}/karina-plugin/verify/notes/$RUN_ID/data"` so concurrent runs do not share state.
- Seed notes titled `Quarterly plan` and `Grocery list`.
- Put `control-notes` and the `notes` CLI on `PATH`.
- Run `control-notes doctor` and require the expected URL, data directory, and build revision.
- Never drive an instance that was not started by this verification run.

## Driving conventions

- Start every recipe from the baseline state unless its preconditions say otherwise.
- Prefer ARIA roles and accessible names over CSS selectors or DOM position.
- Treat every command as literal. Keep quoted names and flags unchanged.
- Run browser actions through `control-notes browser`.
- Run terminal actions through `control-notes cli -- <command>`.
- Restore seeded data after a mutation. Do not remove proof artifacts during cleanup.

## Proof and skip reporting

- Capture the user action and the resulting state, not only the final screen.
- UI proof includes an ARIA snapshot and a screenshot with the app identity visible.
- CLI proof includes the command, stdout, stderr, and exit code.
- Mutation proof includes a read-only second view of the stored value.
- Record the feature ID and entry point used with every artifact.
- Report an unreachable path with the attempted command and the unmet precondition.
- Do not report a skipped entry point as verified through a different path.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior. It then uses exactly four H2 sections in this order.

1. `Sub-features` lists short IDs with one line for each behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with <harness>` starts with `Preconditions:` and uses labeled bullets that pair each user action with an exact command and observable result.
4. `Gotchas` lists traps that can waste or invalidate a verification run.

Keep implementation details out of the map. Name only user paths, stable handles, required state, commands, and observable proof. 소스 경로는 아래 색인의 `닿는 코드` 열에만 둔다 — 변경 검증이 바뀐 파일로 돌 기능을 고르는 근거다.

## Features

| 기능 | 무엇을 | 닿는 코드(바뀌면 이 기능을 돈다) |
|---|---|---|
| [Create a note](./create-note.md) | browser and CLI creation, cancellation, persistence, and cleanup | `src/editor/*` · `src/notes/store.*` · `cli/create.*` |
| [Search notes](./search.md) | toolbar, keyboard, and CLI search with matching, empty, and clear states | `src/search/*` · `src/toolbar/*` · `cli/search.*` |
