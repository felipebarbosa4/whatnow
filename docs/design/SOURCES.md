# WhatNow — Source Registry and Review Policy

Research date: **2026-12-08**. Product and documentation language: English.

This registry supports the design and initial database. It does not claim complete coverage of World of Warcraft: Forever, certify every guide claim, or establish live-client compatibility. A source being readable online does not grant permission to redistribute its content. No scheduled source-checking job is active.

## Authority and intended use

1. **Blizzard announcements and hotfixes:** authority for announced availability and changes. Store the relevant fact, effective scope and source link.
2. **Public client observations:** evidence for this character's current progress, provided the installed client exposes the value. Preserve unavailable or restricted values as unknown.
3. **Versioned Forever datasets:** structured reference facts, subject to their provenance, coverage and licensing limits.
4. **Editorial guides:** evidence for candidate activities and suggested priorities, not a substitute for eligibility checks or guaranteed outcomes.
5. **Community reports and experiments:** investigation leads; do not silently promote them to confirmed facts.

Conflicts are resolved per field and applicability, not by blindly preferring whichever page was crawled most recently. A hotfix can supersede a static dataset without changing every related client file.

## Official change sources

| Source | Exact URL | Role and limits |
| --- | --- | --- |
| Blizzard — WoW: Forever Hotfixes | https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-8-2026 | Full article retrieved on December 8. The professions entry changes Craftsman's Writs to one-time completions. The earlier daily classification remains historical evidence in the catalog. |
| Blizzard developer forum — community API observations | https://us.forums.blizzard.com/en/blizzard/t/wow-forever-api-what-works-so-far-plus-a-ts-client/60334 | A developer's report hosted on Blizzard's forum. The author explicitly describes the Forever web API as undocumented. This is not a Blizzard support announcement. |

An important current example: the hotfix article identifies the repeatable **Encrypted Twilight Texts** reputation turn-in as intentionally unavailable and separately discusses **Still Believing**. Classic reputation loops must therefore not be imported as confirmed Forever activities merely because their names or item IDs match.

## Structured data and optional integrations

### Polestar: preferred structured-data candidate

- Data documentation: https://polestar.guide/docs/contributors/forge/data
- Attribution and licensing: https://polestar.guide/docs/reference/credits
- Published releases: https://github.com/fitzforge/polestar/releases

The project documents a self-contained `forever-db` containing JSONL tables, JSON Schemas, `datapackage.json`, `index.json`, a changelog and correction records. Published data assets include ZIP and compressed SQLite files. The data release visible during research was **2026.11.2**, with a November 21 changelog and November 22 publication; this is not proof of coverage of December hotfixes.

Release families have different meanings:

| Tag family | Meaning | Consumer rule |
| --- | --- | --- |
| `data-vYYYY.MM.N` | Public database release | Filter for data tags; pin the selected release and inspect its manifest and corrections. |
| `lib-v<api>.<version>` | `LibForeverData` Lua library | Pin the library contract separately from its data revision. |
| `v*` | Polestar addon | Do not treat the repository's generic “latest release” as the latest database. |

The project labels the database **GPL-3.0**, and its own mechanics/steps layer **CC BY 4.0**; `NOTICE.md` identifies upstream attribution. Review the exact package and preserve applicable notices before distribution. Public releases are distinct from the maintainer's private knowledge base, recordings and provenance sidecar; these private inputs are not available for WhatNow to copy or claim to have audited.

The documentation describes `LibForeverData` as an optional Lua consumer interface. WhatNow has not implemented or tested that integration. Its documented API is not evidence that every record is complete or current.

### QuestieDB: conditional dataset or optional dependency

- Repository and consumer documentation: https://github.com/Questie/QuestieDB/blob/master/README.md
- API documentation: https://github.com/Questie/QuestieDB/blob/master/docs/api.md
- License: https://github.com/Questie/QuestieDB/blob/master/LICENSE.md
- Provenance: https://github.com/Questie/QuestieDB/blob/master/PROVENANCE.md
- Releases: https://github.com/Questie/QuestieDB/releases

The project maintains a dedicated **Forever** flavour, distinct from Vanilla, and documents source/baked modes and a consumer API. Its release manifest records version, API contract, minimum supported contract, producing commit and ZIP checksums. The README identifies flavour-specific coordinate conversion; Era coordinates should not be copied into Forever without validation.

The current license declares GPLv3 for covered contributions but warns that historical imported Questie material may lack complete contributor grants. **Do not assume the entire inherited dataset is unconditionally reusable.** Keep bulk import pending file-level provenance/license review. An optional installed dependency still requires an API-contract and flavour check.

The documentation also says numeric getters return `0` rather than `nil`. An adapter must interpret each documented field's semantics; zero must not automatically become a confirmed absence, completed condition or valid coordinate.

### Attune: reference, not a licensed data import

- Author's project page: https://www.curseforge.com/wow/addons/attune
- Author's release list: https://www.curseforge.com/wow/addons/attune/files/all

The author publishes a Forever flavour; the page showed `Attune-Forever-v16001-51.zip`, dated December 7, during research. The listed license is **All Rights Reserved**. No permission to copy or bundle its data and no supported consumer API were established in this research. Treat it as an attunement reference or a future optional integration requiring separate verification.

## Editorial references for routine content

These are the publishers' own pages, not Blizzard-owned sources. Use links and independently written factual summaries. No bulk-republication grant was verified; do not copy their tables, article text, images or route instructions wholesale.

| Reference | Exact URL | What it can inform |
| --- | --- | --- |
| Wowhead — Craftsman's Writs | https://www.wowhead.com/forever/guide/professions/craftsmans-writs-overview-recipes-rewards | Historical November 26 Forever guide for faction reputation and delivery research. Use the December 8 Blizzard override for recurrence. Individual eligibility still requires current evidence. |
| Wowhead — Tarnished Undermine Reals | https://www.wowhead.com/forever/guide/currency/tarnished-undermine-real-overview | Eligible dungeon-boss currency research and vendor rewards. Forever guide updated November 26. Do not import the similarly named Season of Discovery guide. |
| Wowhead — weekly max-level gold quest variants | https://www.wowhead.com/forever/news/same-weekly-max-level-gold-quest-as-last-week-in-wow-forever-384030 | Reports four observed `In Demand` variants and shows that a variant can repeat. It does not establish a predictable rotation or the active quest for the user's region today. |
| Mobalytics — What to Do at Level 60 | https://mobalytics.gg/wow-forever/guides/what-to-do-at-level-60 | Broad goals: character setup, professions, gear, dungeons, attunement, reputation, PvP and gold. Updated November 30. Suggested priorities are editorial, character-dependent and optional. |

The weekly article lists **Blackrock Legal Records**, **Ancient Elven Curiosities**, **Titan Relics** and **Plague Records** as observed variants. Store them as candidate variants; select the active one from current evidence. A possible reward maximum is not a guaranteed payout, and anecdotal gold/hour comments are not an economic model.

## Technical reference and experimental sources

- UI source mirror: https://github.com/Gethe/wow-ui-source
- Community Forever API testing notes: https://blizzard.pinta.land/forever/

Gethe describes its repository as a mirror of the game's UI source. Choose the relevant client branch and pin its commit before implementation; the presence of a function in another branch does not prove Forever support. Actual installed-client capability and restriction checks are still required. This research has not established a complete set of safe character-progress APIs.

The community web API notes explicitly say support is undocumented and changing. They are useful for investigating identity models and possible future integrations, but **the core routine must work without them**. A response from a Blizzard-hosted endpoint is not equivalent to an officially documented stability contract. Do not guess Retail namespaces, realm identifiers or endpoint support.

## Proposed review cadence

| Trigger | Review action |
| --- | --- |
| Daily | Check official Forever news/hotfix changes and Polestar data-release tags. Stage differences; do not automatically promote changed facts. |
| Weekly | Review the listed editorial guides, QuestieDB/Attune developments and unresolved reports. Reassess available weekly variants without predicting a rotation. |
| Patch, hotfix, content unlock or client build change | Review affected prerequisites, availability, rewards, reset policies, coordinates and adapter capability. Unaffected facts need not be invalidated wholesale. |
| Source conflict or user report | Mark affected records disputed or needing verification; preserve prior evidence and an audit trail. |

Implementation would run these checks **outside the addon**, then publish a reviewed, versioned content pack. No worker, automation, credentials, deployment or live update feed has been configured here.

For every accepted fact, keep source URL, flavour/ruleset/region scope, source revision when available, retrieval date, effective date when known, last verification date, confidence/status and applicable license. Keep these separate from the user's current progress. Do not invent snapshot files, hashes, exact reset times or verified API capabilities when they have not been collected.


## All-class planning research

The December 8 design expansion adds an [original-source inspiration ledger](../plan/RESEARCH_AND_DECISIONS.md), [travel evidence](../plan/TRAVEL_SOURCES.md) and [recommendation evidence](../plan/RECOMMENDATION_SOURCES.md). These documents inform the proposed implementation. They do not import a third-party dataset, modify the 16-source catalog seed, or establish live-client support.
