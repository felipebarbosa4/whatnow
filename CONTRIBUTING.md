# Contributing to WhatNow

## Before changing anything

1. Read [AGENTS.md](AGENTS.md) and the [issue workflow](docs/ISSUE_TRACKING.md).
2. Search open and closed [Issues](https://github.com/felipebarbosa4/whatnow/issues). Create or reuse one before starting a feature, fix, data update, research task, test or infrastructure change.
3. State the problem, scope/exclusions, acceptance criteria, dependencies and how the result will be checked.
4. Use an issue-numbered branch and keep the change within the Issue's scope.

The product, documentation, Issues and UI use English. The owner has authorized end-to-end Codex implementation under [AUTONOMOUS_DELIVERY.md](docs/plan/AUTONOMOUS_DELIVERY.md). Continue researched, scoped milestones through tested packaging; ordinary transitions do not need another owner approval. Describe existing foundation code separately from implemented addon behavior.

## Catalog changes

Edit `catalog/seed.json` or `catalog/schema.sql`, never only the generated database. Cite real sources and record their applicability and review dates. Keep missing values unknown. Separate original design choices from game facts. Respect source reuse restrictions and avoid copying entire guides or third-party databases.

Run the build, validator and applicable regression checks from [README.md](README.md). Do not upload private character observations or generated runtime data. Generated authoring artifacts belong in `build/`, which is ignored.

## Interface changes

Use the standalone preview for simulated demonstrations, and label them accordingly. The current preview predates the minimal-HUD contract. The target default is one direction/destination cue and one English phrase of at most three words; Next and explanations stay behind deliberate interaction. Preserve queue continuity, pause, defer and evidence-backed completion. Check actual compact rendering and word limits; record browser/layout/accessibility observations separately from state tests and game-client evidence.

## Pull requests

Use the PR template. Include `Refs #N` for partial work or `Closes #N` for complete Issue scope, plus the problem, resulting behavior, checks performed and remaining limitations. The branch must contain a referenced Issue number.

CI checks the metadata and verifies referenced Issues exist in this repository; a PR number is not an Issue substitute. CI also builds the catalog, runs evidence regressions and exercises the preview's reported state transitions. The check is a workflow signal, not a claim that repository branch protection has been configured.

Before merging, inspect current-head checks and applicable branch rules, obtain a separate review where available, and resolve material findings. Never bypass rules or use results from an older head. Update the Issue and Epic after integration. If manual browser or game evidence is still part of acceptance, leave that work open and identify the exact missing evidence.

## Source updates and security

The [update policy](docs/design/UPDATE_POLICY.md) defines intended review cadence. No source watcher is running yet. A fetch failure must not silently refresh a source's verification date. Use reviewed diffs and a reversible content release rather than changing live data in place.

Never post tokens, passwords, account exports, private logs or sensitive URLs in Issues or artifacts. Use minimal reproducible examples with invented test identities and explicitly simulated values.
