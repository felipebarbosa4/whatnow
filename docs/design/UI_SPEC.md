# WhatNow — English interface contract

This document describes the interface to build later. It is not an installed addon. `localized_text` contains the initial `enUS` strings; stable internal keys are independent of the user's client language.

The [complete product plan](../plan/PRODUCT_PLAN.md#12-compact-english-ui) adds Gear, Gold, Quests and Travel views plus explicit transport statuses. It remains proposed behavior for a later implementation; the current HTML preview demonstrates a subset.

## Default display

Show two compact activity cards, **Current step** and **Up next**, with a short shared destination/progress line. A proposed default is a 48-pixel activity icon with a short action label; the exact dimensions remain a UI choice to test in game. The current step shows a navigation cue only when the destination is verified. The screen must not be covered by a persistent explanation panel or an automatic diagnostic tooltip.

Useful fields are the action, destination name, relevant progress and a short reason. Time or distance appears only when supported. Hover may show a brief tooltip. A click opens **Why this step?**, with detail on demand.

The character's ordinary rotation assistant remains a separate product. WhatNow organizes a session; it does not change combat recommendations, automatically cast abilities or move the character.

## First setup

Ask only for decisions the client cannot safely infer:

1. Goal order: Equipment, Professions, Gold, Reputation, Unlocks or PvP. A Balanced preset is optional, not silently selected as the user's preference.
2. Session time and group intent: Solo, Looking for group, or Group ready.
3. Gold reserve and any spending ceiling.
4. Profession targets if profession planning is enabled.
5. Whether navigation should resume automatically on later logins when the previous goal still makes sense.

Read available character facts through verified capabilities. If level, profession data or another requirement is unavailable, offer a clearly marked manual confirmation. Do not prevent opening setup because setup information is missing.

Below level 60, show **Preparation** and preserve the chosen leveling guide. When the character reaches 60, offer to activate the saved endgame goals. Preparation and eligible lower-level activities can still be reviewed; a level-60 gate applies to the specific activity, not every screen.

## Login and session behaviour

After loading local preferences and usable observations, refresh the existing goal. If automatic resume was enabled, restore the last still-valid step; show the reason if it has become blocked. Keep manual pauses until the player explicitly resumes.

A short session should produce a short plan. Do not fill an arbitrary daily quota with irrelevant chores. If a confirmed group is heading to a dungeon, prioritize only the goals that actually apply to that run. Looking for a group is not the same as having one ready.

Use **Later** to postpone a task without declaring it complete. **Skip this step** changes the current plan; it does not erase prerequisites. **Mark done** stores a manual confirmation with scope and an **Undo completion** option. Supported game evidence can confirm progress automatically.

## Planner tabs

| Tab | Main contents |
|---|---|
| Today | Current session, grouped nearby steps, completed and blocked tasks |
| Goals | Ordered long-term goals, prerequisites and alternatives |
| Professions | Current skills, selected targets, recipes, material deficits and reservations |
| Sources | Data-pack version, source checks, unresolved issues and next review dates |
| Settings | Size, position, language, route resume, budgets and navigation ownership |

Each proposed task can show **Why this step?**, requirements, estimated cost or time where supported, recurrence and source. A verification task asks for the missing information; an execution task requires that information first.

## Evidence labels

- **Source supported:** a specific external claim was reviewed. This is not proof the player can do it now.
- **Verified:** appropriate current evidence confirms the particular state shown; details identify whether it is game evidence or a manual confirmation.
- **Needs verification:** a required fact is missing, stale or conflicting.
- **Estimated:** a quantity or duration is a measurement or model, not guaranteed.
- **Unavailable from the game:** the current client does not provide a readable value.

These labels must not be collapsed into one green checkmark. `Unknown` and `Unavailable from the game` never mean zero, complete or impossible.

## Navigation

The future adapter may integrate with a compatible waypoint addon after its public interface is verified. Keep one route owner. If RestedXP or another guide is actively driving navigation, offer a deliberate switch; never clear its markers without that choice.

Do not draw an arrow from an NPC name alone. Require the right map frame and verified coordinate. For boats, portals, flights, instance entrances or multi-level zones, show the next valid travel leg. A destination inside an inaccessible instance is not a walking route.

During combat, collapse route detail and suspend reordering. After combat, restore the previous state unless the player paused manually. Death, logout, teleport, group departure and reset invalidate only the observations and route legs they affect.

## Preview boundary

The English HTML preview demonstrates controls and layout with sample choices. It does not read the game or evaluate the full planner specification. Simulation labels remain visible; **Simulate completion** must never be confused with a real quest-completion record.
