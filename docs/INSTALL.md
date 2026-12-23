# Install the WhatNow candidate

Download the candidate ZIP for WoW: Forever 1.60.1 builds 71346, 71427, 71542 and 71619,
interface 16001. The release notes identify the exact archive and test scope.
[Download](https://github.com/felipebarbosa4/whatnow/releases) ·
[Build 71619](validation/FOREVER_71619.md) · [Build 71542](validation/FOREVER_71542.md) · [Build 71427](validation/FOREVER_71427.md) · [Build 71346](validation/FOREVER_71346.md#supported-scope) ·
[Live-client acceptance](https://github.com/felipebarbosa4/whatnow/issues/11)

The floating red arrow names your current destination and what to do there. At a known flight master it names the NPC and the intended landing. The flight map still confirms the fare and availability. The gold clock next to the yards estimates a straight run to the pointer. It excludes waiting, rides and detours. Drag the arrow to move the labels with it. [#1151](https://github.com/felipebarbosa4/whatnow/issues/1151)

On a **Claim gear upgrade** walk, the **Gear** card can show the quest in orange and one stat increase in green. The increase is relative to what you wear. The run estimate follows your distance to the turn-in and excludes detours and time with the NPC. Right-click for the full reward comparison. [#1149](https://github.com/felipebarbosa4/whatnow/issues/1149)

The [compact item card](preview/step-card.svg) shows the action, boss in orange, location in gold and item in cyan when known. Its box follows game progress automatically. A confirmed pickup can advance immediately to the next target. Hover the icon for the item tooltip. Right-click the card for Details. [#1143](https://github.com/felipebarbosa4/whatnow/issues/1143)

On a farm, orange identifies the enemy or resource node. **Stock** shows how many more units you need for the current craft after reserves. A timed collection target tracks new units gained since the start. **Vendor est.** shows the conservative value Auto compared over the displayed time, including travel and fare where applicable. It includes vendor value for unsold drops. Only actual transactions change your balance. [#1146](https://github.com/felipebarbosa4/whatnow/issues/1146)

After **In Demand**, solo Auto can point to **Join LFG** for a dungeon
where a boss can still drop Tarnished Undermine Reals for gear. The card
shows the boss in orange and the dungeon in gold. The bottom row shows
your current balance. The open checkbox means the daily opportunity is
still available. It clears with the card when the boss is recorded.
Right-click for the selection reason. **More** includes timing. Clicking the
button opens Group Finder and can select the matching activity. Confirm
your role and post there yourself. A matching active post can show
**Browse LFG** instead. When that search turns into a party, click
**Party ready** only after the group agrees on the dungeon. WhatNow can
then point to the verified approach. Combat, taxi flights, pauses and outdoor
loading screens hide the route until WhatNow can check the party, destination
and daily reward again. A roster change requires fresh agreement. A login or
reload clears the in-memory agreement.

**Skip timer** keeps local farm comparisons available in Auto. **Vendor rate**
shows the low end of your recent solo cash change plus the vendor value of
unsold gains over the displayed interval. Supplies from stock can reduce your
profit. Auto requires room in your bags and a rate at least 50% above the
high end of another positive local option. It uses existing records without
starting a timer or paying for travel. [#1214](https://github.com/felipebarbosa4/whatnow/issues/1214)

After In Demand is complete, an unknown hand-in fee can wait while Auto
looks for a verified daily boss. The game must confirm the fee before
Auto can send you to turn in the quest. An unavailable fee never counts
as zero. [#828](https://github.com/felipebarbosa4/whatnow/issues/828)

Inside the matching dungeon, the arrow points straight at the boss marker
on your floor. It cannot trace corridors. With no clear marker, the card
keeps the boss and reward visible without a direction. A boss defeat ends
the route. **Loot Reals** appears only for visible currency loot.
[#1208](https://github.com/felipebarbosa4/whatnow/issues/1208)
[Example card](preview/daily-card.svg) · [#1201](https://github.com/felipebarbosa4/whatnow/issues/1201) · [#1198](https://github.com/felipebarbosa4/whatnow/issues/1198)

For a Spelunker boss in your current dungeon, the **Legacy** card shows
the full challenge reward, boss, dungeon and confirmed progress. At 9/17,
credit for Uldaman brings Master Spelunker to 10/17. The Legacy Point comes
when all 17 count. A matching map marker on your floor gives a direction.
Right-click the card to see why this visit counts.
[#312](https://github.com/felipebarbosa4/whatnow/issues/312)

For a ready item in your bags, the card can show **Bag 1 · Slot 3** or a
backpack slot. Open the bag and the arrow points to the item when the game
can identify its button. Otherwise the arrow stays on the card. You decide
when to use or equip the item. [#1196](https://github.com/felipebarbosa4/whatnow/issues/1196)

On a dungeon unlock, **Materials missing** means a confirmed shortage.
**Inventory pending** means a count is unavailable. **Awaiting turn-in**
means the game has yet to clear the hand-in. Auto looks for another useful
step while it waits. You can still open **Attunements** to see the full
list. [#1193](https://github.com/felipebarbosa4/whatnow/issues/1193)

Auto can follow a class book to the Dire Maul North entrance with a confirmed
Crescent Key and a usable approach. **Book on hold** is a status. Your quest
stays active while Auto looks for another task. Inside, a floor marker guides
you to the Lorekeeper. Opening the correct conversation also works without
a marker. [#1190](https://github.com/felipebarbosa4/whatnow/issues/1190)

QuestieDB for Forever is optional. If enabled, WhatNow reads quest stops
by ID from the installed provider. Native waypoints take precedence.
For matching objectives, the cue can name the item still needed and
follow the nearest remaining source as the quest log changes.
A listed turn-in can appear in Details while a charge or route is unknown.
When the log lacks a price, Auto can read it from the open hand-in window.
You still review the requirements and choose the reward.
Without the provider, built-in and game-supplied guidance still work.

Before a measured trip for a single quest reward, Auto can spot a
stronger replacement in your bags. **Review stat gain** compares the
two improvements in Details and shows the travel you could save.
You choose what to equip. Once you wear the better piece, Auto can
skip a trip just for a weaker item. The quest stays in your log.
A second reward, another delivery at the same point or a paid route
can still make the trip worthwhile.

In timed solo Auto, a long trip for a small payout can wait. If
you already have a strong farm here, Details compares its low
estimate during the trip with the quest payout after the current
fare. Auto stays when the estimate is positive and at least 50%
above the net payout. Unsold drops count at vendor value in the
estimate only. You still decide when to sell or take a flight.

If a flight would use up a quest's entire payout, timed solo Auto
looks for a cheaper measured flight or a free route that fits.
If neither works, the quest can wait. Details shows the fare
and how much you would keep or lose. This applies to a single
ordinary hand-in with no other confirmed or unresolved rewards.
A pin, a paid journey or a reserved Hearthstone stays protected.

After you close the flight map, WhatNow can point to a different flight
master if the last fare from that departure exceeds your allowance or
would spend reserved gold. A price change or more available funds can
restore the route. A missing destination on a partial map stays unknown.
Open the map at the suggested master for a current offer and fare.
[#1217](https://github.com/felipebarbosa4/whatnow/issues/1217)

After you close the flight map, timed solo Auto can set aside a
routine delivery when it has no way to direct you there. If no
nearby task qualifies, **No confirmed route** appears. Details
names the quest and any known reward. Auto can resume when a
route opens or you arrive on your own. A known flight master
can still appear as your next destination.

If a free upgrade for your role is already in your bags, timed
solo Auto can suggest reviewing it before a trip just for quest
money. Details shows the stat change, measured travel time and
what you would keep after the fare. You decide what to equip.
Auto checks the route again when your equipment changes.

For ready quests that pay only money at the same destination,
timed solo Auto adds the confirmed rewards and subtracts one
fare. If the flight would cost the entire payout, Auto looks
for a cheaper route or other work. Each quest stays open until
its own turn-in.

If a hand-in cost is missing, WhatNow can retry the quest
already selected by the game. Your selection stays unchanged.
When you are grouped outdoors and that blocked delivery is all
Auto has left, **Stay with group** keeps the skipped destination
off the cue. Auto rechecks when the group or quest log changes.

You can stay in your outdoor group while turning in your own
solo quest. **Turn in quest** appears for a matching free entry
or a confirmed hand-in at the open NPC. You choose whether to
complete it. Closing the conversation lets Auto resume your route.

In an outdoor group, timed Auto still checks what you will earn
from a personal delivery after the flight. It can suggest a free
gear upgrade in your bags before you leave. If the flight would
use up the reward, Details shows how much you would lose or
whether you would break even.

For a cash delivery with multiple measured routes, timed Auto can
pick a slower trip if it leaves you more money per second. Details
shows the tradeoff. If you save your Hearthstone for later, Auto
keeps it out of this comparison.

When two cash deliveries have the same priority, timed Auto compares
how much you keep per second at each stop. Quests at the same
destination share a fare. Before you book, a price change can make
another stop or nearby work a better choice.

If an ordinary hand-in has no known route and you're in a party
outdoors, timed Auto can show **Stay with group**. As you move,
it can pick up a nearby task that now fits your remaining time.
The distant quest stays in your log.

While grouped outdoors, timed Auto compares your own ready rewards
with a measured trip. A short walk can save the fare or leave your
Hearthstone ready. Details shows the estimated time and what you keep.

For personal quests outdoors in a party, Auto also compares nearby
stops. It checks your bags and equipment before sending you after
a weaker item for the same slot.

If two nearby upgrades pay the same coin per second of running,
Auto favors the stronger piece for your role when you give up
no stats or coin and the walk takes no longer. Details shows
both gains. Moving closer to another reward can change the choice.

Follow the floating arrow to a mapped stop. A small arrow inside
the cue points at an action you can take here. It has no compass
direction. A missing route or unresolved travel time appears as a
status. Auto skips weekly eligibility checks and looks for other work.

When **Take flight** appears, the small arrow can move to the verified
destination on the open flight map. If the button cannot be identified,
the arrow stays beside the text. You choose the flight. A fare above the
plan limit shows **Flight limit reached**.

At a mapped NPC stop, look for the downward arrow over the NPC's
nameplate. If WhatNow cannot identify a unique plate, the small arrow
stays beside the action. Your nameplate settings stay unchanged.

In timed Auto, **Claim gear upgrade** identifies a verified improvement
on the current walk. A different stop can pay more gold. Open Details
to compare the payouts and estimated running times.

If several ready quests at one stop offer gear for the same slot, timed
Auto puts a clear upgrade first. It keeps the usual order when another
item pays more, preserves a different stat, or a quest includes a spell
or currency. You still turn in each quest separately.

For **In Demand**, a temporary gap in the weekly label can leave the
route intact. WhatNow must have seen the acceptance or weekly entry
during this visit to the world. It still checks your progress, the current
reset and the destination. A reload clears that temporary confirmation.

If Auto recommends a nearby turn-in over both travel and farming,
open Details to compare the run, the trip payout after the current fare
and the best observed farm estimate. Unsold drops count at vendor value.
A confirmed gear improvement can break a tie with that estimate.

When a ready quest requires a measured trip, Auto checks what you
would keep after the current fare. A nearby stop can win if its
estimated run takes no longer, pays at least as much and improves
time, coin or gear. Details shows both travel times and the payout.
For example, a 1s reward with a 48c flight leaves 52c. A shorter run
for 60c wins. Terrain and time with the NPC can change the result.

In a timed solo session, Auto can compare free coin rewards when only
QuestieDB lists a nearby turn-in. The game must confirm the completed
kill objectives, payment and absence of a fee or other reward types.
Details shows the listed stop and both running estimates. A listed
location alone cannot combine multiple deliveries into one payout.
If the only item is a verified upgrade for your role, Auto can prefer
it when the walk takes no longer and the coin reward is at least as
high. Details shows the stat gain. You choose and equip the item.

The [Gold card](preview/quest-gold.svg) names the current quest and
shows its confirmed payment on the way and at the hand-in. If you have
several quests for one stop, open Details for the combined estimate.
During combat and taxi travel the card keeps the quest and hides the
amount. WhatNow checks the payment again when guidance resumes.

With **Skip timer**, **Collect quest gold** points to a free hand-in
within 250 yards. For comparable payments, Auto chooses the most gold
per yard of direct travel. A closer stop wins an equal rate. Details
shows both payouts and distances. The walk estimate appears only when
the game provides a usable speed. Terrain can make the trip longer.
A ready gear upgrade or a payment already within reach can take priority.

Auto can add payments at one exact game waypoint. A unique nearby
QuestieDB location counts for a single quest only. The game must still
confirm readiness, reward and zero fee. Each hand-in needs its own receipt.

With **Skip timer**, a free, ready gear upgrade can still get an arrow
when QuestieDB lists a single local turn-in within 250 yards. The same
item, bag and quest checks apply. Auto needs no running speed and shows
no travel estimate for this choice. When one stat decides between two
rewards for the same slot, the card shows that stat's gain over what
you wear. Details compares the two rewards.

When the game places several ready deliveries at the exact same point,
Auto can count their coin together with one confirmed gear upgrade.
Details shows the combined payout, your current quest's share and the
two estimated runs. Each hand-in still needs its own confirmation. When two
stops offer upgrades for the same slot, Details can show the difference in
role stats alongside both totals. Auto favors the stronger piece when you
give up no other stats or money and the run takes no longer.
One upgrade can be at a nearby turn-in listed by QuestieDB. Auto compares
that quest alone against the full payout at the other waypoint. Only
destinations confirmed by the game can combine several hand-ins.
If you were already heading for a coin reward, Auto compares the eligible
upgrades for that slot before changing direction. Details shows the stat
difference and how long each run should take.

If your current walk offers no listed reward, Auto can switch to a
better stop within the same running time. A second delivery there
can make the stronger upgrade the better coin trip too.

If your bags already contain a stronger piece for the same slot, Auto
can suggest reviewing it before a nearby quest that only offers a weaker
piece. Details compares both gains against what you wear. Changing gear
updates the comparison. Each quest still needs its own hand-in.
This also applies when two upgrade stops tie for the best coin rate
against a measured farm. Details shows the stat difference alongside
the farm estimate.

If a slow trip or poor yield ruled out a farm, Auto can reconsider it as
soon as that measurement expires. You can stay still. Auto checks the
time left, current fare and remaining samples before changing direction.

If Auto has no verified task, it can recheck nearby work while you move.
Entering the 250-yard range of a supported quest pin or listed stop
triggers a fresh decision. A direction appears only if the task qualifies.

In a timed session, Auto can reconsider a local quest while you keep
moving. If the estimated run would use all your remaining time, Auto
looks for another task. If Auto is idle, getting closer or gaining speed
can bring a quest back into consideration. The estimate covers the
direct run. Terrain and the quest itself can take extra time.

When Auto compares free hand-ins for gold, it can switch destinations
while you run. It counts each shared stop once and rechecks the rewards
and fees when another stop offers more gold per second of running.
A tie keeps the current route. Open Details for a fresh estimate.

When a ready upgrade competes with a gold hand-in, Auto can switch to
the item as soon as the run takes no longer and the stop pays at least
as much. It checks the item against your role and worn gear again.
Details explains a longer run. You still collect each reward yourself.

For an update to an existing enabled WhatNow installation, you can keep
Forever open. Back up and replace the addon folder as described below, then
use `/reload` and verify the new version with `/whatnow diagnose`.

Build 71619 requires alpha.525 or a later release that lists this build.
Restoring .524 or .523 restores the previous files but leaves guidance
unavailable on 71619. Keep the character save when changing versions.

Build 71542 requires alpha.386 or a later release that lists this build.
Restoring alpha.385 on 71542 brings back **Unsupported client**. Keep your
SavedVariables and use `/reload` after updating the enabled addon.

Build 71427 requires alpha.366 or a later release that lists this build.
Restoring alpha.365 restores the previous addon files. On 71427 that version
shows **Unsupported client** and cannot guide your character. Keep your
SavedVariables when updating or restoring the addon.

WhatNow uses Brazilian Portuguese when the WoW client reports `ptBR`. English
is the fallback for other client languages and lines that lack a Portuguese
translation. Use `/whatnow language enUS` or `/whatnow language ptBR` to choose
a language for this character, then `/reload` to apply it. Use
`/whatnow language auto` and `/reload` to follow the WoW client again. Slash
commands and the copyable diagnostic report use the same syntax in both languages.

1. Find Forever's own `_forever_/Interface/AddOns` directory. For a first
   installation, close Forever before adding the addon.
2. If `AddOns/WhatNow` exists, move a backup of that folder outside `AddOns`.
   Keep the client's `WTF` folder and the character's SavedVariables in place.
3. Extract the archive's `WhatNow` folder directly under `AddOns`. Check for
   `Interface/AddOns/WhatNow/WhatNow.toc` and enable WhatNow in the AddOns list.
4. Enter the world on a level-60 character to complete the welcome. The guide
   starts after **Start WhatNow**. Below the cap, the HUD stays hidden.
   The play-time prompt opens once at a safe character login. Choose a preset,
   enter your own minutes, or choose **Skip timer** to play without a deadline.
   Skip also clears any saved time on return. Auto recalculates right away.
   Use `/whatnow session skip` even in flight. Directions resume after landing.
   Use `/whatnow session` to open the choices again.
   A reload keeps the same deadline. If you log out with time left and the
   game reports the logout time, choose **Continue** to resume those minutes
   or **New session** to start over. The clock waits for your choice even if
   your level loads late or you reload the prompt.
   When the timer ends, **Add play time**
   opens once when the character is ready. Choose more minutes or
   **Skip timer** to update the plan. Left-click **Add play time**
   to reopen the choices after closing the prompt. If you dismiss the resume
   question, left-click **Choose play time** to return to it. Right-click
   either cue for Details. In Auto, a confirmed raid can still show your
   personal save and recorded encounters after the timer ends.
5. For a live smoke check, use a cap-level character with a readable accepted
   quest and run `/whatnow diagnose`. The diagnostic
   window selects the complete report. Press Ctrl+C (Command+C on macOS) to
   copy it. The report contains the addon version, client build and capability
   status. Alpha.275 also reports the verified base class token when available.
   Character names, coordinates, quest IDs and balances stay private. Run the
   report after landing and outside combat for the ordinary world reads.

If **Unsupported client** appears, right-click the cue for Details. Check
the supported builds and the suggested next step. For an unlisted patch,
install a WhatNow release that lists your build and use `/reload`. Keep your
SavedVariables. If the version could not be read, try `/reload` after login.

Starting in alpha.388, `/whatnow diagnose` reports the compatibility reason,
the supported list and a numeric build when available for that client.
`world reads=disabled` means guidance stopped before collecting character
facts. If the client is supported but the class is unavailable, class-neutral
guidance remains possible. [Compatibility checks](https://github.com/felipebarbosa4/whatnow/issues/826)

From alpha.398, `activity` and `decision evidence` describe the current
cue in fixed categories. For example, `guidance=other` with `activity=gold`
and `decision evidence=measured farm trip` identifies travel for a measured
farm. Open Details for the amounts and trade-offs.

During combat or a taxi ride, your current task stays on screen. The arrow
returns when WhatNow can confirm the route again. If combat ends as you
land, the two updates share the same checks for up to five seconds.

The item card keeps the last confirmed gear gain. It hides the walk time
and bag slot until the route or item can be checked again. Equipment,
saved set or talent changes clear the comparison. A bag update also clears
a carried item's gain. WhatNow checks the current slot before pointing to it.

After a combat snapshot, `first after combat` stays at `waiting` until world
reads resume. It then records whether the first plan had the same task,
a different task, no task or a task without a prior comparison. Later changes
to the current cue leave that first result intact until the next combat,
world exit or reload. A match only compares task identity. It cannot prove
that you finished anything. A manual pause stays in effect.

For a quest cue, `/whatnow diagnose` includes the guidance type and the
source of the point. For example, `guidance=quest marker` and
`quest point=current map` mean the game provided a nearby marker that may
be an intermediate stop. Check the next cue on arrival. The report omits
quest names, IDs and coordinates.

From alpha.369, `guidance=status` with `quest items=unconfirmed` means
Auto set aside an item check and found no better action. Open Details to
see the requirement. A pinned or explicitly selected check can instead
show `guidance=quest items`. Neither confirms a shortage or a reward.

When the visible NPC menu and the log agree on a ready hand-in without
a waypoint, look for `quest interaction=open hand-in`. Close the menu
without taking the reward and check that the earlier route returns.
After a real turn-in, `quest reward=confirmed` identifies the latest
accepted quest for which WhatNow processed a matching turn-in event
since loading. `current vs reward` compares the current task with that
occurrence when you open the report. It can show `same occurrence`,
`other task` or `no task`. The comparison alone cannot establish what
caused the current selection.

From alpha.430, one `/whatnow diagnose` after a hand-in can show the
earlier steps even if the cue changed. Use it before another hand-in or
a UI reload. Nothing is uploaded.

- `reward stages` lists first observations for that quest occurrence.
  A `+` groups facts first seen together. A `>` separates observations.
  Missing stages may have happened between checks. `near objective` and
  `near hand-in` mean within 30 yards of a game map point for that stage.
  The point may be intermediate. Only `reward` confirms the receipt.
- `first after reward` waits for the first plan with world reads enabled,
  then keeps the comparison and the new activity category, if any.
  A later pause can change `current vs reward` without changing that result.
  Several hand-ins before one refresh leave only the latest receipt.

From alpha.412, an unknown position can include `position reason`.
An instance suppresses outdoor coordinates. Other reasons identify an
unavailable map, coordinates, map scale or instance check. With
`decision evidence=quest charge`, look for `hand-in charge`. An unknown
charge, a disagreement between sources, an unreadable balance, insufficient
gold and reserved gold have separate labels. The report omits the amounts.
When Auto has no verified task or is waiting for a local quest route,
`auto recheck=pending` means a short retry is scheduled. After five
seconds, `auto recheck=events` means normal game events will prompt
another decision. Neither case requires a manual quest check.

From alpha.373, `world reads` describes the last planning snapshot.
`taxi flight`, `combat` and `dead or ghost` explain why WhatNow skipped
ordinary quest and position reads. `unknown` means it could not confirm
that those reads were safe. `enabled` means the checks ran. Individual
fields can still be unknown. The separate `taxi` field describes the
flight map. It can be unknown throughout a ride.

With the map open, Details can explain why a known stop was skipped.
For a single confirmed stop, `flight route=not listed` leaves the connection
unknown. Only an explicit map result gives `unreachable`. The other values
are `unknown fare`, `unknown cash`, `insufficient cash`, `protected funds`
and `over allowance`. The last two distinguish money set aside from the
remaining flight budget. This line omits names and amounts and clears when
the map closes or an eligible flight replaces the check.

In combat and on a taxi, the cue keeps your last task and its destination.
For example, if combat interrupts a Hearthstone trip to gather Runecloth,
the cue shows **Find Runecloth** and the farm location. A quest trip
keeps the quest name in the same card unless an item or other objective already fills it.
After combat the route is checked again before you see a travel action.
When you board a suggested flight, the cue shows the objective behind
the trip. The destination names your goal and may differ from the landing.
The arrow and live controls wait for fresh information. Right-click for
the reason. The report still describes the suspended planner. If you
reload mid-flight or have no previous task, **In transit** can appear.
If combat or flight information briefly disappears while you are alive,
the cue keeps the objective already on screen. When an interruption has
yet to be confirmed, you may see **Waiting** until the next update.
After combat or landing, WhatNow checks the task again. If the game is
slow to update, WhatNow retries after 1, 2 and 5 seconds. It then waits
for another game event. The old arrow stays hidden until the task and
direction can be checked again.

If the game reports that you are dead or a ghost, **Awaiting revival** replaces the
task even while the game still reports combat or a flight. Your pin
and play window stay in place. Guidance resumes when the game confirms
you are alive, out of combat and off the taxi. Manual pause stays on.
[#1220](https://github.com/felipebarbosa4/whatnow/issues/1220)

For a flight check, open the native map and run the report before
selecting a route. `flight quote=reserved` means the planner has set
aside a fare. Check again after landing. The report separates the
tracked flight stage, fare and landing. A matched fare indicates
the observed cash change matched the reserved fare during flight.
A manual payment or release is labeled separately. An expected
landing confirms the flight destination only. An unverified landing
can mean a different destination or an unreadable distance.

The report uses the pending tracked trip while its fare is unresolved,
even if you take another flight. Otherwise it can show the last resolved
flight or refusal until another selection or reload. Saved pending
fares still survive reload. Missing lines supply no evidence of an
outcome. The addon never sends this report.

To flag a suggestion, type `/whatnow report` or choose **Report** under
**Settings → Commands**. This captures the cue at that moment, even if
the plan changes while you choose a reason. Keyboard shortcuts also work.

| Reason | Command |
| --- | --- |
| Wrong location | `/whatnow report location` |
| Cannot access | `/whatnow report access` |
| Already done | `/whatnow report done` |
| Bad estimate | `/whatnow report time` |
| Not interested | `/whatnow report interest` |

The controls follow the addon language. The copyable text uses stable
English categories. Review it before sharing. If you choose to report an
issue, copy the text into a matching [GitHub Issue](https://github.com/felipebarbosa4/whatnow/issues)
and describe what you expected and what happened. For a route issue you
can add the public name of the missing stop. Keep player names and private
logs out of the report. WhatNow does not save or send feedback. Reporting
an activity leaves it in the plan. Use **Later** to defer it.

For a performance smoke check, use `/whatnow diagnose performance`. Close
the window and play normally for 30 seconds. Open `/whatnow diagnose` again
and copy the report. The sample measures up to 24 ordinary refreshes within
that window and shows their mean and peak time with workload counts.
The report reads the game's addon tick times and current WhatNow memory
when available. Start a new sample with the performance command.

To roll back, close the game, move the current `WhatNow` folder out of AddOns,
and restore its backup. The candidate keeps the earlier character envelope and
preserves completed work, preferences and confirmed flight expenses across
compatible package changes. A previously quoted fare is rechecked after load.
Leave the SavedVariables in place.

If `/whatnow` reports `Needs check` and asks you to reinstall, close the game
and replace the whole `WhatNow` folder from the verified ZIP. Keep your
SavedVariables in place.

A stock goal can show **Check craft goal** if its recipe is unavailable
in the installed data pack. Open details to review it. The request is
retained for a compatible pack, and you can select a new recipe or use
`/whatnow craft clear` to cancel the request.

## Weekly dungeon pickup

At level 60, log in solo with Auto and PvE or Both. Follow the arrow to Pix Xizzix in Booty Bay for **In Demand**. It can point first to a local flight master or the Ratchet docks. A straight bearing across a continent does not account for terrain. The NPC confirms this week's offer. Accept it in the game.

If Auto has no other task, it can also show the pickup to an outdoor party. A full log or a completion flag pauses the trip. Details explains the reason and `/whatnow diagnose` includes **weekly pickup** when available. After a party change inside the dungeon, **Party ready** confirms the current wing. **Follow quest marker** points to the game's marker on your floor. Details names the boss and the item. [#1113](https://github.com/felipebarbosa4/whatnow/issues/1113) · [#1112](https://github.com/felipebarbosa4/whatnow/issues/1112)

**Join LFG** appears below the cue while the current weekly has identifiable items left and you are solo outside an instance. Click it to open Group Finder with matching dungeons selected. Confirm your role and use the game's Post button. The tool keeps existing listings and drafts intact. A missing or ambiguous dungeon stays unselected. The button goes away in combat or when you have all the items. [#1086](https://github.com/felipebarbosa4/whatnow/issues/1086)

If your post only covers finished or unrelated dungeons, **Open LFG** brings up the current post. Keep following the arrow to the meeting point, or use the button to review the remaining dungeons. You control any edits and posting. WhatNow leaves hidden drafts alone. [#1170](https://github.com/felipebarbosa4/whatnow/issues/1170)

**Group Finder unavailable** means access is blocked or the interface is not ready. **LFG listing unmatched** means WhatNow cannot safely match or reopen the post. Details lists the outstanding bosses. The shortcut returns when the game confirms a usable listing state. See **weekly LFG** in `/whatnow diagnose`. [#1116](https://github.com/felipebarbosa4/whatnow/issues/1116)

With a weekly button shown, `/whatnow diagnose` includes **weekly button** and **cue arrow**. A mapped arrow gives a world direction. A button arrow points to the weekly control. An action arrow belongs to the current task. **Inside** and **clipped** describe frame bounds. **Hidden** means the frame is invisible, and **unknown** means its placement could not be read. These checks cannot tell if another window covers the button. The report excludes screen coordinates. [#1173](https://github.com/felipebarbosa4/whatnow/issues/1173)

When Auto selects the weekly, the cue names a dungeon and the arrow points toward its outdoor meeting spot or the next departure. Details names the boss. For example, the first missing Titan Relics drop can lead to Sunken Temple for Shade of Eranikus. A shared entrance may serve several wings. The button stays available while you travel. If a direction is unavailable the arrow can point to **Join LFG** or **Browse LFG** instead. [#1119](https://github.com/felipebarbosa4/whatnow/issues/1119)

When several drops are missing, Auto favors a meeting spot in your zone, then the shortest comparable approach on your continent. Details explains the choice. The distance estimate covers travel in a straight line. Terrain, forming a group and finishing the dungeon can take longer. Browse LFG respects your posted wings. Passing another entrance keeps the wing your party confirmed. [#1122](https://github.com/felipebarbosa4/whatnow/issues/1122)

In a party with a session timer, Auto uses your recent dungeon visits to choose between nearby weekly wings before you confirm. With three matching visits, it budgets the walk, your longest visit and two extra minutes. Details shows the average and the comparison when available. If every remaining wing has a usable estimate and none leaves time before both deadlines, **No run fits** replaces the confirmation until the plan changes. One visit may still leave other drops to collect. [#1176](https://github.com/felipebarbosa4/whatnow/issues/1176)

When a measured wing takes too long, Auto can suggest meeting at another entrance. **Visit time unknown** in Details means the estimate covers only the trip to that meeting point. **No timed route** means WhatNow could not verify another accessible approach within the time left. If the estimate changes between a meeting and a full visit while you click, the button updates and waits for a fresh click. [#1179](https://github.com/felipebarbosa4/whatnow/issues/1179)

WhatNow requests missing item names automatically. If objectives are unavailable, it can use item counts including your bank to identify a missing drop. This does not confirm a completed objective, an open gate or enough time for a run. [#1089](https://github.com/felipebarbosa4/whatnow/issues/1089)

For an active In Demand quest, the boss and dungeon come from the items still needed. A different calendar flag does not change that route. If the game marks the quest failed or cannot identify a drop for a differently classified quest, **Open LFG** opens the listing tab without selecting a dungeon. It does not post or join a group. [#1137](https://github.com/felipebarbosa4/whatnow/issues/1137)

After you join a party, the LFG shortcut closes. For a weekly with a different calendar or task flag, Auto can keep the meeting direction. Inside the matching wing, **Follow quest marker** points to a unique quest pin on your floor. Without a reliable pin, the cue names the boss. After a drop, the old arrow clears. Outside, Auto looks for the next dungeon or the route to Pix when all three drops and a free hand-in are confirmed. [#1140](https://github.com/felipebarbosa4/whatnow/issues/1140)

If an unrelated quest is hidden, WhatNow can still guide you to the weekly dungeon. It checks all four In Demand quests and keeps the arrow and LFG shortcut when it can confirm one active quest and the remaining drops. [#1119](https://github.com/felipebarbosa4/whatnow/issues/1119)

If the weekly itself drops out of a partial log, solo Auto can still use the game's live quest objectives. With one confirmed active variant, the arrow follows the next missing drop and **Join LFG** selects the remaining dungeons. WhatNow leaves the log alone. If the objectives are unavailable, bag contents alone cannot establish which dungeon you need. [#1136](https://github.com/felipebarbosa4/whatnow/issues/1136)

If Auto is guiding you to a different reward, **Join LFG** or **Browse LFG** can still appear for In Demand. The arrow stays on your current task. When quest text is unavailable, WhatNow can use confirmed item counts including the bank. Conflicting counts hide the shortcut until they agree. [#1128](https://github.com/felipebarbosa4/whatnow/issues/1128)

Closed Group Finder before posting? Click **Join LFG** again to reopen your draft. Your existing choices stay intact, even if your quest progress has changed. The shortcut requires access to premade groups. [#1094](https://github.com/felipebarbosa4/whatnow/issues/1094)

After you post, **Browse LFG** opens the group browser for dungeons in your listing that still match unfinished weekly objectives. The arrow points to this button when weekly preparation is your next step. Details separates any other missing items. Choose a group yourself. The shortcut leaves your post intact and disappears when you join a party. [#1097](https://github.com/felipebarbosa4/whatnow/issues/1097)

In an outdoor party, look for the proposed dungeon above **Party ready**. Click when your group agrees to that dungeon. If it needs a key and WhatNow cannot confirm yours, click **We have access** only after someone confirms they can open the gate. The same button handles both steps in Auto or Dungeons. A new objective or changed party needs fresh agreement. Your session limit still applies. [#1099](https://github.com/felipebarbosa4/whatnow/issues/1099)

If the open flight map cannot offer a usable trip to the weekly, the arrow can fall back to a straight bearing toward Pix or the Ratchet docks. It stays off the same rejected departure after the map closes. An updated budget, a change to your session or a newly opened flight map can restore the flight. A bearing does not establish travel duration or guarantee a walkable path. [#1091](https://github.com/felipebarbosa4/whatnow/issues/1091)

Once the weekly is ready, head outside and follow **Return to Pix** or the departure arrow. From Kalimdor, **Reach the docks** leads toward the Ratchet boat to Booty Bay. A straight-line estimate covers only the indicated leg. If the game points to a different hand-in map, **Destination unclear** stays visible until the destination can be resolved. [#1109](https://github.com/felipebarbosa4/whatnow/issues/1109)

## Controls

Click the cue or type `/whatnow` to open details and Next. Use
`/whatnow settings` for optional settings and Shift-drag the cue to move it.
The player makes every gameplay decision and performs every gameplay input.

Choose **Journal** in Details or use `/whatnow journal` to see today's
suggestions and recent work. **History** or `/whatnow history` shows completions
already recorded for this character. The list identifies game confirmation and
manual marks. **Undo done** removes the manual mark. Earlier records may have
no date. The Today list follows the game's daily reset when the timer is readable.

Open **Sets** in the Journal or run `/whatnow sets` for the eight pieces
of your class's Dungeon Set 1. Hover an item for its loot source and access
details. With **PvE** or **Both** selected, choose **Follow set**, or select a
row and choose **Follow piece**. After your group agrees on the dungeon, use
**Travel → Current group → Ready** or `/whatnow group ready`. Use **Access**
or `/whatnow group access` after the group confirms a required gate. The list
updates when the client reports the exact piece in your equipment or inventory.

Open **Tier 1** in the Journal or run `/whatnow tier` for your class's raid
rewards. Use **Next variant** if your class has more than one set. Hover a
piece for its matching token, known source and covered exchange requirements.
With **PvE** or **Both** selected and the token in your bags, click the piece
and choose **Follow token** to reach Loren Ravenlock in Mount Hyjal. If you
already accepted a matching exchange, choose **Follow exchange**. The guide
uses the quest log to identify the missing item and its dungeon. Use
**Travel → Current group** to confirm the route and any required access.
When the quest is ready, return to Loren and verify the offered piece in the
game. The Journal records it when the client reports that you own it. Use
**Stop following** to clear the target.

Open **Writs** in the Journal or use `/whatnow writs` to check carried,
accepted and completed Craftsman's Writs. Auto can suggest a carried writ
while your current Special Deliveries quest still needs one. Reputation
focus can also suggest a carried writ on its own. Open the item to see the
exact requested goods. Once the game reports the writ ready, WhatNow can
guide you to the current hand-in location. The Journal updates when the
game confirms a delivery.

When you open a trainer on an English client, Auto can spot the next
rank for either of your learned primary professions at its current cap.
**Review training** shows the price and benefit in Details. **Train Mining**,
for example, means the offer fits your explicit training budget and
available cash after your reserve. You decide whether to buy. Closing the
trainer or learning the rank removes this temporary cue.

With your own profession window open, use **Settings → Stock** to select a
verified learned recipe and the number of additional items to plan.

In Settings, use **Goals** for routine, profession and raid focus.
The selected goal governs the current suggestion and Next. An accepted
quest can help when its verified reward or prerequisite serves this goal.
Use **Auto** for the default choice among qualified tasks.
Choose **PvP** or **Both** to include Field of Honor. A current offer, a
nearby quest marker or an accepted objective can provide guidance. Open
Details to see the current objective, its progress card and why the quest is
relevant. Hover the objective icon for the native count when available.
In Tanaris, PvP Auto can point to Wizzik Dustfizz in Gadgetzan to check
unfinished seasonal quests. Talk to Wizzik to see the current offers. A
ready hand-in for a reviewed stage can also point back to Wizzik.
In PvP Auto, the local arrow can lead you to a named Battlemaster in a
covered faction capital. At arrival, speak to that NPC to check the queue.
A matching Field of Honor objective can use the corresponding Battlemaster.
Warsong Gulch and Arathi Basin can advance Honor and Rank Points. Check the
game's queue and match timing before committing to a new match.

With a play window and PvP or Both selected, Auto can compare available
local battlegrounds before you open a queue. It needs three recent solo
runs for the same battleground. It adds the estimated run to the NPC
to your longest queue and match, plus two minutes. Details also shows
your average. **Find Battlemaster** leads to the NPC. **Talk to Battlemaster**
means you have reached the listed location. Open the matching queue
to review the match. Terrain, waits and match lengths can change.
You decide whether to join.

As you move, Auto can switch to a better local queue or resume a visit
when the shorter walk leaves enough time. Details can show a second
battleground's estimate for comparison. **Match won't fit** means the
allowance would use all your remaining time or more. Open Details to
see the difference. Estimates can change before you arrive.

PvP Auto can guide you toward your faction's Greater Insignia. Hover the
item icon for its tooltip or open Details to see the control-break benefit,
your PvP rank and your available Honor. The guide favors an eligible
battleground that can advance the rank requirement. While Honor is short,
it uses a current bonus Honor flag to choose between comparable options.
Details explains the reward and any reached weekly rank cap. At Rank 2 with
enough Honor, guidance can point to your faction's vendor. At the counter, Details shows
the current coin and Honor price when it can read the offer. The purchase
cue uses your equipment cap, protected coin and free bag space. You choose
whether to buy the item.

Once you have that trinket, PvP Auto can show a Rank 3 cloak that fits an
empty back slot or improves the stats it can compare. Details explains the
gain and the remaining Rank Points, Honor and Arathi Basin marks. If both
cloaks qualify, the all-stat cloak appears first and Details names the
armor-focused Cape. The current vendor offer and your spending limits
govern the purchase cue.

Use `/whatnow legacy` or **Goals → Legacy Points** to view current challenges.
The panel shows account-earned points and the confirmed balance available to
spend on this character when the game supplies both readings. Choose the
**Legacy** focus to guide a covered quest or a milestone in a profession you
already know. PvP focus keeps profession recommendations out of the routine.

**Travel** exposes navigation ownership, Hearthstone, group choices,
session minutes and finish options. **Map marker active** means a game waypoint
is taking priority in Auto. **Other guide selected** reflects the saved
navigation choice. Open Details and press **Follow WhatNow** to use its arrow.
**TomTom route active** means the reviewed TomTom v4.5.0 release owns an active
target or its arrow is controlled by another addon. WhatNow's handoff leaves
TomTom's route and settings alone.
A ready daily or weekly hand-in uses its
own reset deadline. An optional measured return uses the remaining play
window. Open Details to see the applicable limits and choose a different
activity when travel needs checking. Enter whole copper in **Spending** and
press **Apply** or Enter. Your reserve protects coin. Flight cap applies to
the active goal. Other caps apply to one purchase, and the equipment cap
also applies to Repair All. **Commands** includes the diagnostic button.
Turning login resume off applies to the next load. Use **Pause** or
**Resume** to control current guidance.

For a covered local destination, the arrow updates as you move and turn.
Upon arrival, the cue shows the current action if the game confirms it.

In Auto, a broken equipped weapon or armor piece can bring up a known
repair vendor nearby. Open the merchant to check the live Repair All quote.
That quote includes eligible items in your bags. The cash reserve and any
equipment cap apply before WhatNow suggests the full repair. A confirmed
durability change lets Auto return to the saved routine.

In Auto or Quest focus, a verified nearby quest start can appear when your
journal has space. Check the giver when you arrive. Open the quest's details
in the game to see **Accept quest** when the current offer is ready and
you have space. After you accept, WhatNow follows the observed quest in
your journal.

Auto skips accepted quests when it cannot identify the next action.
A map point alone cannot qualify an ordinary solo objective. For example,
Details can show how many kills remain on an objective you already started
or which items you still need. A confirmed hand-in can qualify on its own.
If nothing qualifies, **No verified task** clears automatically when a
suitable action becomes available. You can still select Quests or pin a task.

In Solo Auto, if your current quest needs a location or readiness check,
the cue can temporarily follow another confirmed solo quest in your current
map. It can also do this when a group quest is waiting for a party. Open
Details to see the reason. Auto resumes the original quest when its evidence
returns. Your current flight allowance and expenses carry through the change.

In Felwood, Winterspring or Azshara, choose **Reputation** to focus on the
supported Timbermaw introductions and material exchanges. Once the
introduction is confirmed, the cue can show which item to collect and where
to look.
Hover over its icon for the game tooltip. When you carry an unprotected batch
of five, the cue can point you to the giver. **Turn in materials** follows
current readiness. Check the next batch after the game updates your stock
and standing.

In Azshara, Ekkal accepts Severed Legashi Horns and Blackmaw Pouches. The
first pouch quest has its own completion. Its confirmation opens guidance
for the repeatable exchange. If the current objective needs more pouches,
**Prepare dungeon** names Blackmaw Hold. With a current party, use
`/whatnow group ready` or select **Ready** under **Travel** in Settings.
The cue can use a matching nearby map marker. Inside Blackmaw Hold the
cue follows your carried pouches. **Return to giver** appears once a
batch is available after your reserve.

Hover over an objective icon to see the item's game tooltip or the quest's
name. If the game lists an item in the tracker for the current ordinary quest,
the cue can show that exact item while you travel or work on the quest.
For supported collections such as Westfall Stew and Raptor Thieves, the
cue can show the first item still needed in the journal. The icon follows
confirmed progress. Open Details for the current quantity.
For another ordinary collection quest, open the giver's progress window
if it shows the required items. When these items match the current journal,
the cue can use the game's item link during the same accepted quest in
this world session.
Click an ordinary objective icon to open Details. For a covered attunement,
click its icon, choose **Attunements** in details, or type `/whatnow attune`
to see the Upper Spire key, Crescent Key and your
faction's Onyxia and Scholomance chains. Hover over a step icon for its status and covered
locations. For steps with verified materials or a starter item, hover those
icons for the item tooltip. Counts compare the current carried quantity
with the required amount when multiple items are needed.
The current unlock's Details name the access it grants, the current stage
and any turn-in materials still missing or unreadable. Next in Unlocks
focus continues the same access chain when another step is supported.

When a ready quest costs coin to turn in, WhatNow sets that amount aside
in the plan alongside your reserve and flight fare. You can open details
to see a confirmed charge. Auto skips a blocked cost check and can suggest
other eligible work. **Hand-in pending** can appear when there is no other
task or you have pinned the quest. WhatNow reads the cost again when the
quest log or your balance changes. An unknown cost never counts as free.
Only the game can confirm a reward. [Quest cost handling](https://github.com/felipebarbosa4/whatnow/issues/828)

When your next stop is in one of the six faction capitals, a Mage can get a
teleport cue if the spell is learned and ready and a Rune of Teleportation is
available in your bags. Use `/whatnow keep 17031 amount` to protect runes.
A Druid can use a learned Teleport: Moonglade for a verified destination
there when the spell is available in caster form.
In a timed session, keep following the current cue while Hearthstone is
on cooldown. If a measured trip to pick up or turn in a quest could still
fit, Auto compares it again when the cooldown ends. For measured farm
trips, Auto and Gold also compare the return with staying put or taking
a flight. They allow time to reach the site and gather. You cast the spell.
Use `/whatnow hearth save` to keep Hearthstone for a later leg.
After you use Hearthstone across maps, WhatNow can learn the bind from the
matching cast, current cooldown and observed arrival in the bind subzone.
It uses that position for the current session. You can also use
`/whatnow bind` while standing at your bind.
When you change your bind at an inn, WhatNow can observe the new position
at the game's confirmation event. A confirmed new bind retires the earlier
position. If the event position is unavailable, a later Hearthstone arrival
or your own bind mark can confirm it again.
For a current route to your verified bind, WhatNow can check the item again
when its observed cooldown is due. The game still confirms that it can be used.

When WhatNow can match your selection, fare and landing, it remembers how
long your flight took. Check details for the range from recent trips on the
same connection. With `/whatnow session minutes`, repeated observations can
help compare the flight leg to your time limit. It leaves time beyond the
landing unknown.

For the same cross-map destination, WhatNow can compare those flights with
your measured Hearthstone trips from the current map. Matching the cast and
the landing at your confirmed bind provides that timing. Overlapping
observations preserve the ready, non-paying return when it fits your limits.

Use `/whatnow finish bind` or stand at a readable outdoor spot and use
`/whatnow finish here` to return there after your current quest or other
goal with a tracked completion. With no such goal, the return starts right
away. `/whatnow finish now` starts the return early and `/whatnow finish auto`
clears it. Guidance pauses at the verified finish until you choose a new
goal, clear the finish, or log in again.

Use `/whatnow finish bind next` when the current step and Next are two
ready solo quest hand-ins with readable destinations. Finish keeps that
order across reload and waits for each reward before guiding the return.
When the stops match covered routes, details compare using Hearthstone
for the first trip with keeping it for later. Later flights and readiness
are checked again at departure. An explicit time limit counts from
selecting the pair and requires timing evidence for the proposed travel.

For a covered quest hand-in, the travel cap can include a finish already
within reach or a repeatedly measured Hearthstone return. Time on a
measured outward flight can count toward the current cooldown. A finish
marked near your currently confirmed bind can use the same return
observations. Details show the forecast and the remaining uncertainties.
WhatNow rechecks the item before recommending the return and uses your
actual position to confirm the finish. Time to complete the activity
stays unknown.

With a play window in Auto, a ready daily or weekly hand-in can gain
priority when the game confirms its reset and your matching flight or
Hearthstone trips place you near the giver before both deadlines. The
current offer and fare must still qualify. Allow time to turn it in and
open Details to see why the hand-in was selected.

For a covered class-set or In Demand boss, confirm your group at the entrance
and return through the same gate after defeating the boss. WhatNow can record
that visit. With three recent visits in the same scope, a future timed visit
at that entrance can use the longest observation plus two minutes. Details
shows the measured range. Loot still advances through current item evidence.

Once your group agrees on a covered visit, WhatNow can point you to
the same entrance from up to 250 yards away on the same map. Details
includes the estimated run, your longest recent visit and two extra
minutes. **Dungeon won't fit** means that allowance leaves no time to
spare before the end of your session or the weekly reset. The estimate
can change as you move. Obstacles may make the run longer.

In Auto you can also enter with your group without selecting a dungeon.
WhatNow can time the trip for each covered boss you defeat if it sees a
fresh instance, the fight and your return to the same entrance with the
same group. For example, defeating two bosses in one visit gives each
boss one observation. Three comparable visits are still needed to plan
another run. Shared entrances require a confirmed wing. For Blackfathom
Deeps, the game must also identify the five-player version and the
matching Aku'mai encounter. A missing dungeon listing leaves the visit
unmeasured.

In Scarlet Monastery Cathedral, the first fall of Mograine is too early
to count. WhatNow needs to see Whitemane join combat, Mograine fight again,
his final defeat and the successful encounter. If the game hides either
enemy's identity, the timer skips that visit. Eligible timings from the two
previous data packs still work after this update.

At a dungeon entrance, Auto can suggest a Legacy run for your party during a
timed session. Open Details for the boss, challenge credit, average time and
allowance. After agreeing with your party, use `/whatnow group ready`.
Use `/whatnow group solo` to dismiss proposals for that roster.

When a current objective requires crossing between the covered zones, the
cue can give a straight-line bearing to the dock or tower from the departure
zone. Close to the boarding area it shows the name alone. Both factions can
check the Ratchet–Booty Bay boat. Alliance can check Menethil–Theramore, and
Horde can check the Durotar and Tirisfal zeppelin. Confirm the vessel at the
stop. Details identify the other end of the line and show that wait and
travel time are unknown.

When an untimed solo Auto route needs confirmation, the cue can show a
quest from your log in the current map. Details identify the quest waiting
for a route. A usable route or a specific travel check brings it back, and
its flight allowance stays with it while you work locally.

Auto and Gear focus can highlight equipment from a supported quest you have
accepted. The cue uses the icon of the qualifying reward, including a reward
choice. Details show observed gains and losses for primary stats, armor,
block value, resistances and readable attack, spell and healing bonuses.
The item and worn values stay separate when a difference is unavailable.
A comparison can also identify items to keep
when they are marked with `/whatnow keep` or used by a readable saved equipment
set. Check which copy the set uses. Use `/whatnow compare clear` to clear an
explicit carried-item comparison.

With a play window in solo Auto, **Claim gear upgrade** can point to a
stronger ready quest reward for the same worn slot. Both destinations
must have a direct run estimate that fits. The stronger reward must cost
no extra time, stats or coin. Open Details to see both gains and times.
The estimates cover running only. Terrain and the hand-in can add time.

If another free hand-in offers only coin, Auto can favor an upgrade that
also pays at least as much and takes no longer to reach. Details shows
both payouts and run estimates. Shared stops keep their own comparison.

Timed solo Auto can favor a free local delivery that pays more than
the selected farm's high estimate for the same window. A confirmed
gear gain can break a tie. Details shows the run estimate and the
farm estimate after travel and fare. Unsold drops use vendor prices.
For several confirmed rewards at the same point, Auto counts one walk.
Details shows the combined payout and the current quest's share.
Each hand-in still needs its own receipt. If the stop wins, visiting
the old farm later does not count as following that route.

A farm estimate can cover less time than your session. For example, if
the comparison covers two minutes, a delivery must take less than two
minutes to reach. Auto rechecks both options as you move closer or farther
away. The running estimate excludes terrain and time at the quest giver.

While you move, a delivery that was too far away can become the better
choice. Auto compares it again once the estimated run leaves time to
turn in the quest. **Collect quest gold** identifies a free coin reward
even when only one such delivery qualifies. Open Details for the payout
and the estimated run. Each quest still needs its own turn-in.

Timed solo Auto can also switch from an ordinary walk with no listed
rewards to a free upgrade for your role or a coin reward. The new run
must take no longer. A pin, a shared delivery stop or a known follow-up
protects the old destination. The original quest stays in your log.

Open a comparison's details to see the dungeon set bonuses the replacement
would gain or lose. **Review set bonus** appears in Gear focus when a better
stat line could cost a set bonus, or when the item reaches a known set
bonus with a stat trade-off. The check uses the set shown by the game for
each item and your current worn pieces.

For a current quest with comparable equipment, open details and choose
**Rewards**, or use `/whatnow rewards`. Fixed rewards and choose-one options
appear in separate sections. Hover an icon for the exact item tooltip and
scroll to compare readable stat changes, slots and set bonuses. You choose
the actual reward in the quest window.

When Auto shows **Review stat gain** without a gear role, it can point
to the stronger of two pieces for the same occupied armor slot. For
example, if one cloak gives more Agility and all other stats match,
the cue shows the Agility gain. A tradeoff keeps the existing selection.
You choose whether to equip it. [#1227](https://github.com/felipebarbosa4/whatnow/issues/1227)

When comparing two pieces in your bags, the green value shows the gain
over your equipped item. If both cloaks add the same Agility and one
has more Ranged Attack Power, the cue highlights Ranged Attack Power.
Open Details to compare the other stats. [#1232](https://github.com/felipebarbosa4/whatnow/issues/1232)

**Review carried gear** can appear when a usable item in your bags fits an
empty equipment slot or offers a confirmed gain across the supported stats.
A loss in the compared stats leaves the item for deliberate comparison. A carried
option for an empty slot takes precedence over buying or starting an
unplanned craft for the same slot. Open details for the comparison.

**Review crafted upgrade** can appear while you have a learned recipe
selected in your profession window. Open Details for the role improvement,
ingredients, their vendor value when available and the estimated time to
craft one item. The recipe must fit your remaining time with two seconds
to spare. You need the unreserved materials and a free general bag slot.
The preview ends when you close the window. Only you can craft the item.
Compare the actual result before equipping it.

**Ring stat gain** or **Trinket stat gain** means an item in your bags
improves stats for your selected role or a role supported by your active
talents. Open Details to see the slot, the item you keep equipped and the
gain. Auto can show this before an ordinary nearby quest hand-in in a
timed session. You choose whether to equip the item. Auto rechecks the
quest after the change.

While a merchant is open, Gear focus can suggest a usable item for a
confirmed empty armor, cloak or neck slot. The cue checks a single-item
coin offer, available bag space, your per-purchase gear cap and your cash
after protected funds and a pending fare. Auto can offer a comparison.
After an advised item appears in your bags, review that carried item even
after leaving the vendor or reloading. Your character still chooses what
to buy and equip.

Use `/whatnow seek 17713` to track Blackstone Ring from Princess Theradras
in Maraudon. WhatNow tracks the observed encounter separately from owning
the ring. The goal stays available after a run with no ring. A carried or
equipped copy completes it. Use `/whatnow seek clear` to clear the request.

In Gear focus, targeting Foe Reaper 4000 in Westfall can show a possible
Large Rucksack upgrade. Check the details for the possible drop. An available
quest, craft or affordable vendor option takes priority. The cue updates when
the bag is actually in your inventory and still adds general bag space.

Dungeon focus supports the four In Demand quests. Check the offer with Pix
Xizzix to see the next dungeon whose item the quest log still needs. Confirm
readiness with **Party ready** or `/whatnow group ready`. For Upper Blackrock Spire, Scholomance
and Dire Maul North or West, the planner checks your character's carried key.
If the cue asks you to check entry, use **We have access** or `/whatnow group access` after your group
confirms who can open that entrance. Details list the encounters and current
entry requirement. The game confirms turn-in separately.

With a time limit and no measured run, follow **Meet at entrance** to a
known gate or **Meet outside** to the agreed dungeon's outdoor landmark.
For example, a Dire Maul group leaving Booty Bay can follow **Reach the docks**
to the boat for Ratchet. On the other side the arrow can point to a nearby
flight master or show the direction to the meeting point. A flight still
needs a live offer. The compass cannot follow roads or avoid terrain.

Details estimate the straight-line distance in running time to the displayed
stop only. The arrow clears on arrival, when this estimate leaves no time
or when the group changes. The crossing and dungeon can take longer.
Arrival at an outdoor landmark leaves the weekly objective open.

Both factions can follow the Seal of Ascension quests from level 57. A
current offer or accepted quest can put the chain in Auto. Check Vaelan's
gemstones and forging supplies in the details, and confirm your group for
each objective. The addon tracks the carried ring once acquired.

The Scholomance key starts at Chillwind Camp for Alliance or the Bulwark for
Horde. The first two steps start at level 50. The key quests continue at
level 55. The track shows the fragment count, mold, two Thorium Bars and
Araj's Scarab. The game confirms the current coin cost at the Gadgetzan
hand-in and whether you carry the finished Skeleton Key. Your group can
still confirm another way to open the gate.

For your own Crescent Key, use `/whatnow key crescent`. The cue guides you
to Dire Maul East and uses the current wing or target when available. The
group route is planned for level 54 and up. WhatNow needs to see the key
in your carried inventory to finish the acquisition. You can also inspect
the route with `/whatnow attune crescent` or by clicking the key icon when a
weekly stop needs it. Use `/whatnow key clear` to leave the personal key goal.

Use `/whatnow raid barrow`, `/whatnow raid hyjal` or `/whatnow raid onyxia`
to prepare for one of the first raids. Details distinguish the announced
opening, your current saved-instance list and the published approaches.
After opening, a current matching map pin can guide a group to check a nearby
entrance. The Barrow Deeps also has an approach through Blackmaw Hold.
Confirm the passage and entry with your group. For Onyxia, follow your
faction's attunement if you need the Drakefire Amulet. The Horde introduction
starts with Blood and Thunder in Kargath. Use `/whatnow raid auto` to clear raid focus.

With Barrow Deeps selected, open Attunements to follow the Brooch of the
Wardens for Vord'anaar Prison. The guide checks the five corrupted shards,
then follows the two Secret of the Barrow Deeps quests with Thera
Duskwhisper in Winterspring. The second stage needs two Arcanite Bars,
one Greater Eternal Essence and one Intricate Filigree. If you need the
Filigree, check Nelanna Keeneye's current offer at Honored Watchers standing.
The guide recognizes prison access preparation when you carry the Brooch.

Auto can also surface a carried Unsullied Owl Statuette near the Watchers
camp. Reputation or Barrow Deeps focus can follow the delivery from farther
away when current travel evidence supports it. The quest awards 1,500 base
Watchers reputation.

After You're Hired!, Horde characters can check Special Deliveries with
Dokimi at the Crossroads trade camp. The addon matches the current quest
conversation on an English client and follows the game's writ counter after
acceptance. The character can resume the accepted quest after a reload.

With a supported craft goal, open your own recipe book once to verify the
recipe. The open character bank can suggest a manual transfer, and an open
merchant can suggest buying a needed reagent in whole bundles. A free general
bag slot or room in a single matching unbound stack can support the quantity.
Set a cap with `/whatnow materialbudget copper` for buying guidance. The plan
checks your current coin, reserve and any outstanding fare. Open details for
the quantity and price. The next cue uses the items you actually carry.

For a learned skill recipe, **Map** follows a reviewed local seller when
available. When Details offers **Auction** or **Vendor** beside that control,
select it to switch venues and check the current listing or stock.

For a confirmed pattern purchase, open your mailbox. **Open pattern mail**
shows the page and row of a matching auction attachment with no payment due.
Follow the arrow to change pages and open the letter. **Take pattern**
points to the matching attachment when your bags have room. If a control
cannot be located, the arrow stays beside the cue. You open the letter
and take the item yourself. WhatNow waits for the pattern in your bags
before suggesting that you learn it. [#484](https://github.com/felipebarbosa4/whatnow/issues/484)

For a larger stock goal, **Craft items** and **Craft materials** can suggest
the quantity your bags can support now. A Linen Bag goal can start with
bolts while you still need thread. Check details for the batch size.

In Profession focus, open the Auction House buy view for a missing ingredient
of your verified recipe. The cue shows that ingredient and details show the
current listing estimate when enough is available. For purchase guidance, set
a material cap and open checkout for the exact shortage. Buy and collect the
ingredient yourself. Open the recipe book again for current crafting guidance.
In Gold focus, open the native buy view for a covered cloth or Skinning material. If there
is no higher-priority Gold step, the cue shows the item icon and a price review.
Hover the icon for the item tooltip. Open WhatNow details to see a current
asking price and the vendor value of any unreserved stock you carry, when
readable. If a cash quest or farm cue is already active, the review stays in
details. A timed farm measurement takes precedence over the price review.

Use the recipe's English name or its spell ID when choosing a stock goal.
The exact recipe must be learned by your character. Cooking Smoked Desert
Dumplings requires a confirmed Iron Oven.

| Stock request | Profession |
| --- | --- |
| `/whatnow craft Major Healing Potion 2` | First Aid |
| `/whatnow craft Greater Fire Protection Potion 2` | Alchemy |
| `/whatnow craft Smoked Desert Dumplings 2` | Cooking |

Use `/whatnow craft 18560 amount` for Mooncloth. Open your own Tailoring
window. Each suggested craft requires a confirmed moonwell, a ready recipe
and two unreserved Felcloth. The recipe's cooldown is independent of the
server's daily reset. WhatNow rechecks a near-term expiry while the recipe
window is open. A larger request remains a stock target and advances with
the Mooncloth you actually carry.

For a readable Felcloth shortage, WhatNow can suggest Ruins of Constellas
in Felwood or Legashi Stronghold in Azshara. Gold focus can suggest the
same farms from level 55 when they apply to your current map.
With a play window set, Auto learns from repeated outdoor looting at covered
solo farm sites. You can keep playing without starting a timer. Each interval
lasts at least two minutes. Quiet intervals count too. Pausing, changing
areas, switching to a group, trading or going more than 45 seconds between
observed loots interrupts the measurement. The last six intervals per material
stay on this character, separate from manual runs. Auto needs at least two
recent, comparable observations per option and a clear advantage before it
promotes a farm. Details explains when automatic observations contributed.
Other activity can affect the recorded changes in bags and money.

For a nearby search area, timed Auto deducts the estimated run to the
marker from the time available for gathering. The card shows the lower
estimate. Details show the run time or, when a hand-in pays more, the
higher farm estimate it beat. Terrain can add time. Without a reliable
approach or with the timer skipped, the rate comparison stays at the site.

Auto compares whole copper after allowing for travel and any flight fare.
As your remaining time shrinks, rounding can change which farms qualify.
Auto checks again when that can happen. A suggested flight still needs a
current offer, and you decide whether to take it.

`/whatnow farm start` measures Felcloth inside the matching named area.
Details keep the change in your purse separate from cloth you still hold.
Leaving the area, changing game mode or opening a character or account
bank interrupts the measurement. Pausing WhatNow ends a manual run and
records it when the closing data is readable. Resume guidance before
starting a new run.

Gold focus can also compare Linen Cloth at Jangolode Mine and Stonesplinter
Valley for Alliance, or The Merchant Coast and Garren's Haunt for Horde.
To compare sources, use `/whatnow farm start` and `/whatnow farm stop` inside
the named areas to record at least two solo visits of one minute or more at
each site. Details show the last seven days of matching observations on a
common ten-minute scale. WhatNow can suggest checking the other source when
its cloth range is higher and its purse range holds up. An explicit travel
limit or a pinned local farm keeps the current guidance. Travel time and
future sale proceeds remain unknown.

At level 60, Auto and Gold can guide Skinning at Fungal Rock in Un'Goro
Crater or Eastwall Tower in Eastern Plaguelands. Carry a Skinning Knife or
Keen Skinning Knife and have Skinning 265 or 280 respectively. Details name
the creatures for the current area. For a learned Cured Rugged Hide stock
goal, open Leatherworking so WhatNow can verify the recipe and identify a
local Rugged Hide shortage.

For a timed goal, use `/whatnow farm start 12 5` at a covered source
while solo. This measures 12 additional carried items over five minutes.
At a Skinning site the default item is Rugged Leather. Add `8171` after
the minutes to measure Rugged Hide. The result shows the net change in your
bags and purse, with any unsold vendor estimate recorded separately.
The measurement also ends at the current play window, when carried bags
and matching stacks are full, or when the purse crosses your configured
coin reserve. Details shows the observed result and the reason for the
review. If the closing read is unavailable, Details keeps the last confirmed
measurement and leaves the target result unconfirmed. When a confirmed run
falls short, WhatNow can keep a ready cash reward
or suggest checking a supported alternative source. Start another run or
use `/whatnow farm clear` to dismiss the review.

With Gold focus, select a covered material in the Auction House sell form.
Details shows the proposed asking price and the current deposit. It flags a
deposit that exceeds your coin after the saved reserve and any unpaid flight.
The sale fee, net proceeds and time to sell remain unknown while you prepare
the listing.

With Gold focus, open an Auction House seller invoice at the mailbox. The
cue can guide collection when the attached coins match the invoice. The
details show the sale amount, house cut and returned deposit. Any cash
available to spend still comes from the current purse.

To compare one sale with your most recent comparable sample of that material,
open the matching seller invoice in Gold and enter
`/whatnow farm settle <item> <minutes> <travel> <repairs> <bought> <lost> <carried>`.
Use the material's item ID and the complete elapsed time in minutes. Use `0`
minutes for a comparison without an hourly rate. Enter the costs in copper.
The four cash costs cover travel, repairs, newly purchased supplies and lost
deposits outside the recorded sample. The last value covers already-owned
supplies used up in the run. Enter a cost once and use `0` when it did not apply.
Details marks the sale-to-sample attribution as manual and shows cash surplus
on collection and economic surplus after the carried supplies. The preview
closes when the invoice changes.

| Command | Purpose |
| --- | --- |
| `/whatnow goal auto\|quests\|unlocks\|dungeons\|reputation\|professions\|gear\|gold` | Choose an optional focus. `unlocks` covers Onyxia and supported dungeon keys. `reputation` includes trade quests and the local Timbermaw routes. |
| `/whatnow key crescent\|clear` | Set or clear a personal Crescent Key goal. |
| `/whatnow raid barrow\|hyjal\|onyxia\|auto` | Prepare for a chosen raid, check the current personal lockout or clear raid focus. |
| `/whatnow pause`, `/whatnow resume on\|off` | Toggle a pause or set login behavior. |
| `/whatnow group ready\|access\|solo` | Confirm group readiness, confirm readiness and access for the displayed locked entrance, or clear the confirmation. A new weekly occurrence, roster, loadout or role calls for new confirmation. |
| `/whatnow role auto\|tank\|healer\|damage` | Set the role you intend to bring. Auto leaves the role open. |
| `/whatnow owner auto\|whatnow\|other` | Choose where navigation belongs. Auto yields to a readable active game waypoint. |
| `/whatnow bind`, `/whatnow hearth save\|auto` | Confirm your bind position while standing at it, or reserve your return to that bind. The bind location is session-scoped. Shamans can use a ready, learned Astral Recall when appropriate. |
| `/whatnow session minutes\|auto` | Set or clear a prospective travel limit. Details identify which travel and activity durations remain unknown. |
| `/whatnow language enUS\|ptBR\|auto` | Save a character's display language or follow the game client. Apply the choice with `/reload`. |
| `/whatnow finish bind\|here\|now\|auto` | Finish at your confirmed bind or current outdoor location, start the chosen return now, or clear it. |
| `/whatnow flightbudget copper\|auto`, `/whatnow reserve copper` | Replace the active flight cap explicitly, or protect liquid cash. Auto starts at 10% of known unreserved cash per finite intent. |
| `/whatnow fare paid\|release` | Check the payment first, then reconcile an uncertain fare after landing or a failed boarding. WhatNow rechecks the current flight and any confirmed payment before applying your choice. A confirmed refusal before departure can release the fare automatically. |
| `/whatnow gearbudget copper\|auto`, `/whatnow compare item` | Set a cap for one equipment purchase or Repair All, or compare an item in your bags. Use an item ID for a single readable variant, or shift-click its link. A two-handed comparison shows the effect of replacing both current hands. |
| `/whatnow rewards` | Open the current quest's comparable equipment rewards and their item tooltips. |
| `/whatnow seek 17713\|clear` | Track the Blackstone Ring from Maraudon or clear the pending request. |
| `/whatnow profession tailoring\|firstaid\|alchemy\|cooking\|auto` | Compare a profession choice with your current skills. `auto` returns to general profession advice or your saved stock goal. |
| `/whatnow trainingbudget copper\|auto` | Set a per-step training cap. Open the relevant trainer for a current quoted cost. `auto` returns to price review. |
| `/whatnow materialbudget copper\|auto` | Set a per-purchase material cap in copper. `auto` uses review-only guidance. |
| `/whatnow craft name-or-ID amount`, `/whatnow keep item amount` | Set a stock goal of 1–10 outputs by English recipe name or spell ID, or protect a quantity of an item type. |
| `/whatnow farm start\|stop` | Measure net stock and purse change. Details show observed wallet movements and a separate vendor estimate when available. Death, leaving the area or taking a flight interrupts the sample. |
| `/whatnow farm start quantity minutes [item ID]`, `/whatnow farm clear` | Measure an optional target for a covered solo farm. Enter an item ID to choose the material when a site supports multiple items. Clear dismisses the current review and preserves recorded samples. |

## Last recorded planner release

Starting with alpha.434, a completed refresh with normal world reads after
setup records one release, client build and pack revision in the existing
per-character save. This replaces the previous value. Nothing is uploaded.
A version on disk can differ from the code in memory. When the client's
version is unavailable or different, `/whatnow diagnose` also shows the
`planner release` built into the running Lua.

For an optional local check after the client saves, use the matching
WhatNow release ZIP and one character's `SavedVariables/WhatNow.lua`.
From the repository root run

```sh
python3 tools/check_planner_release.py "path/to/release.zip" "path/to/SavedVariables/WhatNow.lua"
```

The check reads one file without executing Lua or printing personal data.
A match (exit 0) means the file records that release on a covered build
with that pack. An older release, a restricted session or a rollback may
leave a previous record intact. Missing or unrecognized data gives no
confirmation (exit 1). The record cannot establish the currently active
version, screen layout, or individual class behavior. Keep the save local.

## Build and verify

With a timed weekly and a party in alpha.504, Auto can use past visits to
compare distant wings. **Party ready** confirms the destination. The arrow
guides you to the meeting point when enough time remains. A straight-line
estimate cannot predict detours. You still choose flights and enter the dungeon.

In alpha.503 the small checkbox reports progress automatically. Right-click
the cue and choose **More** for the full unlock checklist. A pickup count
shows how many material types are ready. Once a specific item is targeted,
the count shows how many of that item you have. [Simulated examples](preview/unlock-card.svg).

From the repository root:

```sh
python3 tools/build_addon.py
python3 tests/run_addon.py
```

To verify an existing ZIP, pass its path to `python3 tools/build_addon.py --verify`.

The package contains `WhatNow/Package.json` with its build and data coverage,
provenance and individual file digests. The build prints the whole ZIP's SHA-256.
The replay uses a Lua 5.1 interpreter or Lupa's Lua 5.1 runtime. Neither is
needed by the installed addon.
