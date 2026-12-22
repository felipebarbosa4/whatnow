# WhatNow

An English-first endgame routine planner for **WoW: Forever**. WhatNow starts at the supported level cap, currently 60. A short welcome explains the guide and saves your character's default focus and PvE/PvP preference.

Auto chooses from the character's verified options. The HUD shows an arrow for the current mapped leg. Use Settings to start a play window, change your content preference or pursue an item. A ready nearby recurring hand-in can gain priority before a confirmed reset. Open Details to see the reason or a covered acquisition path, such as the Seal of Ascension route to Beaststalker's Tunic. See the build evidence for covered behavior and outstanding client checks.

Download a candidate for WoW: Forever 1.60.1 builds 71346, 71427, 71542 and 71619 and check its current coverage before installing. [Releases](https://github.com/felipebarbosa4/whatnow/releases) · [Installation](docs/INSTALL.md) · [71619 evidence](docs/validation/FOREVER_71619.md) · [71542 evidence](docs/validation/FOREVER_71542.md) · [71427 evidence](docs/validation/FOREVER_71427.md) · [71346 evidence](docs/validation/FOREVER_71346.md)

[Roadmap / Epic #2](https://github.com/felipebarbosa4/whatnow/issues/2) · [Issues](https://github.com/felipebarbosa4/whatnow/issues) · [Contributing](CONTRIBUTING.md) · [Development workflow](docs/ISSUE_TRACKING.md)

For the latest verified delivery and next development action, start at [Project state](PROJECT_STATE.md).

## Minimal guidance and autonomous delivery

After setup, default play shows one direction/current destination and one English benefit or action phrase of at most three words. Auto guidance handles planning and progression. Explanations, settings and Next open on request. The player performs gameplay actions. The simulated preview starts after setup.

## Complete all-class plan

The [product plan](docs/plan/PRODUCT_PLAN.md) defines the full scope. The [acceptance matrix](docs/plan/ACCEPTANCE_MATRIX.md) indexes 80 scenarios and links the scoped verification evidence. Runtime Issues and live-client gates remain linked from the central Epic.

## Start here

- Open [the design preview](docs/preview/README.md): download or clone the repository, then open `docs/preview/index.html` in a browser. It runs locally with bundled icons and explicit simulated data.
- Read [the planner specification](docs/design/PLANNER_SPEC.md) for goals, prerequisites, evidence, recurrence, ranking and completion rules.
- Read [the UI specification](docs/design/UI_SPEC.md) for the single-cue default, three-word copy, optional details and uncertainty states.
- Read [the database design](docs/design/SCHEMA.md), [sources](docs/design/SOURCES.md) and [update policy](docs/design/UPDATE_POLICY.md).

Build the installable candidate with `python3 tools/build_addon.py`. Extract the
`WhatNow` folder into the installed Forever client's `Interface/AddOns` folder.
The archive targets interface 16001 and builds 71346, 71427, 71542 and 71619. Use `/whatnow` for details
and `/whatnow settings` for optional controls. The development replay runs with
`python3 tests/run_addon.py` and Lua 5.1.

The [class coverage report](docs/validation/RELEASE_COVERAGE.md) lists the exact
ZIP tested, simulated build and faction inputs, and remaining live checks.
To reproduce it on a trusted build, run `python3 tests/run_coverage.py path/to/trusted.zip`.

Open Journal > Gear with `/whatnow gearplan` to see covered acquisition opportunities. Select a role and focus for the active
talent loadout, then use **Follow** to make Gear the current goal. Select a row to inspect costs, compare equipment, or copy
a TomTom `/way` command for a verified destination.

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
| Database | 25 tables, 33 activity templates, 29 game and design facts, 16 source records |
| Live state | All eight character/runtime tables are empty |
| Actionable gameplay in the authoring database | Zero entries. The addon draws its current character context from the client. |
| Interface | Standalone English preview with simulated controls and bundled licensed icons |
| Validation | Catalog structure/evidence regressions and focused preview state checks |
| Broader acceptance | Scoped runtime replays and rendered simulation checks are recorded separately from live-client acceptance. |
| Updates | Source ownership, cadence, review and rollback policy documented; no background updater is running |

Counts describe the initial catalog, not verified quests or production-ready routes. Current gaps and changes are tracked in [the Epic](https://github.com/felipebarbosa4/whatnow/issues/2).

## Data principles

Game facts, product design decisions and character observations have separate evidence. Unknown values stay unknown. A different WoW variant, an old guide or a missing observation cannot establish current Forever eligibility. Market prices, coordinates, resets and completion must have the right scope and freshness before they can drive a recommendation.

The authoring database uses `catalog/seed.json` and `catalog/schema.sql`. The installable addon compiles the reviewed runtime pack from `catalog/runtime.json`. Source changes are reviewed in Issues and PRs. User progress and personal observations stay on the player's machine.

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
