# WhatNow — autonomous delivery contract

**Owner direction:** 2026-12-08 · **Change:** [#21](https://github.com/felipebarbosa4/whatnow/issues/21) · **Roadmap:** [#2](https://github.com/felipebarbosa4/whatnow/issues/2)

## 1. Objective and authority

Deliver a usable, installable WhatNow addon with the least practical owner involvement. The owner authorizes Codex to research, make routine implementation decisions, build, test, correct defects, maintain Issues, review and integrate changes, and prepare the release. This direction supersedes the earlier planning-only phase and instructions that stop after an initial M0/M1 slice.

M0–M5 in [CODEX_HANDOFF.md](CODEX_HANDOFF.md) are intermediate milestones. Work through them continuously while authorized work and usable tools remain. A milestone passing its gate is a reason to take the next step, not to ask “Should I continue?” A small pilot establishes the implementation; it is not the whole delivered product. Preserve the requested all-class, progression, profession, equipment, gold and travel scope while declaring the exact content coverage that has actually been verified.

This contract directs implementation; the documentation change does not itself implement the addon or make a running background service. Future sessions resume from the current repository and Issues. They must not claim that work continued while no executing session was available.

## 2. Minimal product experience

The normal in-game display contains one guidance cue: direction/current destination and **one benefit or action phrase of at most three English words**. Examples of copy, not verified gameplay instructions:

| Situation | Short phrase |
| --- | --- |
| A suitable acquisition route | `Upgrade weapon` |
| A verified earning activity | `Earn gold` |
| A recipe learning step | `Learn recipe` |
| An access prerequisite | `Unlock dungeon` |
| A useful profession step | `Train profession` |
| A required route check | `Check route` |

At the supported level cap, a one-time welcome explains guidance and saves the character's focus and content scope. During normal play, keep the next-step queue, source details, estimates, reasoning and diagnostics in the model and optional views. The [interface contract](../design/UI_SPEC.md) owns presentation details and the handling of destination text, valid timers and unavailable routes.

Start with the documented **Auto** system policy when the player has not chosen preferences. This is a default, not evidence of the player's preferred goal or session length. An unknown session budget remains unknown. Prefer feasible, reversible progress and apply the [ordinary-flight allowance](PRODUCT_PLAN.md#4-first-use-and-login-routine) without requiring setup. Its canonical policy defines the initial-commit budget, preserved active-plan spending/allowance, live-cash checks and user-budget/reserve overrides. Purchases, material-consuming crafts, profession changes and other commitments retain their applicable gates; ordinary travel does not grant general spending permission. Preserve explicit player choices, protected resources, manual pause and another guide's navigation ownership.

Automatically select and refresh the plan, resume an unpaused valid step and advance after supported completion evidence. Reaching an NPC may complete travel while the interaction remains pending. Unknown state cannot become a fake waypoint, countdown or completion just to keep the HUD active. Offer a verified alternative or one short honest check/blocker state when needed. The player performs movement and gameplay interactions.

## 3. Continuous implementation loop

1. **Reconcile.** Inspect the working tree, main, open PRs, Epic and open/closed Issues. Preserve in-progress owner or agent changes. Reuse an Issue for the same cause; create a linked Issue for a distinct gap.
2. **Research and choose.** Resolve facts and implementation choices using available project context, applicable primary sources and authorized observations. Choose reasonable reversible defaults and record material decisions in the owning Issue.
3. **Build a bounded slice.** Implement the actual runtime path and its necessary data/UI changes. Parallelize independent areas only with explicit file ownership and agreed contracts.
4. **Verify and correct.** Run relevant baseline and behavior checks, inspect the actual UI where possible, and repair material failures. Keep offline, adapter, browser, CI and actual game-client evidence distinct.
5. **Integrate.** Review the current head, satisfy applicable branch rules/checks and merge through an Issue-linked PR with an expected-head guard. Record the result; close only delivered acceptance.
6. **Continue.** Select the next dependency-ready slice from the existing roadmap. Repeat until the release gates are met or a genuine external dependency blocks remaining required work.

Do not spend the whole task rewriting plans, scaffolding unused modules or writing a second toy implementation that passes tests. Conversely, do not use “autonomy” to skip source validation, review, meaningful tests or honest uncertainty.

## 4. Research without making the owner collect it

Search the web directly for current source-owner documentation, applicable official announcements and maintained original source/data releases. Read the relevant material before using it. Record its URL, actual retrieval date/method, ruleset/version scope, supported claim and reuse conditions in the catalog/source ledger as appropriate.

Treat editorial guide advice as a strategy candidate. It does not establish a character's quest eligibility, known flights, cooldown, price or usable ability. Confirm interfaces against the target client; do not substitute Retail/Era syntax because a name looks familiar. A search excerpt or recorded fixture must not be relabeled as a complete source review or an actual client observation.

When a source is unavailable, try a suitable independent primary source or licensed alternative, or keep the affected claim unverified. Avoid requiring the owner to browse, copy public documentation or manually gather facts that available tools can retrieve. Make source freshness and data corrections part of the same implementation workflow; changing a review date alone is not an update.

The addon consumes reviewed data bundles. Web research belongs to development/maintenance, not an undisclosed network or language-model dependency during gameplay.

## 5. Access and blockers

Use the capabilities actually present in the executing environment. Inspect accessible project/client information and run safe diagnostics before asking the owner to reproduce something. Reuse earlier authorization that applies to the same operation. Do not request permission again for ordinary research, reversible code changes, tests, fixes, packaging or authorized integration.

If a dependency fails, establish its precise cause, try a materially safe alternative and complete independent work. Record the affected acceptance case and attempted remedies in its Issue. A missing API should have a supported unknown path; an unavailable market provider should not block unrelated quest or travel work.

Request owner involvement only for an indispensable external dependency that cannot be completed with current authorized tools: for example, authentication controlled by the owner, unavailable target-client access or an enforced confirmation. Ask for the smallest concrete action once the surrounding work is ready. Do not bypass permissions, fabricate credentials, suppress approval controls or claim that such intervention can never be necessary.

Unresolved access is **Blocked**, not Passed. Deliver the verifiable candidate and exact remaining release gate if useful, while keeping the relevant Issue open. Do not quietly reduce the requested product scope to rename unfinished work “complete.”

## 6. Definition of ready to deliver

| Gate | Required evidence |
| --- | --- |
| Product behavior | Requested v1 domains work within a stated verified content pack; the minimal HUD, automatic planning/progression and persistence use the real runtime |
| Class support | The declared class manifest passes common contracts; specialist recommendations are restricted to evidenced profiles; no Hunter-only defaults leak into other classes |
| Navigation | Correct map/frame/destination handling, observed flight/HS state and useful blocked/unknown recovery; no invented route access |
| State and resources | Reload/resume, manual pause, completion provenance, inventory reservations and cooldown-clock handling pass applicable cases |
| Compatibility | Native interfaces are documented for the target build; actual addon load and smoke checks are performed where the release claims support |
| Sources and data | Versions, licenses, applicability and actual coverage are recorded; stale or incompatible hard facts do not authorize steps |
| Package | Reproducible installable ZIP with the correct addon folder/layout, version, necessary files, installation/update/rollback instructions and no private/generated character records |
| Integration | Required work is reviewed and integrated; applicable current-head CI passes; Issues and Epic reflect actual completion and remaining limitations |

The acceptance matrix remains the detailed case index. Apply gates incrementally; do not demand a complete world catalog before implementing the first useful route. Before release, every advertised capability needs appropriate evidence. A ZIP existing, fixtures passing or one client loading is not proof of every domain or class working.

If the game client is inaccessible, ship a clearly labeled candidate with completed offline evidence and blocked live checks. Do not claim a tested release or installed game behavior. A published limitation must describe the real boundary, not hide a stub behind successful wording.

## 7. Local installation and final handoff

When the executing session has the owner's authorization and access to the game installation, reuse them. Discover and verify the actual **Forever** AddOns path; do not guess it from another WoW edition. Inspect the package, back up the existing WhatNow addon, preserve SavedVariables and unrelated addons, and replace only the verified WhatNow installation. Retain a concrete rollback path.

Use authorized client controls for smoke validation where available. If a login, client restart or `/reload` genuinely needs the owner's action, ask only for that action after preparing everything else. A filesystem copy alone does not prove that the game loaded the addon.

Without a verified authorized installation target, deliver the installable package and concise instructions. Do not create unrelated services or accounts, purchase tools/data, deploy a public website or alter other projects as an assumed requirement of “deliver everything.”

The final delivery should be short: package/release location, what is ready, tested client/coverage, any remaining blocker and the minimum next action if one is unavoidable. Put technical evidence and details in the repository and linked Issues.

## 8. Checkpoint and resume

At a milestone, interruption or session boundary, update the current Issue with the branch/PR and exact commit, completed acceptance, checks actually run, source/client evidence, unresolved dependency and next executable action. Keep temporary/private diagnostics out of the public repository. Use the existing Epic as the roadmap; do not make the owner maintain a parallel task list.

On resume, inspect current repository state again and continue from that checkpoint. Do not repeat completed research/checks unless changed inputs or a concrete risk require it. A status message or context interruption is not cancellation of the delivery objective.
