# Issue-first development

[Central Epic #2](https://github.com/felipebarbosa4/whatnow/issues/2) · [Open Issues](https://github.com/felipebarbosa4/whatnow/issues?q=is%3Aissue+is%3Aopen) · [All Issues](https://github.com/felipebarbosa4/whatnow/issues)

GitHub Issues are the source of truth for new features, defects, data corrections, research, QA and technical work. Documentation explains decisions; it is not a second backlog. The Epic links work and records priority changes.

## Classification

| Priority | Meaning |
| --- | --- |
| P0 | Confirmed data loss, credential exposure or a critical regression requiring immediate containment |
| P1 | Core planning behavior, data validity, essential interface work and acceptance needed for the current phase |
| P2 | Incremental refinement, optional integration and broader compatibility |

Use English titles such as `[P1][Bug] Preserve completion across replanning`. Types include Feature, Bug, Data, Research, QA, Chore and Epic. Use existing labels (`bug`, `enhancement`, `documentation`, `question`, `accessibility`) as appropriate; avoid duplicate custom priority labels.

## States

| State | Evidence required |
| --- | --- |
| Backlog | Problem and expected outcome recorded; work has not started |
| Ready | Scope, acceptance and necessary dependencies are clear |
| In Progress | An identified branch or active scoped work exists |
| Review | A concrete PR or design result is ready for review |
| In QA | Integration/automated checks are available; required manual acceptance is still pending |
| Blocked | The exact dependency or external blocker and remaining useful work are recorded |
| Done | Acceptance met, relevant changes integrated, and verification recorded; Issue closed as completed |

State is written in the Issue body while GitHub open/closed records final disposition. A cancelled or duplicate Issue records its reason and links its replacement; it is not delivered functionality.

## Required content

Every Issue needs a goal/problem, bounded scope and exclusions, verifiable acceptance criteria, dependencies and a validation plan. Bugs also need confirmed versus suspected status, environment/version, reproduction where available, expected/actual behavior and evidence. Data/research Issues need sources, applicable realm/ruleset, uncertainty and reuse limits.

Search open and closed Issues before creating one. Update an existing Issue for the same underlying problem. New distinct findings become linked Issues before implementation. Do not leave future work only in a PR comment or chat.

## Delivery flow

1. Create or reconcile the Issue and link it from the Epic when it belongs to the roadmap.
2. Use an issue-numbered branch, for example `feat/3-planner-ui` or `fix/12-instance-eligibility`.
3. Open a PR with `Refs #N` for partial work or `Closes #N` only when all scope will be delivered.
4. Record actual local, CI, browser and game-client evidence separately.
5. Review the current head, applicable rules and checks; resolve blockers without bypassing controls.
6. Merge the verified head, then reconcile Issue acceptance/state and the Epic.

The minimal README first commit was an empty-repository bootstrap exception under #1. All later changes go through PRs. Automated metadata validation does not replace acceptance review, and it does not imply branch protection is enabled.

## Phase boundaries

The Epic now covers autonomous end-to-end implementation authorized by the owner; [AUTONOMOUS_DELIVERY.md](plan/AUTONOMOUS_DELIVERY.md) defines the contract. Research, implementation, review, fixes and verified packaging continue across milestones without routine approval stops. The current foundation is still separate from an implemented game adapter, navigation system or installable addon. Use applicable slice gates during development and full advertised-scope gates at delivery. If a required capability cannot be obtained, record the precise blocker, continue independent work and keep the affected acceptance open. A mockup or passing schema test does not establish live-game compatibility.
