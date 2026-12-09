# WhatNow

An English-first routine planner for **WoW: Forever**: open the game, follow the next useful direction and see a short benefit label. Goals, session length and explanations are optional controls.

The addon runtime starts from already accepted quests in the Forever quest log. It uses current native evidence to select the next step and exposes the plan behind the single guidance cue. See the [build-specific coverage and evidence](docs/validation/FOREVER_71346.md).

[Roadmap / Epic #2](https://github.com/felipebarbosa4/whatnow/issues/2) · [Issues](https://github.com/felipebarbosa4/whatnow/issues) · [Contributing](CONTRIBUTING.md) · [Development workflow](docs/ISSUE_TRACKING.md)

## Minimal guidance and autonomous delivery

The latest owner contract is [AUTONOMOUS_DELIVERY.md](docs/plan/AUTONOMOUS_DELIVERY.md), tracked in [#21](https://github.com/felipebarbosa4/whatnow/issues/21). Default play shows one direction/current destination and one English benefit or action phrase of at most three words. Auto guidance handles planning and progression; explanations, settings and Next are available on request. The player performs gameplay actions. The existing preview has not yet been redesigned to this contract.

## Complete all-class plan

Start with [the complete product plan](docs/plan/PRODUCT_PLAN.md) and [the Codex implementation handoff](docs/plan/CODEX_HANDOFF.md). The plan covers contextual professions, gear, quests, gold, maps, flights and Hearthstone use/save decisions for every supported class. It includes a proposed architecture and 80 planned acceptance scenarios; these are not implemented addon features. Work is tracked under [#15](https://github.com/felipebarbosa4/whatnow/issues/15) and the central Epic.

## Start here

- Open [the design preview](docs/preview/README.md): download or clone the repository, then open `docs/preview/index.html` in a browser. It runs locally with bundled icons and explicit simulated data.
- Read [the planner specification](docs/design/PLANNER_SPEC.md) for goals, prerequisites, evidence, recurrence, ranking and completion rules.
- Read [the UI specification](docs/design/UI_SPEC.md) for the single-cue default, three-word copy, optional details and uncertainty states.
- Read [the database design](docs/design/SCHEMA.md), [sources](docs/design/SOURCES.md) and [update policy](docs/design/UPDATE_POLICY.md).

Build the installable candidate with `python3 tools/build_addon.py`. Extract the
`WhatNow` folder into the installed Forever client's `Interface/AddOns` folder.
The archive targets interface 16001 and build 71346. Use `/whatnow` for details
and `/whatnow settings` for optional controls. The development replay runs with
`python3 tests/run_addon.py` and Lua 5.1.

## Build the database

Use Python 3 with SQLite JSON support. The builder and validator use the standard library; no package installation or network request is needed.

```bash
python3 catalog/build_database.py
python3 catalog/validate_database.py --expect-empty-runtime --as-of 2026-12-08
python3 catalog/validate_database.py --self-test
node docs/preview/check_preview.cjs
python3 tools/check_issue_links.py --self-test
```

The explicit date checks the original research snapshot. It does not refresh the evidence. A later data review must check the actual sources and their applicability.

Outputs go to ignored `build/`:

- `whatnow_catalog.sqlite` — authoring database.
- `whatnow_catalog.json` — portable catalog export.

For a repeat build, use `python3 catalog/build_database.py --force`. The builder refuses to overwrite a database containing character or runtime rows, including with `--force`.

## What the foundation contains

| Area | Current state |
| --- | --- |
| Database | 25 tables; 33 activity templates; 28 game/design facts; 16 source records |
| Live state | All eight character/runtime tables are empty |
| Actionable gameplay | Zero entries; required character context and verified bindings are not yet established |
| Interface | Standalone English preview with simulated controls and bundled licensed icons |
| Validation | Catalog structure/evidence regressions and focused preview state checks |
| Broader acceptance | 80 all-class scenarios documented; full planner, minimal HUD and game-client acceptance remain pending |
| Updates | Source ownership, cadence, review and rollback policy documented; no background updater is running |

Counts describe the initial catalog, not verified quests or production-ready routes. Current gaps and changes are tracked in [the Epic](https://github.com/felipebarbosa4/whatnow/issues/2).

## Data principles

Game facts, product design decisions and character observations have separate evidence. Unknown values stay unknown. A different WoW variant, an old guide or a missing observation cannot establish current Forever eligibility. Market prices, coordinates, resets and completion must have the right scope and freshness before they can drive a recommendation.

The canonical inputs are `catalog/seed.json` and `catalog/schema.sql`. Generated databases are build artifacts. Source changes are reviewed in Issues and PRs; user progress and personal observations never belong in this repository.

## Repository map

| Path | Purpose |
| --- | --- |
| `catalog/` | Canonical seed, schema, builder, validator and maintenance queries |
| `docs/design/` | Planner, UI, schema, source and update specifications |
| `docs/preview/` | Standalone simulated interface, local icons and state regression check |
| `docs/ISSUE_TRACKING.md` | Issue priorities, states and completion rules |
| `.github/` | Issue forms, PR template and CI |
| `tools/check_issue_links.py` | Validate issue-linked branch/PR metadata |

## Issue-first development

Every feature, bug, data correction, research gap, QA task and infrastructure change starts with a GitHub Issue. Search open and closed Issues first. Work in an issue-numbered branch, open a linked PR, and record the checks actually performed. Close the Issue only after its acceptance criteria are met and the change is integrated and verified.

CI builds and validates the catalog, checks preview state transitions and validates issue links for PRs. It does not prove the sources are current or that the addon works in-game. Generated catalog artifacts are retained by CI for seven days; they are not an addon release.

## Attribution

Source references and reuse limits are in [SOURCES.md](docs/design/SOURCES.md). The preview's Lucide subset and its ISC/Feather MIT notice are in [docs/preview/vendor](docs/preview/vendor). Public availability of a source does not grant permission to copy a guide or database. This project is not an official Blizzard or WoW: Forever product.
