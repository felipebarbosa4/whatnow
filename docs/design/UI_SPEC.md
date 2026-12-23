# WhatNow — interface contract

**Direction update:** [#21](https://github.com/felipebarbosa4/whatnow/issues/21), 2026-12-08. Implementation remains tracked in [#3](https://github.com/felipebarbosa4/whatnow/issues/3).

The [daily search card](../preview/daily-card.svg) uses the same compact layout as a weekly item. Put **Daily** in the tab, the icon and currency in cyan, the boss in orange and the destination in gold. Show an unchecked daily opportunity beside the held balance. A personal flag can retire this card. Only actual loot establishes receipt. Keep one button and its pointer until the party confirms the destination. [#1143](https://github.com/felipebarbosa4/whatnow/issues/1143) · [#1201](https://github.com/felipebarbosa4/whatnow/issues/1201)

This is the runtime interface contract. The HTML preview demonstrates the same minimal presentation with simulated inputs. English is the primary authoring language. WhatNow selects Brazilian Portuguese when the game reports `ptBR` and uses English for other clients. Recommendation state and slash commands use stable identifiers independent of the displayed language. [#611](https://github.com/felipebarbosa4/whatnow/issues/611)

Include English and Brazilian Portuguese whenever a change adds or revises player-facing addon text. Keep English source copy and its Portuguese translation together in the same change. Verify interpolation and the compact cue in both languages. Native game names follow the available game text. The copyable diagnostic payload keeps its stable labels and reports the game language, applied addon language and automatic or manual choice.

## Visual direction

After weekly completion, keep other confirmed work on screen. If solo Auto
has an eligible daily dungeon search, pair **Earn Reals** with the dungeon
name and aim the local arrow at its LFG control. Keep the boss and timing
in Details. A weekly completion by itself is never a destination.
[#1198](https://github.com/felipebarbosa4/whatnow/issues/1198)

For [#1196](https://github.com/felipebarbosa4/whatnow/issues/1196), use the
destination line for the confirmed bag and slot of a ready local action.
Move the existing arrow to the visible item button only while its identity
and position still match. Keep clicks available to the player. Fall back to
the short cue when the bag closes and clear a stale location if the item moves.
Keep the full requirements in Details.

For [#1182](https://github.com/felipebarbosa4/whatnow/issues/1182) use one 260-unit
indigo card for a counted item. Keep the compact stage tab, cyan item and icon,
orange source, gold place and one read-only progress row together. Let long names
wrap. Measured comparisons retain additional space for the value and time.
The existing direction follows the current route. A named source alone supplies
no bearing. [Simulated examples](../preview/unlock-card.svg) show separate moments.

Fit the weekly button and local arrow together with the cue when the player drags it to the bottom edge or changes display scale. The button occupies one row below either cue layout. Release that space when the button disappears. Preserve the saved location and scale preference. [#1173](https://github.com/felipebarbosa4/whatnow/issues/1173)

The [Gold card](../preview/quest-gold.svg) keeps a local quest payment on one cue. Use the quest icon and title beside the current quest's confirmed coin amount. Keep shared totals in Details. On arrival use the existing local action arrow. During combat and taxi travel retain the quest, destination and benefit label without a cached price, click target or direction. [#1260](https://github.com/felipebarbosa4/whatnow/issues/1260)

For a ready role upgrade selected by timed Auto, use the existing item card. The right column shows the first positive stat in the role's comparison order and the approximate direct run. Keep the direction and item tooltip. Only the current turn-in contributes a gear gain, even when other deliveries at that point add coin. Hide the estimate without valid speed or a direct route. Show no receipt checkbox for a projected upgrade. [#1149](https://github.com/felipebarbosa4/whatnow/issues/1149)

Use a compact indigo cue with a fine blue rim. Show the action in ivory, the boss in orange and the location in gold. A named item has a cyan line with native art. A read-only checkbox and count appear only for confirmed quantities. A weekly step number counts completed drops plus the current one when all objectives are readable. This number can change as the log updates. The route can choose any outstanding wing. Keep the floating arrow independent and the LFG button accessible. The compass on a plain status is decorative. [Simulated Hunter card](../preview/step-card.svg) · [#1143](https://github.com/felipebarbosa4/whatnow/issues/1143)

For a single carried upgrade, show the [native bag and slot](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L181-L195) of the exact unlocked item in the destination line. Keep its icon and the stat gain that decided the comparison on the same cue. When two bag items compete, use the [deciding stat](https://github.com/felipebarbosa4/whatnow/issues/1232) and show its difference from the equipped item. A comparison against a quest reward that changes the trip takes precedence. Refresh the location on bag changes and clear stale references. The local cue has no world waypoint. [#1167](https://github.com/felipebarbosa4/whatnow/issues/1167)

Details measures the heading, cards and text, leaving space for one row of controls until More opens. Long content scrolls within a bounded window. The time picker puts equal emphasis on the three durations. The shorter return prompt emphasizes Continue. See [the simulated examples](../preview/folio.png) and [#838](https://github.com/felipebarbosa4/whatnow/issues/838).

[Dialogue UI](https://media.forgecdn.net/attachments/829/473/wowscrnshot_032124_205644.jpg) informed the contrast and grouping. [Immersion](https://media.forgecdn.net/attachments/308/437/pvw69981.jpg) informed the compact footprint over the game world. The artwork is original. Run `node tools/draw_folio.cjs` to regenerate the shared texture. The [71542 button definitions](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleButtonAPIDocumentation.lua) cover the native button states.

## Default display: one guidance cue

On material steps, reuse the source line for a mob or node. A search point marks an area where the material was observed. Preserve the immediate destination on a flight or Hearthstone trip. Use the count position for the remaining batch shortage, a live collection target or a measured vendor estimate. Show the estimate over the same bounded window used to select the farm. Omit it on unmeasured suggestions. [#1146](https://github.com/felipebarbosa4/whatnow/issues/1146)

Show only the current direction/action cue, its destination and **one benefit or action phrase of at most three words in the displayed language**. Examples of intended copy are **Earn gold**, **Learn recipe**, **Seek upgrade**, **Gain reputation**, **Unlock dungeon**, **Use Hearthstone** and **Turn in quest**. Use each label when the underlying step is applicable.

Long destination names wrap inside the card. The card grows to keep the
destination and action legible. A small game viewport can temporarily
reduce the card's display scale. The chosen scale returns when space
allows. Resizing the viewport keeps the current action and bearing.

The destination identifies where to go. Its proper name is a separate field, so the three-word limit does not force an ambiguous NPC or place name. Fit or wrap that name within the small movable HUD; the full identity stays available through an intentional detail action. The phrase must be authored short, not generated by blindly cutting a longer instruction. Count whitespace-separated words after removing formatting. Do not compress a sentence with punctuation or hyphens to evade the limit.

A verified map leg shows a faceted red arrow outside the guidance card. Drag the arrow to set its position for the character. Use **Reset position** in Travel settings or `/whatnow arrow reset` to restore it. When the client supplies the player's facing, the arrow turns with the character. If facing is unavailable, the arrow follows map north and the destination includes the compass direction. The arrow identifies the current approach. Follow the walkable road or entrance once there. [Placement](https://github.com/felipebarbosa4/whatnow/issues/199) · [Artwork and QA](https://github.com/felipebarbosa4/whatnow/issues/234)

Center the target and immediate action under the arrow. Use the known master and intended landing for flights, or the departure and first crossing for boats. A destination name can follow a short verb phrase. The arrow and card describe one step. Keep the next planner entry private. Show yards beneath the labels and a gold estimated running time when speed is readable. Drop stale text on arrival or loss of direction. [#1151](https://github.com/felipebarbosa4/whatnow/issues/1151)

For a local action, a small stationary arrow inside the cue points at the action text. It carries no distance or heading. The floating arrow takes its place on a verified approach. An unresolved route, entrance, travel time or fare is a passive status. Auto skips requests to verify weekly eligibility and reconsiders alternatives. [#1061](https://github.com/felipebarbosa4/whatnow/issues/1061) · [#1062](https://github.com/felipebarbosa4/whatnow/issues/1062)

On **Take flight**, move the local arrow above the uniquely matched native landing, pointing down. Leave native mouse input untouched. Keep the pointer beside the action when the native target cannot be resolved. Hide it for an invalid quote or a blocked direct flight. [#1065](https://github.com/felipebarbosa4/whatnow/issues/1065) · [#1066](https://github.com/felipebarbosa4/whatnow/issues/1066)

Show the current straight-line distance in whole yards under the arrow when the player and the approach share verified map geometry. Update the distance during movement and clear it when the arrow withdraws. The reading belongs to the directional cue. [Distance and marker hover](https://github.com/felipebarbosa4/whatnow/issues/245)

The same approach has a copper marker on its matching world map and on the minimap while the point is in view. Hovering over either marker describes the current stop, the action and any distinct objective or item. The tooltip dismisses with the marker or when the pointer leaves. The game retains map clicks, the player's own waypoint and tracking. [Map marker acceptance](https://github.com/felipebarbosa4/whatnow/issues/235)

For a reviewed NPC stop, the arrow stays visible until the character is within one yard of the mapped point. Within 35 yards, a copper marker can identify the exact NPC above a readable nameplate. The marker needs a matching creature ID. On arrival, a downward action arrow replaces the marker on the uniquely matched plate. If the plate disappears, changes identity or becomes restricted, remove the attachment even when the player stands still. Use the small arrow in the cue for the remaining local action. [#1069](https://github.com/felipebarbosa4/whatnow/issues/1069) · [#1070](https://github.com/felipebarbosa4/whatnow/issues/1070) An open interaction can replace the approach with the action cue. Reaching the point leaves quest, vendor and trainer completion pending. [NPC approach and marker](https://github.com/felipebarbosa4/whatnow/issues/442)

When the objective identifies a specific item or quest, the cue includes one 36 UI pixel icon inside the same HUD. It scales with the HUD. Prefer the native item icon and exact observed item link when available. Use the quest icon for general quest work and the turn-in icon for a ready hand-in. When the item art is unavailable, use readable item text in the tooltip with a fallback icon. Keep the cue's text to its destination and short action. Open details to see **Next**, reasons or settings.

A confirmed item in the native tracker can supply the current quest's icon during travel and objectives. An observed flag can keep it visible when objectives are complete. An authored objective item or selected gear reward takes priority when it supplies the cue's item. Clicking a normal objective icon opens details.

At a verified arrival, replace the travel cue with the relevant action cue. Reaching an NPC is not proof of training, purchase, quest turn-in or reward receipt. Advance automatically only after appropriate completion evidence. A manual **Mark done** action is available on demand when supported observation cannot establish completion; it records manual provenance and supports undo.

**Paused**, **Needs check**, **Route unavailable**, **Map marker active** and **Other guide selected** are examples of a status replacing the current phrase. A pending or blocked state must not retain a misleading executable arrow. Icons and words carry meaning as well as color. Time, quantities and a detected key binding are optional additions, off by default, and require appropriate current evidence. A timer reaching zero does not itself prove an action is usable.

## Guidance autopilot

“Autopilot” means automatic planning, route selection, supported progress tracking and advancement. The player moves, interacts, fights, casts, purchases and chooses rewards. WhatNow does not issue those gameplay inputs.

Guidance starts at the supported level cap, currently 60 on Forever. Below the cap or with an unreadable level, leave the HUD hidden and keep the character's saved plan untouched. A deliberate slash command can explain the requirement or open a compact diagnostic.

On the first confirmed cap-level visit, show a brief welcome when the character is ready. Explain the cue, the arrow, Auto and Details. The preferences page offers a default focus and content scope per character, with **Auto** and **Both** selected for a fresh character. **Start WhatNow** saves those choices and starts guidance. **Later** closes the welcome. Use `/whatnow` to resume setup. On each character login, show a compact play-time prompt once combat, travel and the first-use welcome are clear. Offer 15, 30 and 60 minutes, a custom value, and **[Skip timer](https://github.com/felipebarbosa4/whatnow/issues/1202)**. Keep Skip timer visible on return, during a session and at expiry. It clears the saved window and replans. Show time left when readable and keep **Continue** and **New session** together above Skip timer on return. Reload and ordinary zone changes keep the current choice. [Login play-time prompt #607](https://github.com/felipebarbosa4/whatnow/issues/607)

When time runs out, [the prompt opens once when safe](https://github.com/felipebarbosa4/whatnow/issues/792). After dismissal or a reload, left-click **Add play time** to reopen it. Left-click **Choose play time** to revisit a dismissed session choice. Right-click either cue for Details. In Auto, the expired cue can name the confirmed current raid. Details may show its matching personal save and encounters until those records expire. If the prompt is already open, expiry replaces **Keep window** with **Close** and preserves the custom minutes field. Closing leaves the timer expired until the player chooses a new duration or **No time limit**. [Session cue #749](https://github.com/felipebarbosa4/whatnow/issues/749)

If loading or an unavailable level interrupts a visible welcome, restore the same page and draft when the character is ready. An explicit dismissal stays in effect across loading. [Welcome recovery #543](https://github.com/felipebarbosa4/whatnow/issues/543)

Conservative defaults are:

- Choose a small feasible queue of useful, non-committing progress or verification steps; avoid unrelated daily quotas.
- Keep the session time budget **unknown** until the player supplies one. Do not claim that a route fits an invented number of minutes.
- **Play time** starts a window from the confirmed server clock. Reopen the prompt with `/whatnow session` or adjust the window in Settings. A reload preserves the active deadline. An orderly logout with a confirmed clock saves unused seconds. At the next eligible login, offer **Continue** or **New session**. Keep the remaining time frozen through a delayed level read and any reload while that choice is pending. Start another window or choose **Auto** after it ends. Details shows remaining time and why a ready daily or weekly hand-in is prioritized when the current reset is known. New group activities with unknown duration wait when the player has set a window. While time remains, current instance evidence can keep an already-started objective visible. Details gives the current basis and states when time to finish is unknown.
- A timed Gold target ends at its own timer or at the end of the active play window. If the closing stock check is late, Details shows the last measurement made within the window and leaves the final target result unconfirmed.
- With **Auto** or **Quests** in PvE or Both, a current nearby solo daily marker may guide a visit. A readable daily window and actionable native offer may then show **Accept daily quest**. Accepting, making progress and receiving the reward use separate observations. [Daily offer guidance](https://github.com/felipebarbosa4/whatnow/issues/451)
- A pinned nearby offer with no confirmed log space shows **Check quest space** without a route. For a full log, Details can name a nearby ready hand-in with a confirmed zero fee. The offer can resume as soon as the game reports room. [Quest log capacity](https://github.com/felipebarbosa4/whatnow/issues/503)
- Optional **Content** in Goals applies to both the current cue and Next. **Both** is the default. **PvE** serves PvE progression and **PvP** serves tagged PvP quests and client-confirmed battleground options. The player's goal remains selected when changing content. Queue and invite interactions belong to the game UI.
- With **Auto** and **Both**, an affordable, useful Greater Insignia can surface while the player is free to pursue it. The current rank, Honor, coin, storage and bag space qualify the visit. An open matching vendor supplies the final quote. A short play window keeps the automatic visit local. Gear Journal **Later** and **Ignore** apply to that loadout's suggestion.
- **Legacy Points** opens on request from Goals or `/whatnow legacy`. Show account-earned progress and this character's available balance separately. A verified available perk rank can show its cost and current purpose. Put verified earning opportunities ahead of the unfinished challenge list. The player chooses perks in the game's Legacy Tree.
- **Gear target** lets the player pursue a reviewed item. When the route needs access, Details shows the key, dungeon, boss and item alongside the current requirement. Carried or equipped keys and confirmed current group access allow the plan to continue to the encounter. The item receipt and the equipped item are checked separately.
- Keep current professions, protected equipment and accepted commitments. Do not infer permission for a profession switch, respec or mutually exclusive reward.
- Purchases, material-consuming crafts and profession changes require their applicable budget/resource policy; inspecting an option may still be useful. Ordinary paid flights follow the bounded Auto policy below, without a mandatory setup screen.
- Prefer solo-eligible work unless a relevant group is confirmed. Party membership alone does not establish destination or readiness.
- Resume valid guidance on login by default, except after an explicit manual pause or navigation-ownership conflict. A previously chosen resume preference wins.

**Ordinary-flight allowance:** when the verified fare, current liquid gold and existing reservations are readable, Auto may suggest ordinary paid flights whose total planned fares fit within **10% of currently unreserved liquid gold captured at the active plan's initial commit**. This is a configurable initial product policy, not a game fact, an optimality claim or an inferred player preference. Preserve spent evidence and the remaining allowance across replans and reloads for that active plan; revalidate lower live cash before each leg and never count future sales. Explicit user budgets and reserves override this default. The player still selects and pays for flights; fare and budget explanations remain in deliberate details, outside the default cue.

The budget belongs to a finite goal intent, not to each rolling queue or UI session. Use the [renewal and accounting contract](../plan/TRAVEL_AND_MAPS.md#flight-allowance-lifetime): completion evidence or an explicit budget replacement governs renewal; skipping, deferring, substituting a goal or reopening the addon does not replenish it. Do not display this ledger on the normal HUD.

**Take flight** requires one current departure and an unambiguous destination
and slot in the open flight map. A conflict can leave another eligible route
or a route check. [Live flight offer checks](https://github.com/felipebarbosa4/whatnow/issues/509)

In Auto, Details normally offers **Pause** and **More**. Open **More** for Settings and deliberate controls, or use `/whatnow settings` directly. When another guide owns navigation, Details still offers **Follow WhatNow**. Goals, Travel and Spending provide controls for the available preferences. Commands includes advanced options and the diagnostic. Values use visible units. Apply or Enter saves an edit. Keep drafts during ordinary refreshes and discard unapplied drafts when the view closes. The login preference and manual pause remain independent. A missing hard requirement can lead to a qualified alternative or a bounded verification step with an optional explanation.

**Travel** shows the committed talent points next to the chosen group role.
The Tier 1 Journal can suggest a variant from a clear talent majority
or a uniquely matched role. Hybrid allocations and branches with
multiple fits remain browsable. An existing pursuit or a deliberately
selected variant takes priority. Viewing a suggestion leaves the
pursuit unset until the player selects a piece.

Follow a missing Tier 1 piece with a documented token source from
**Tier 1**, or pin it under **Journal → Gear → Raids** and choose
**Follow**. A Gear pin belongs to the selected talent loadout and role.
The current cue uses a verified raid entrance when available. A matching
carried token advances the path to Loren and the live exchange. A
documented boss kill leaves the target open until equipment or inventory
confirms the selected reward. A raid with unconfirmed duration stays
out of a limited play window.

In **Journal → Gear**, selecting a set piece can show a second
piece from a different slot that would reach an additional set bonus.
The comparison names any equipped bonus the pair would lose and shows
both current prices when the game has confirmed them. The Journal can
prioritize a pair whose items are carried or whose current prices fit
the same wallet and reserves. The normal cue continues to guide one
action at a time.

Requested gear comparisons show readable effects from the exact item
tooltips, including use, equip and chance-on-hit effects. A known
equipped effect that needs review can change the recommendation to
**Review item effects**. The same comparison is available for quest
rewards. Effect strength and hidden proc behavior remain unmodeled.

The Gear Journal uses the role selected for the active talent loadout
when comparing reported stats. It lists gains, losses and incomplete
comparisons. For two carried pieces or two current offers at the same
price and currency, a piece that improves a shared role stat and
preserves the other comparable role stats takes priority in the same
slot. Hybrid keeps the individual stat comparisons. The planner uses
raw values and leaves stat caps and combat output unmodeled.

**Later** hides the item for one hour for the active loadout and role. At
expiry, WhatNow rechecks the current gear, resources and goal before offering
the item again. **Ignore** keeps the item hidden until **Restore**. [Recheck accuracy](https://github.com/felipebarbosa4/whatnow/issues/446)

Comparable weapon details show listed DPS for the exact item and hand.
The planner uses this value for relevant melee attacks, Hunter ranged
weapons, and the current Cat, Bear or Dire Bear form when it fits the
selected role. Caster, Healer and Hybrid keep their attribute comparisons.
Weapon speed and effects remain available for the player to review.

The Gear Journal can show a nearby ready quest reward beside a current
coin or Real offer for the same slot. When the exact reward covers the
offer, the guidance can send the player to claim it first and keep the
purchase available for a deliberate pin. The comparison uses current
quest requirements, bag room and observed equipment. The player selects
and claims rewards in the game's quest window.

A pinned coin offer keeps the selected item version and last quote for the
active loadout and role. Away from the shop, **Check vendor offer** keeps the
target in view. A current matching offer and the usual spending checks are
required for a buy cue. Personal bank counts can prompt **Check personal
bank**. A readable matching bank slot gives withdrawal guidance. The cue
changes to **Review carried gear** when the exact item is in the bags and
retires the pin when the item is equipped.

In **Journal → Gear → Group dungeons**, the original class set follows the
confirmed encounter and loot check in the current visit. A checked drop
can give way to another eligible boss in that wing. A pinned piece stays
pending until the character's equipment or inventory confirms it. For
pieces sharing a confirmed entrance, Details shows the other targets for
the visit and the planner schedules one trip to the gate.

Gear and Details can also show when an eligible set boss can drop today's
Tarnished Undermine Reals. A readable open daily record and room in the
character's wallet are required. The extra opportunity breaks an otherwise
equal tie between targets, with an explicit gear pin taking precedence.
The loot and inventory observations still determine what the player gained.

Field of Honor shows the current objective progress, one action and its
destination, and separate tiles for current Honor and Rank Points rewards.
The tiles use the game's currency artwork when readable. The **More**
section holds the explanation, evidence and the reviewed next-stage preview.

Choose **Tier 1**, then **Crafted**, to follow the Rousing Seed Pod
and unlock a second equipped Artisan Tier piece. Details shows the
current standing requirement, a supported route or the exact open
merchant offer as it becomes available. The player buys and uses the
item in the game. Character confirmation restores the previous goal.

In Hyjal Summit, the selected raid or an eligible Seed Pod plan can show
the current reputation quest. Details includes the objective and observed
progress. Use the client's same-floor destination when it can be verified.
The game's quest pane handles acceptance and turn-in.

Hold **Shift** and drag the Details title bar to move the shared window.
The character keeps its position across mode changes and reloads. The
panel stays within the current screen as its size changes.

To stock a learned item, select its recipe in the character's own profession
window and open **Settings → Stock**. Choose how many more items to carry.
For a recipe with a fixed yield and verified ingredients, the planner checks
whole batches against material reserves, available bag space and current craft
requirements. Use **Details** to see the next batch and remaining target.

Under **Settings → Goals → Skill goal**, choose a learned primary profession,
**Cooking**, **First Aid** or **Fishing**. New goals target 300.
Use `/whatnow skill tailoring 225` to request a different rank. The
player's own profession window supplies current recipe and skill-up
evidence. Use **Next option** to compare another recipe. Trainer or
Artisan quest steps appear when the current cap blocks the target.
The previous goal resumes when the game confirms the requested rank.

For Herbalism, Mining and Skinning, Details shows a gathering target and
zone for the current base rank. Check carried tools before mining or skinning.
Reviewed search approaches have arrows and map pins. If only the zone is
known, guidance can lead to a flight master or suggest a current affordable
flight or a ready Hearthstone to a confirmed bind in that zone. With a set
play window, show a departure only when at least two recent matching trips
leave time after arrival. Details gives the gathering target and explains
that gathering time is unknown. The zone appears by name when there is no
verified approach. [Gathering rank goals](https://github.com/felipebarbosa4/whatnow/issues/497)
· [Gathering travel](https://github.com/felipebarbosa4/whatnow/issues/501)

Flight checks apply to the master consulted. Within the same zone, the guide
keeps each master's observed availability. Gathering and farm departure checks
can skip a known fare that exceeds the current allowance and point to another
supported master. Booking still requires the live fare. [Flight check recovery](https://github.com/felipebarbosa4/whatnow/issues/507)

At a forge, open your own Smelting window during a Mining skill goal. The
recipe card compares current recipes that can still award skill and favors
materials you carry. Green recipes suggest one attempt. Choose a missing
reagent's **Map** button to check its price and supply. Return to Smelting
to confirm the next craft. [Mining recipe guidance](https://github.com/felipebarbosa4/whatnow/issues/499)

The six primary crafting goals use learned recipes with verifiable
results. For a direct enchant, select the recipe and your item in the
game's Enchanting window. Details shows the exact item, its tooltip and
the materials for one attempt. Existing permanent enchants require
**Confirm replacement** before an action cue appears. Saved equipment
sets and reserved item types stay protected. The game handles the enchant.

A cap can lead to a reviewed faction trainer or an
open rank offer. The Enchanting Artisan route shows the Uldaman rear
entrance during open-ended play. Timed sessions need verified time
before taking on that dungeon trip.

Fishing Details shows the base rank, the current cap and any readable
bonus. A reviewed water approach appears when the equipped pole and
session window allow it. A timed fishing cue covers one attempt. Details
also shows the Expert book or the Artisan quest, with current carried
counts and the appropriate water for the next missing quest fish.

Recipe Details shows an output icon and the current batch size. Each
ingredient has its own item tooltip and a count in usable-bags/per-craft
order. The batch total and the exact shortage appear below. Missing
quantities show a source when supported by current evidence.
If a missing ingredient blocks the skill-up craft, WhatNow can show the nearest
verified shopping stop in the current city during an open-ended session.
**Map** selects a specific stop. **Clear** returns to the normal craft cue.
Shopping stops follow observed bag quantities.

Skill-up guidance keeps a viable orange or yellow recipe selected through
ordinary gains. A confirmed difficulty change, missing requirements or a
better newly learned recipe can change the recommendation. The card uses a
colored marker with a tooltip for the native skill-up indication. Each
confirmed craft in the current batch reduces the displayed crafts and
remaining material requirements. After the batch, **Plan next batch**
refreshes the same recipe if it remains suitable.

**Learn recipes** in Details jumps to recipes the character can learn.
Options use a matching skill check and show the estimated pattern price,
material value, and sale value for the first small batch. The estimated
spread includes the pattern cost and excludes fees and deposits. When
current estimates are available, show how many crafts would need to sell
at the estimated price to recover the pattern cost before fees. Indicate
when this exceeds the current batch window. Show the first-craft cash
difference from the current learned recipe when both outlays qualify. Choose
the **Auction House** or **Find vendor** option to direct WhatNow to the
corresponding source. An eligible pattern already in the bags can take
the place of the shopping stop. The game handles purchases and learning.

A reviewed vendor price is marked as an estimate until the correct shop
is open. The current price replaces that estimate and updates the outlay
and spread. Show **Pattern sold out** for an explicit stock count of zero.
If the listing is unreadable or ambiguous, show **Check pattern stock**
and leave the price unknown. Keep a selected vendor available to clear
while reviewing its offer. **Buy pattern** requires a confirmed listing,
available cash, room in bags and compliance with the material cap.

Show **Next option** where a verified alternative is available. For
learned crafts, show the button above the reagents, offer the lower
immediate spending choice first, and show the one-craft estimate. Remember
each active batch while the player compares. For new recipes, sort by the
cash needed for the pattern and missing materials for the first craft.
Show the batch total separately and name the next option near its button.
Hover over **Next option** for the pattern and outlay breakdown. If the
pattern price is known, keep the option visible when a reagent or sale
price is missing, the batch shows no profit before fees, or the purchase
exceeds spending limits. Those entries explain the restriction and stay
in **Compare only**.

## Progress, login and interruptions

Restore the character-specific checkpoint, revalidate volatile state and resume the last still-valid step quietly. Preserve completed work, deferrals, resource reservations and manual pause. Reset, logout or a level gain must not fabricate completion or reset unrelated progress.

A quest pin ends when the game confirms its reward or removal, or confirms a new occurrence. Incomplete quest-log evidence keeps the saved pin. The pin changes independently from reward history and flight spending. [Quest pin lifecycle](https://github.com/felipebarbosa4/whatnow/issues/453)

An automatic Insignia opportunity can show the vendor route while the saved routine keeps its quest destination and travel accounting. Qualifying work is revalidated when the opportunity passes. [Insignia and quest resumption](https://github.com/felipebarbosa4/whatnow/issues/456)

At the cap, Auto considers eligible endgame work within the supported coverage. Preserve user-selected goals, pinned steps, play windows and an active guide's navigation ownership. The play window belongs to the current session, with its own end time.

When completion is confirmed, promote the next feasible step without asking whether to continue. Do not flip the arrow for small score fluctuations. Replan at meaningful changes: a blocked route, actual completion, changed group, changed bind, death, missed transport or an expired prerequisite. During a flight/loading transition, preserve the locked leg until the next meaningful observation. Combat suspension cannot clear a manual pause.

[Task continuity #1220](https://github.com/felipebarbosa4/whatnow/issues/1220) keeps the last confirmed objective in the same cue during combat and taxi travel. A booked ride keeps the task behind the flight even if the taxi map closes before takeoff. Hide bearings, live estimates, markers, group actions and balance information. Details may explain why updates are suspended. Keep the planner inactive until fresh evidence is available. An interruption without a prior task can still show a short status.

A temporary route action can hide the reason for a trip. When a quest has
no item or other card, keep its name in the compact title row. In combat
show the underlying task and destination in place of a cast, boarding
instruction or other travel leg. Keep the title and suppress the pointer.
A new route decision on recovery can change the travel action.

For a carried upgrade or a ready gear reward, keep the item's confirmed
stat gain as text. A direct gear delivery keeps its benefit label during a
taxi ride. Hide walk time and slot information. Keep an item name in one
place on the card. Discard the gain on equipment, saved set or talent
changes and on bag changes for carried gear. Locate the active bag item
again on the first safe refresh, including when the inventory notification
arrives later. See [#1196](https://github.com/felipebarbosa4/whatnow/issues/1196).

When a combat or taxi signal becomes unreadable and the character is confirmed alive, preserve an already interrupted objective. Keep a prior safe cue in memory only if the interruption has yet to be confirmed. Show **Waiting** in that case. Never infer a landing, payment, quest credit or fresh action from a missing signal. A pause or a gap with unreadable life state clears the held cue.

When the character is alive but travel flags are unreadable, retry at
1, 2 and 5 seconds from the first wait. The same schedule applies if the
matching combat or taxi flag remains set when control returns. Repeated
recovery events do not extend the window. Track the two signals separately
so that a control change cannot cancel the combat check or vice versa.
Both share the same deadline. Use the existing refresh timer
and keep earlier deadlines. Return to event-driven updates after the last
retry. Only fresh observations can restore a direction or advance a task.

**Later** defers a step; it does not complete it. **Skip** changes the plan; it does not remove prerequisites. Automatic completion and manual completion keep distinct evidence.

## Details only on request

Click the cue or use an explicit keyboard-accessible action to open the current step's details. A context menu provides **Pause**, **Resume**, **Later**, **Change goal** and **Details**, as applicable. Hovering must not open a large panel or diagnostic text. Closing a detail view returns to the single cue.

Details uses **Current**, **Why** and **Next**, with larger body type and space
between the sections. Show the actionable destination and the reason the current
step qualifies. Use **More** for supporting evidence, account or reward metrics
and secondary context. Selecting another step restores the compact view.

Open **Journal** from Details or with `/whatnow journal`. **Today** shows
the live current step, the next eligible step when available and recent
completions from the current confirmed daily reset window. Click the current row
for its Details. **History** shows the character's recorded work, most recent
dated entries first. Use visible labels for game-confirmed and manually marked
entries. Show undated completion records without adding a date. Opening the
Journal leaves the character's planning and navigation selections intact.

**Reals** in the Journal lists the covered dungeon bosses and their current
daily status. **Recorded today** describes the boss entry. The loot window
shows what is still available to collect.

**Dungeon Set** opens from the Journal, Goals or `/whatnow sets`. Show the
character's eight Dungeon Set 1 pieces, confirmed count, exact item icons,
and the dungeon and loot source for each piece. A tooltip carries access notes
and item details. Mark pieces as equipped, carried, reported in the personal
bank, not found in the current reads, or unknown. The player can select a row
and choose **Follow piece**, or choose **Follow set** for the whole collection.
PvE Auto can offer the checklist or continue a confirmed current dungeon stop.
An unmeasured new dungeon run yields during a timed play window. An eligible
free daily or weekly hand-in nearby can take priority while following a set.
For a covered boss visit, Details can show recent round trips from the same
entrance. At the gate, a current confirmed group and three comparable samples
allow the longest measured visit plus two minutes to enter the time check.
Current reset and finish commitments still govern the selection.

**Follow wrist upgrade** starts the first Dungeon Set 2 quest from the same
view. Show the class's original wrist piece and the faction's sample item
with their icons when they are the current requirement. The reviewed giver
approach leads to Deliana or Mokvar and the native pane confirms acceptance.
Details explains the original piece, samples, cost and purpose. A timed
window restricts unmeasured trips to nearby approaches.

The exchange uses current quest requirements and carried stock. Equipped
gear, saved sets, protected stock, the cash reserve and outstanding fare stay
protected. The player chooses any reward in the native quest window. A quest
receipt marks the exchange and the original slot history. Individual gear
ownership still comes from the character's equipment and inventory.

**Follow belt & gloves** resumes the next covered part of the set after
the wrist reward. The guide follows the current native quest through Mux,
the distiller, the three ectoplasm areas and the faction return. Details
shows the next quest and the exact items, with current carried shortages
as the active cues. An elemental rod purchase cue needs Vi'el's current
quote, bag space, available coin and an explicit equipment budget. The
last exchange checks both original pieces and the current quest pane.

**Upgrade boots, legs & shoulders** continues with Anthion after the game
confirms Just Compensation. Details names the next quest. The current cue
can identify the Ghost Revealer, a missing material, an outdoor dungeon
approach or the goal within a confirmed instance. Group and gate access
checks use the current party. A short play window can defer unmeasured
dungeon work while a verified nearby reset hand-in remains eligible.
The rescue uses the game's timer. The last exchange protects all three
original pieces and waits for the native reward receipt.

**Upgrade helm & chest** follows Bodley from the last Anthion hand-in.
For a choice of relic or summoned boss, wait for the exact native offer or
accepted quest before showing the assignment. Show the active component's
icon and the reviewed approach when it can be guided. Gate the Hallowed
Brazier purchase cue on Argent Dawn standing, the current merchant quote,
bag space and the equipment budget. The final gear hand-in protects the
original helm and chest. Legacy Details shows the current eligible account
challenge and the separate native earned and spendable balances.

Use a consistent warm palette with dark brown surfaces and one aged-gold accent
for addon panels, highlights and progress meters. Keep state readable in labels
and counts as well as color. Use the game's objective and item icons and tooltips.

Hovering over the objective icon opens a small native-style tooltip for that objective. Moving away dismisses it. Click a covered attunement objective icon or use **Attunements** in details or `/whatnow attune` to open the scrollable chain view. It shows the Upper Spire and Crescent keys and the character's faction branches for Onyxia and Scholomance. Alternate and parallel steps are grouped by their requirements. Step tooltips show their status and covered locations, objectives and hand-ins. The Crescent Key track shows the approach, the encounter and the key tooltip. Completion comes from current character evidence or a recorded client receipt. Holding a key establishes current possession while individual history remains independently reported.

Known step materials and quest starters have their own hover icons inside the chain view. Show carried counts when readable and a question mark for a checked count the client could not provide. The HUD shows a confirmed missing requirement during item collection, the gift when the current step is to open it, and the entrance key during a covered weekly access check.

For a current Field of Honor objective, use the known battleground or duel icon on the cue when it has no item target. Details shows the objective in a card with a readable count and a meter from the current quest's native progress. Each unit gets a segment for counts up to six. Larger counts use one proportional meter. Keep the meter hidden when the counts are unavailable or inconsistent. The objective icon's tooltip shows the current objective and any readable count.

For the current quest with readable equipment comparisons, **Rewards** in details and `/whatnow rewards` open a scrollable list of fixed rewards and choose-one options. Each row shows the exact native item tooltip and observed changes for the relevant equipped slots. A qualifying fixed reward or sole qualifying choice can supply the cue's item. Several qualifying choices with no qualifying fixed item keep the cue on the quest or its current objective. Reward selection stays in the game's quest window.

Expanded information can include the next step, reasons, requirements, cost/time estimates, source scope, recurrence and alternatives. Keep Today, History, Goals, Gear, Professions, Gold, Quests, Travel, Sources and Settings behind deliberate navigation.

Source-supported, observed, manually confirmed, estimated, unknown and unavailable data remain distinct in details. The minimal HUD is not an excuse to show an unverified action as ready. A verification task discovers a missing condition; an execution task requires it first.

## Navigation ownership and route validity

Require a verified destination in the correct map/floor frame. Do not produce a precise arrow from an NPC name or generic map knowledge alone. For boats, portals, flights or instances, point to the next valid leg or entrance. An unavailable destination produces a qualified alternative or neutral status.

Keep one active route owner. If another guide is driving navigation, preserve its markers and suppress competing WhatNow guidance. The user can deliberately choose WhatNow once; remember that choice where applicable. Automatic resume does not silently take ownership from another guide, clear its route or imply that its steps are completed.

In Auto, a readable game waypoint shows **Map marker active**. The saved **Other guide** choice shows **Other guide selected**. Both states explain the cause in Details, where **Follow WhatNow** makes the existing deliberate navigation choice.

In Auto, an active target or controlled arrow in the reviewed TomTom v4.5.0 release shows **TomTom route active**. Details offers **Follow WhatNow**. The choice changes WhatNow's navigation and leaves TomTom's route in place. [TomTom ownership #570](https://github.com/felipebarbosa4/whatnow/issues/570)

## Acceptance and preview boundary

Test the default HUD with every built-in benefit/action/status string, long destination names, large fonts, keyboard access, unknown prerequisites, another route owner and manual pause across reload. Confirm there is only one persistent instruction and that phrases stay within the three-word rule. Verify repeated completion events cannot skip multiple steps.

Check item hover with an exact carried variant and a changed or unavailable target. Open the attunement view by click and slash command, switch tracks, scroll long chains, hover a quest step and dismiss the view. Confirm accepted and turned-in quests update their own rows.

The English HTML preview opens on one guidance cue. Clicking it reveals simulated planning controls and Next. The [preview checks](../preview/README.md) cover its interactions and browser layout. The [runtime evidence](../validation/FOREVER_71346.md) records the separate addon checks.
