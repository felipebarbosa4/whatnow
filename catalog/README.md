# WhatNow catalog

This directory holds the canonical, reviewable inputs for the English-first planning foundation. It does not contain an installable WoW addon or any live character records.

## Files

- `seed.json`: curated activity templates, supported facts, original design rules, English text and source/update metadata.
- `schema.sql`: authoring and future local-state contracts with evidence gates.
- `build_database.py`: offline SQLite and JSON generation using Python's standard library.
- `validate_database.py`: structural validation and isolated evidence-gating regression checks.
- `review_queries.sql`: read-only maintenance queries; no downloader or scheduler.

## Build and validate

Run from the repository root with Python 3:

```bash
python3 catalog/build_database.py
python3 catalog/validate_database.py --expect-empty-runtime --as-of 2026-12-08
python3 catalog/validate_database.py --self-test
```

Default generated outputs are `build/whatnow_catalog.sqlite` and `build/whatnow_catalog.json`. They belong in build artifacts, not source control. To rebuild an existing empty-runtime catalog, add `--force` to the build command. The builder refuses to overwrite character/runtime data.

The explicit date above validates the original research snapshot; a later review must assess overdue sources and record fresh evidence rather than merely advancing that date. The draft catalog intentionally yields zero live actionable entries because no current character or bound gameplay context has been established.

## Editing rules

Create or update the relevant GitHub issue before changing a fact, requirement, source policy or activity. Change the canonical seed/schema, rebuild, validate, and attach the evidence and result to that issue or its linked pull request. Do not edit only a generated database.

Retain unknown values as unknown. Separate source-supported game facts from project design proposals. Keep actual entity IDs, source revisions and scopes traceable. Never add private character exports, account credentials, unrelated chat, or unsupported API claims.

See [schema documentation](../docs/design/SCHEMA.md), [planner specification](../docs/design/PLANNER_SPEC.md), [source registry](../docs/design/SOURCES.md) and [update policy](../docs/design/UPDATE_POLICY.md).
