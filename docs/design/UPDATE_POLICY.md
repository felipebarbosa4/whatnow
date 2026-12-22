# WhatNow — Sources, ownership and update policy

**Version:** 0.2.0 design foundation  
**Research date:** December 8, 2026  
**Product language:** English (`enUS`)

## 1. What exists now

The authoring catalog generates a SQLite database and a portable JSON export in the ignored `build/` directory. The installable addon uses a separate, curated runtime pack generated from `catalog/runtime.json`. The pack records the covered build, class tokens, content and source reviews. Character observations and market data stay outside the catalog.

A maintainer follows the review cadence below. The addon runs offline with its bundled pack and current character observations.

## 2. Where each kind of information belongs

| Information | Authoritative location in this design | What may change it |
|---|---|---|
| Source registry, reviewed world facts and activity templates | Versioned authoring catalog; generated locally as `build/whatnow_catalog.sqlite` | Accepted source review or corrected in-client evidence |
| Source downloads and proposed changes | A separate future staging area, never the live catalog | An external maintainer or approved downloader |
| Product rules and English labels | Versioned project specification and catalog | Reviewed product change |
| Current character, inventory, quest progress and preferences | Character-specific local addon state | Public game observations or explicit manual confirmation |
| Price quotes and measured farm results | Local timestamped observations for the correct market | A supported scan, integration or manual entry |
| Current route and material reservations | A plan tied to a catalog revision and character | The planner, after checking affected observations |
| Installation package | A validated, immutable data release | An explicit publishing step after review |

The source catalog must never contain private character observations from all players. The runtime tables in this SQLite file document the local-state contract and are deliberately empty. They are not a cloud account database.

The authoring export is for inspection. The installed addon loads the generated Lua pack from its TOC. The addon version, pack revision, and character and domain save schemas are recorded separately in `Package.json`.

## 3. Where updates come from and when they are reviewed

The intervals are **product policy choices**, not game reset timings or guarantees that an upstream publisher updates on that schedule.

| Data class | Source | Planned review trigger | Acceptance rule |
|---|---|---|---|
| Hotfixes, content availability and announced unlocks | [Official Blizzard Forever hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281), linked official announcements | Every 24 hours; additionally when a new patch or release is reported | Scope the changed claim; verify effective time; quarantine incompatible older rules |
| Quests, NPCs, items, objectives, prerequisites and coordinates | Approved [Polestar data releases](https://github.com/fitzforge/polestar/releases) | Every 24 hours for a new `data-v*` release; after a client/ruleset change | Pin revision; validate licence, flavour, schema, source coverage and field-level differences |
| Optional QuestieDB integration | [Consumer documentation](https://github.com/Questie/QuestieDB/blob/master/README.md) and manifest | On dependency upgrades; weekly review while integrating | Verify the Forever flavour, API contract, missing-value semantics and applicable reuse rights |
| Goal recommendations, writ rules and reward strategy | The author guides listed in `SOURCES.md` | Weekly; immediately after a relevant hotfix or contradictory observation | Record a concise supported fact; review applicability to this character and patch |
| Community issues | Linked forum reports | Weekly triage or on a player report | A report opens a verification issue; it does not itself become a confirmed rule |
| Player progress and prerequisites | Current public game state, where supported | Login, relevant state changes, before starting a step and after a completion attempt | Preserve character identity, evidence origin, coverage and freshness |
| Daily and weekly eligibility | Verified recurrence rule plus current server period | Login after a reset, a supported reset update, and before a repeatable step | Require a known period and correct subject; never reset at local midnight by default |
| Recipe cooldowns | Current recipe-specific or verified shared cooldown state | After successful use, relevant updates and before a recommendation | Preserve the observed cooldown; never assume every recipe has a daily reset |
| Market values | Current local market evidence | New supported quote; review after the configurable freshness window | Default planning window: 30 minutes. Missing or stale data cannot prove profitability |
| Navigation | Verified map-frame coordinates and usable travel edges | Catalog changes; route changes; a reported navigation failure | Recheck destination, transport access and current origin; never make up coordinates |
| Preferences and goals | Explicit player choices plus a separately identified versioned Auto system policy | When a choice or applicable policy changes | Persist explicit choices and manual pause; no required login wizard; never relabel an automatic default as an observed preference |

The policy registry is also machine-readable in `update_policies`. The first planned review dates are stored in `sources.next_check_on`. These are due dates, not evidence that a job will run without a maintainer.

## 4. Source priority is field-specific

A single global source score is insufficient. An official hotfix is strong evidence for a changed rule. A current public character observation is the appropriate evidence for that character's inventory. A guide can suggest an efficient goal without proving current quest eligibility.

When sources disagree:

1. Confirm they refer to the same game flavour, build scope, faction, entity and effective period.
2. Distinguish an editorial recommendation from a mechanical requirement.
3. Preserve both statements and their provenance; do not silently average or overwrite them.
4. Prefer an applicable newer official correction for the affected mechanic.
5. Mark an unresolved hard requirement `conflicted`; it cannot authorize a route step.
6. Ask for the smallest observation that could resolve the conflict, when useful.

A future observation can establish current behaviour without proving every character, region or server has identical behaviour. Its scope stays attached.

A concrete exclusion is already recorded: Blizzard says the repeatable **Encrypted Twilight Texts** turn-in for Cenarion Circle reputation is intentionally unavailable. A generic Classic farming list must not enable that loop in this catalog. See the official hotfix source and `twilight-unavailable` fact.

## 5. What every review records

The schema separates source publication, review time, source revision, game applicability and effective dates. Keep these distinctions when adding importers:

- Original source URL and publisher.
- Source kind and intended use: official rule, editorial strategy, author dataset, community report or project design.
- Source revision, release family, and source publication date when known.
- Actual retrieval method, checked date, next review date and check outcome.
- Content hash only when the original bytes have actually been obtained and hashed.
- Applicable game flavour, patch/build, region, faction or character conditions.
- Exact supported statement and the evidence that supports or contradicts it.
- Effective start/end, review due date and unresolved limits.
- Reuse status and any required notice or attribution.

A successful page retrieval means the source was inspected. It does not mean its claims were tested in the game. A search-index excerpt is recorded as such. This release has no invented webpage checksums, no pinned upstream commit beyond what was actually observed, and no `client_verified` game facts.

An unreachable or unperformed check can be kept as a review attempt or linked as context. Supporting and contradicting verdicts require substantive evidence. Keep prior successful checks attached to the claims they support.

## 6. Controlled publication pipeline

**Discover → Stage → Compare → Review → Validate → Publish → Apply.**

Discovery is read-only. Stage incoming data against its original revision. Preserve the last accepted release while a candidate is being examined.

Compare changes by field: identifiers, prerequisites, costs, quantities, coordinates, recurrence, group access, rewards and availability. A large row-count change requires explanation; it is not automatically a successful upgrade. A record removed upstream is not automatically deleted from historical player progress.

Before publication, verify schema compatibility, foreign keys, dependency cycles, evidence coverage, source scope, reset subjects and timestamp boundaries. Confirm that an unknown, stale or hidden hard requirement cannot be converted into an actionable recommendation. Review the changes that affect actual routes or spending.

Build the candidate and review its bundled pack against the previous accepted ZIP. Use the checks from [AGENTS.md](../../AGENTS.md) and the focused replay for the changed facts. Set `predecessor` to the prior pack revision when the data changes. A packaging-only update can retain the same pack revision and digest.

```sh
python3 tools/build_addon.py --verify build/WhatNow-0.1.0-alpha.49.zip --previous build/WhatNow-0.1.0-alpha.48.zip
python3 tests/run_addon.py --previous build/WhatNow-0.1.0-alpha.48.zip
```

The first command verifies the TOC, all packaged files, and the manifest's canonical data against the generated Lua. It then prints the field diff and the candidate ZIP digest. Confirm the archive digest against the release or CI record for each input. Review the diff for changes in scope, requirements, licenses and recurrence before publishing. The alpha.9 → alpha.10 diff, for example, adds two faction-specific trade chains, their reviewed source records and scoped currency data. The Horde follow-up lacks an exact quest ID, so the pack stops at a camp check. The earlier Writ correction retires an inapplicable recurrence rule. [Trade update #35](https://github.com/felipebarbosa4/whatnow/pull/35) · [Writ correction #23](https://github.com/felipebarbosa4/whatnow/issues/23)

The second command replays a synthetic character across the predecessor and candidate runtimes. It checks progress earned after the upgrade, the remaining allowance and a pending fare through rollback and re-upgrade. A stale flight quote is rechecked. Record local and CI results, the immutable ZIP digest, and native acceptance separately. [QA #11](https://github.com/felipebarbosa4/whatnow/issues/11)

### Published predecessor in CI

For each numbered alpha, Foundation CI runs `python3 tests/run_addon.py --published-previous`
on the pull request and on main. The runner derives the immediately preceding
version from the candidate, downloads its public WhatNow ZIP to a temporary
directory with curl over HTTPS, and checks the pinned SHA-256 before opening it.
It verifies the package, version and pack relationship before running the two
Lua runtimes against synthetic character state. The older archive stays out of
the published build. [Release verification #1237](https://github.com/felipebarbosa4/whatnow/issues/1237)

When advancing the addon version, update [the pin](../../tests/previous_release.sha256)
in the same PR. From the directory containing the reviewed previous ZIP, run
`sha256sum WhatNow-<previous-version>.zip` with the actual version and compare
the result with that release's recorded digest. Keep the single line with the
lowercase digest, two spaces and the exact filename. A data-only revision does
not determine the addon version. For a new series or a skipped release, review
the predecessor selection policy before switching versions.

A missing release, stale pin or failed verification stops CI. For offline
development, use `--previous` with an already trusted local archive. Running
without either option exercises the candidate alone and leaves rollback untested.

### Saved character state

The loader checks saved quest and flight evidence before planning. An invalid type in a known evidence flag shows `Needs check` and preserves the original save through reload. Older saves can omit optional flags, and a pending unpaid fare continues to protect cash. Test invalid values with synthetic saves and keep the player's data intact. [Save recovery #541](https://github.com/felipebarbosa4/whatnow/issues/541)

Before loading the planner or opening a character save, the addon compares the loaded data with a checksum generated in a separate file during packaging. Missing or mismatched data leaves the addon inactive and `/whatnow` explains how to reinstall. Archive verification also checks the generated file, the startup order and the SHA-256 of every packaged file. [Pack recovery #548](https://github.com/felipebarbosa4/whatnow/issues/548)

For a stock goal, the spell and output item identify the request. A label change keeps that identity. An input change requires current recipe evidence and revalidation of reservations. A recipe withdrawal or output replacement leaves the former request and its history available for a compatible pack. Use the scoped rollback and schematic-change replays when reviewing a recipe update. [Saved stock goal case](https://github.com/felipebarbosa4/whatnow/issues/88)

For an onward flight, validate both endpoints and a directed connection in the
reviewed graph. Preserve the UI map assignment of the departure approach and
the faction and map of any passenger feeder. When a node is retired, remove
its dependent corridors and feeder links in the same update. The packaged
retirement replay preserves the accepted quest and fare ledger through the
update and rollback. [Route validation #556](https://github.com/felipebarbosa4/whatnow/issues/556)

Publish the archive from the reviewed integration commit with its coverage, source/reuse record, schema revisions and predecessor. Install or restore it with the client closed and keep the character's SavedVariables. The pack is checked against the client's current build, and activity decisions depend on current readable prerequisites and offers. A superseded rule should be retired through a reviewed data correction. [Installation and rollback](../INSTALL.md)

## 7. Important integration limits

Polestar separates data releases from addon and library releases. Its November data revision is not proof that December server changes are included. See the exact release-family and attribution findings in `SOURCES.md`.

QuestieDB and Attune are not bundled in this package. Their reuse conditions need separate review. No generic scraper or undocumented Blizzard Web API is a v1 dependency. This phase uses concise curated facts and links, not copied guide articles.

The authoring snapshot keeps unresolved identities and locations in draft. The separately reviewed runtime pack declares its own supported recurrence and location inputs. Use its released manifest and build evidence to determine applicable coverage. [Runtime evidence](../validation/FOREVER_71346.md)

## 8. Correction and rollback procedure

A useful report includes the data-pack version, activity identifier, expected result, actual result, game build when readable and a minimal screenshot or public observation. Collect no credentials or unrelated chat.

Quarantine the smallest affected fact or action. Correct its provenance and scope, add a regression example, publish a new immutable version, and re-evaluate affected plans. Preserve the original observation and record why it was superseded.

Schema migrations must have a backup and explicit version path. A failed import or validation leaves the accepted catalog intact. Restoring an earlier catalog must not undo later player progress or item ownership changes.
