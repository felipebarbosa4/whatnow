# Forever 1.60.1 build 71542

Reviewed 2026-12-17 for [#820](https://github.com/felipebarbosa4/whatnow/issues/820).

## Combat and taxi recovery [#1220](https://github.com/felipebarbosa4/whatnow/issues/1220)

With a pinned quest on simulated build 71542, the published alpha.522
retained the task after a restricted combat read but its next timer was
the session deadline, 1,800 seconds away. The fixture supplied no more
game events. Alpha.523 rechecks after one second and restores the action
arrow on a fresh safe observation. The packaged simulation covers combat
and taxi recovery for each class, late flags, changed quest readiness,
duplicate events, retry exhaustion, pause, death and world exit.

These delays are local scheduling choices. No event timing or latency
is inferred for a live client. Verify the displayed task during combat
and a ride, then the updated action or route on recovery in
[QA #11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Neutral armor comparison [#1227](https://github.com/felipebarbosa4/whatnow/issues/1227)

With tied talent points and two synthetic cloaks, the released .519 ZIP
pointed a Hunter at backpack slot 1. The other cloak had three more points
of the compared stat and the same Stamina. The .520 ZIP points to slot 2
and explains the difference. The replay covers all nine classes in Both
and PvE and keeps these items out of PvP Auto. A separate Beast Mastery
case checks Agility in Details, a Stamina tradeoff, an extra field, a proc,
a pin and reversed bag order. No role or talent preference is inferred.
Verify both actual item links, the bag pointer and the change after
equipping on a signed-in character.

## Purchased pattern mail [#484](https://github.com/felipebarbosa4/whatnow/issues/484)

On 2026-12-22 the pinned [inbox code](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L320-L361), [page controls](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L438-L444), [attachment lookup](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.lua#L704-L724) and [attachment button IDs](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_MailFrame/MailFrame.xml#L1263-L1278) were reviewed as interface references. These sources do not establish which controls a Forever client exposes. The pointer needs a visible enabled control, a readable rectangle and the current page, row identity or exact attachment ID as applicable. It moves only the WhatNow arrow. No sender, subject or letter contents are needed.

The .518 synthetic receipt showed the pattern name and a HUD arrow. The .519 replay shows page 2, row 2 and covers both page controls, a reused row, an open buyer attachment in slot five, unavailable controls, combat, changed payment terms and pending mail operations. Movement rechecks just the matched attachment. Delivery to a bag and recipe learning remain separate. Verify control visibility and placement at native scale, actual mail events and bag arrival under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Deciding stat on carried gear [#1232](https://github.com/felipebarbosa4/whatnow/issues/1232)

In the .521 packaged Hunter replay, two bag choices both gained one
Agility. The cue showed that shared gain even though Ranged Attack
Power decided the choice. With no gear role the value was blank.
The .522 cue shows **+5 Ranged Attack Power** against the equipped item
(8 versus 3). The weaker bag item has 5. The same comparison also
covers ring and trinket replacements. A bow case checks listed DPS.
Neutral armor checks cover all nine classes and a mixed comparison
must clear the old value. The comparison changes what the cue
highlights and leaves selection and trip policy unchanged.

Verify the exact slot, tooltip and displayed gain after a bag move,
an equipment change and combat in the live client. These inputs are
synthetic and do not measure character damage.

## Interrupted combat and flight signals [#1220](https://github.com/felipebarbosa4/whatnow/issues/1220)

On the released .520 ZIP, removing the combat signal in a simulated fight
showed **Waiting**. A simulated Hunter's taxi signal returned after two
unreadable updates and showed **In transit** without the previous task.
On the .521 ZIP, the isolated scenario ran with all nine classes. The
objective and location remained visible across both interruptions.
Direction and action arrows stayed hidden. The redacted report kept
readiness unknown. A signal gap before combat kept **Waiting** and
the next confirmed interruption recovered the task. Pause and an
unreadable life state cleared it. The separate booked-flight replay
preserved the destination and unresolved fare through the gap without
assuming a landing. Verify actual event order, the displayed task and the
first new direction in the signed-in client. No extra client reads or
saved task data are required.

## Task continuity in combat and transit [#1220](https://github.com/felipebarbosa4/whatnow/issues/1220)

The reported cue showed **In combat**. Nine simulated 71542 classes on the .517 ZIP kept the prior quest action and destination in the HUD during combat and an untracked taxi ride. Diagnostics still reported protected world reads. A changed quest was reconsidered after combat, the pinned task returned after landing, and the tests checked pause and death separately.

On the published .517 ZIP, nine simulated classes retained **Do quest objectives** when the life-state read also indicated death during a fight or a ride. The .518 ZIP shows **Awaiting revival** in both overlaps. A revival with the other signal still active keeps the task hidden until a safe snapshot. The packaged scenarios also check that manual pause survives, the pin and session start remain unchanged, and no reward is recorded. These overlapping signals are synthetic inputs. Live event ordering remains unverified.

A separate simulated booking switched the underlying plan between selection and takeoff. The cue kept the booked farm or PvP objective, without another boarding instruction. The destination describes the task, with no inferred landing or reward.

Check the visible cue, arrow removal, retained card, controls and replanning on the signed-in client for WN-S01, WN-S02, WN-S04 and WN-T15 under [#11](https://github.com/felipebarbosa4/whatnow/issues/11). The remembered cue is local to this UI load.

## Flight approaches after an unaffordable quote [#1217](https://github.com/felipebarbosa4/whatnow/issues/1217)

In the .515 ZIP with a synthetic 100-copper allowance, a 101-copper quote correctly removed the reservation. Closing the map still sent all nine classes back to the recorded departure.

On the .516 ZIP, synthetic 71542 runs across all nine classes redirected the approach. Two different departure prices remained separate. Reducing funds or raising the reserve withdrew both checks. A new affordable price restored the shorter approach. The Barrens fixture switched from Camp Taurajo to the Crossroads and back. The Auberdine fixture withheld the blocked flight without selecting Everlook. These prices and simulated offers establish no live fare or connection.

For WN-T04 through WN-T06, compare the actual map, spendable funds, selected approach, new offer, payment and landing under [#11](https://github.com/felipebarbosa4/whatnow/issues/11). A closed map never authorizes booking.

## Local rates with Skip timer [#1214](https://github.com/felipebarbosa4/whatnow/issues/1214)

In synthetic 71542 sessions on the published .514 ZIP, all nine classes switched from the stronger local farm to an incidental objective on removing the timer. The comparison depended on time left and could also lack the server clock for sample freshness.

With the .515 ZIP the same sessions retained the stronger rate. Two recent 120-second samples per material yielded a lower bound of 500 copper against an upper bound of 100. The card showed 5s / 2 min. A nearer margin, missing clock, missing comparison, expired sample, group, PvP scope, full bags and unpriced walk all withheld promotion. A nearby payout and a carried upgrade kept priority. These are fixture amounts and locations. A separate check used the packaged Eastwall Tower skinning entries with synthetic ranks and proceeds. Rugged Hide won over Rugged Leather on all nine classes.

On a signed-in character with qualifying history, verify the rate and its explanation, recheck after leaving the site, and confirm the timer stays off. Actual returns, eligibility and rendering remain open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Deferred charges after In Demand [#828](https://github.com/felipebarbosa4/whatnow/issues/828)

The [signed-in .513 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7954390890) showed The Hidden Chamber, an unconfirmed cost and no direction after weekly completion. It did not establish an eligible daily boss or the native quest tag. A .513 package simulation with a dungeon-tagged return suppressed an eligible Blackrock Depths search. The .514 simulation checks the same fee transition across tagged and ordinary quests, timed and open play, a missing alternative, a stale LFG click and recovery after a confirmed zero charge.

On the signed-in client check that a verified daily choice can appear with a pending charge and the completed weekly stays retired. If no boss qualifies, check the reason in Details. Confirm that the actual charge and separate reward still need live evidence. Keep pins, existing travel and spending limits intact.

## Spelunker boss card [#312](https://github.com/felipebarbosa4/whatnow/issues/312)

The reported Archaedas cue named the dungeon credit without explaining the award. The card uses the [verified Spelunker criteria](FOREVER_71346.md#spelunker-challenges) and the current one-point eligibility check. [Blizzard's Legacy overview](https://news.blizzard.com/en-us/article/24307383/get-to-know-the-world-of-warcraft-forever-legacy-system), reviewed 2026-12-22, describes the account perks. Each fraction counts confirmed dungeons. Only the completed challenge can earn the point.

The Uldaman replay covers a 9/17 counter, a matching floor marker and a mismatched encounter. The arrow uses the [same map checks as daily bosses](#daily-boss-inside-the-dungeon-1208). Verify the marker and small-screen layout on the signed-in client. Check credit on the next native criteria update and the separate account award when the full challenge completes. A boss kill alone cannot verify either result.

## Daily boss inside the dungeon [#1208](https://github.com/felipebarbosa4/whatnow/issues/1208)

On 2026-12-22 the packaged .511 simulation lost the agreed Sunken Temple boss at the portal. The .512 replay keeps the approved group in memory and checks the current wing, roster, expiry, reward, currency room and floor again. Missing or ambiguous floor markers give a passive card. A matching defeat stops directions. A clear flag, a lootable coin and receipt are separate observations.

Reviewed the pinned client [map queries](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua#L59-L85), [pin fields](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua#L372-L378), [native map provider](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_SharedMapDataProviders/EncounterJournalDataProvider.lua#L34-L40) and [encounter event](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L38-L49). The [provider reads the journal instance](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_SharedMapDataProviders/EncounterJournalDataProvider.lua#L95-L97). The additional dungeon encounter and instance IDs follow the [documented return order](https://warcraft.wiki.gg/wiki/API_EJ_GetEncounterInfo). A client that omits these values supplies no usable direction. No journal selection change, localized name comparison or fixed boss coordinate is involved.

In the signed-in client, check whether the supported dungeon supplies a unique matching marker without opening the journal. Compare its floor, bearing and arrival against the native map. Switch floors, pause, wipe and complete the boss. Observe any lag between defeat, the character flag and actual currency loot. Check the separate live cases in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Daily party travel [#1201](https://github.com/felipebarbosa4/whatnow/issues/1201)

The packaged .510 replay on a simulated Hunter lost a confirmed Sunken Temple approach after combat, taxi and world transfer. An ordinary zone change kept the arrow. Check that the arrow disappears during an interruption and returns after a fresh position and a matching roster. Repeat with a roster change, daily reset or recorded boss. The first requires new consent. Neither reset nor receipt should reuse the old selection. Confirm that a reload discards the agreement. Check actual landing, orientation and party membership separately on the signed-in client.

## Daily dungeon handoff [#1143](https://github.com/felipebarbosa4/whatnow/issues/1143) · [#1201](https://github.com/felipebarbosa4/whatnow/issues/1201)

After In Demand, verify the compact card against the current currency, boss and dungeon. Check a narrow screen and right-click for the reason. Inspect a matching posted dungeon and a separate unrelated search. Confirm the arrow moves from Join or Browse LFG to Party ready after the matching post and an outdoor party. Confirm only after agreement. Check the actual entrance arrow, roster change, stale button and reset. Record actual loot separately in #11. The [preview](../preview/daily-card.svg) uses a sample balance and placeholder art.

## Optional play time [#1202](https://github.com/felipebarbosa4/whatnow/issues/1202)

At a safe login choose **Skip timer**. Check that the prompt closes, the cue updates and Details has no countdown. Reload and check that the choice stays quiet. Start 30 minutes, log out early and skip directly on return. Repeat at expiry and with `/whatnow session skip` on a taxi. Check that guidance resumes on landing, saved progress survives and the next login offers time again. Where two free turn-ins improve the same worn item, compare the displayed gains, arrow and actual rewards. Record signed-in results separately under #11.

## After the weekly [#1198](https://github.com/felipebarbosa4/whatnow/issues/1198)

A packaged alpha.507 Hunter replay returned **Weekly flagged complete**.
This was an idle message that replaced the explanation for a missing task.
The weekly had no effect on the separate personal boss flags.

Alpha.508 matches named bosses and instance maps against the existing
[Forever flag associations](https://github.com/ATTWoWAddon/AllTheThings/blob/c12d641/.contrib/.db/forever/expansion%20features/undermine%20trader.lua)
and [daily evidence](FOREVER_71346.md#equipment-from-pix-xizzix). It makes a search proposal
only for an idle, solo outdoor character with a clear personal flag, wallet
room and Group Finder access. A live same-second daily reset read can support
a search when the mode is unavailable. It grants no saved occurrence or
timing history. Five minutes is the minimum window reserved for looking
for a group. Group formation and completion are never guaranteed.

Prefer the shortest fitting measured approach and visit, then a comparable
nearby entrance, then stable catalog order. Discard known overruns. Check
the dungeon, daily boundary and native listing again on click. The player
retains control of the draft, role, post and group. The existing weekly,
loot, currency and gear receipts remain independent.

The focused synthetic 71542 scenario passed with all nine class inputs.
It exercises the Blackrock Depths selection, a change to Sunken Temple
before clicking, missing mode, a near reset, inaccessible Group Finder,
unknown personal eligibility, capped currency, an existing draft and the
return to Pix when the weekly flag clears. In the signed-in client check
the boss, button, selection and actual loot separately in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Local bag directions [#1196](https://github.com/felipebarbosa4/whatnow/issues/1196)

The alpha.506 archive lacked a bag location in the synthetic Hunter book
case. Alpha.507 shows the bag and slot for a confirmed carried action.
This covers class and fishing books, quest gifts, learnable patterns,
the ready Salt Shaker and a single matching gear upgrade. The selected
action stays subject to its own eligibility checks. The inventory search
is bounded and cached. Only the selected slot is read again while tracking.

UI source review on 2026-12-21 covered
[71346](https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua),
[71427](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua)
and [71542](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua#L2316-L2325).
The [load conditions](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Blizzard_UIPanels_Game.toc#L118-L124)
and [Camelot overrides](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/ContainerFrame.lua#L1-L10)
leave actual helper availability in Forever unverified. Use
`ContainerFrameUtil_GetItemButtonAndContainer` only when present. Match the
visible container, button, slot, unlocked item and link. Position the addon
arrow using scaled screen coordinates without changing the inventory UI.

The packaged class matrix exercises missing helpers, scaled and reused
buttons, hidden bags, unsafe rectangles, locks, variant changes, moves,
pause and combat. In a signed-in client verify that a visible slot is
clickable, its arrow follows a move and closing the bag restores the card
arrow. Check the fallback with alternate bags and after reload. Record
results separately in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Dungeon unlock readiness [#1193](https://github.com/felipebarbosa4/whatnow/issues/1193)

The public alpha.505 ZIP reproduced three requests for manual checks in
synthetic Auto. The Seal of Ascension test confirmed the group before the
final gemstone count became unreadable. The Scholomance tests used the
Alliance and Horde paths with 14 of 15 fragments, then 15 of 15.

Alpha.506 separates a known shortage, an unavailable count and a wait for
quest readiness. The Seal scenario keeps an explicit pin, then releases it.
An unrelated nearby delivery should take over without losing the accepted
quest. A valid turn-in marker 150 synthetic yards away should restore the
arrow when the count recovers. Losing a gem must withdraw it. The second
stage can still offer the carried gift. Neither reaching the marker nor
having every material awards the key.

The signed-in check under [#11](https://github.com/felipebarbosa4/whatnow/issues/11)
needs real bag updates, readiness, direction, successful quest turn-in
and separate confirmation of the access item.

## Class book directions [#1190](https://github.com/felipebarbosa4/whatnow/issues/1190)

The [class matrix](RELEASE_COVERAGE.md) reproduced an unpinned **Check library access**
cue on alpha.504 across all nine classes. A book icon could keep a blocked hand-in
in Auto even when the key was absent.

For alpha.505, start with an accepted matching book. Hide the key count, restore
a zero count, add a local cash delivery, then remove it. Auto should take the local
reward when available and preserve the book quest. Gear focus still offers manual
review. Restore the key, vary the carried book, readiness and required money, and
move from 500 to 155 synthetic yards with a timed session. Only the closer approach
should show the North arrow. In the correct wing, add and remove the floor marker.
The matching recipient can still offer the hand-in. Only the receipt advances it.

These are synthetic checks. Live waypoint rendering, party access, inventory and
quest events still need evidence under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Distant weekly timing [#1185](https://github.com/felipebarbosa4/whatnow/issues/1185)

Replayed a synthetic party missing two Dire Maul drops at 310 yards from the
gate with 539 seconds until reset. The session had 600 seconds left. At five
yards per second, the direct approach adds 62 seconds to each wing's longest
matching visit plus the 120-second margin.

| Wing | Visit | Total with approach and margin | Result |
| --- | ---: | ---: | --- |
| North | 540 s | 722 s | Exclude |
| West | 300 s | 482 s | Propose a meeting |

Alpha.503 proposed North and displayed no direction after confirmation.
Alpha.504 should guide the agreed party to the main gate for West. At two
yards per second West would need 575 seconds. Withdraw the direction, resume
at the faster pace and retain the choice as the player moves within 250 yards.
Test a mismatched projection and a separate shore without assuming zero travel.
No simulated movement establishes live speed, route quality, entry or receipt.
Signed-in checks remain in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Compact unlock cues [#1182](https://github.com/felipebarbosa4/whatnow/issues/1182)

Reviewed 2026-12-21 for pack `forever-71542.160`. The
[Forever guide](https://www.method.gg/wow-forever/how-to-get-the-seal-of-ascension-for-upper-blackrock-spire-in-wow-forever)
and [quest 4742](https://db.icy-veins.com/wow-forever/quests/4742) inform the
Scarshield Infiltrator and Vaelan captions and the three gem sources. Compare
the stage against carried quantities. One material type counts as ready when its
quantity is met. An unreadable total has no aggregate checkbox. The captions
add no eligibility, map points, timing evidence or automatic completion. The
builder checks the existing timing inputs against pack .159 and its predecessors.

Replay the pickup with an unconfirmed offer, accept, prepare a group and change
the carried gems. Check a single source, the collapsed view, **More**, unknown
counts and the final reward separately. The [preview](../preview/unlock-card.svg)
uses simulated icons and fonts. Confirm wrapping, pointing, interaction and
visibility at actual game scale on a signed-in client.

## Floating approach labels [#1151](https://github.com/felipebarbosa4/whatnow/issues/1151)

In a synthetic approach to Alexandra Constantine, Doras or Gryfe, the alpha.492 ZIP displayed only distance below the arrow. The new fixture expects the master and the intended connection. At 125 yards and 7.5 yards per second the estimate rounds up to 0:17. A restricted speed removes the clock. A mismatched node removes the NPC name. No fare or receipt arises from these labels.

For a weekly approach, withdrawing the Stonard landing replaces the Gringer instruction with the outdoor meeting target and **Meet outside**. From Auberdine south pier the arrow identifies Menethil Harbor as the first stop on the simulated passenger route. The next quest stays internal. Test actual fonts, clock changes, edge clamping, drag, nameplate handoff and available flights on a signed-in character. The [browser example](../preview/README.md) is simulated.

## Ready upgrade card [#1149](https://github.com/felipebarbosa4/whatnow/issues/1149)

On December 21 the public alpha.491 ZIP chose the stronger cape in a simulated tie with a measured farm. Across all nine class profiles the selected item appeared with an empty source and value. For the Hunter fixture the equipped cape gives 3 Ranged Attack Power, the winning cape 8 and the other offer 5. The card should show +5 for the selected cape and an estimated 20-second run. The other offer and the farm have no bearing on the displayed stat delta.

Check the actual card at a distance and after moving. Compare the green gain with the equipped item, inspect the tooltip and verify arrival clears the running time. Confirm each hand-in and the item receipt separately. Native wrapping, speed, positioning, item evidence and receipt handling still need signed-in observation.

## Material guidance [#1146](https://github.com/felipebarbosa4/whatnow/issues/1146)

On December 21 the public alpha.490 replay identified Rugged Leather and Eastwall Tower but left the target line empty. The existing catalog names the mob. The Forever community observations for [Noxious Plaguebats](https://wowfah.com/npc/noxious-plaguebat-8601) and [Un'Goro Thunderers](https://wowfah.com/npc/ungoro-thunderer-6516) list both Rugged Leather and Rugged Hide from Skinning. These records establish possible materials only. The card does not use online prices, drop rates or spawn coordinates.

Compare a local measured choice with a ready payout and a carried upgrade. Check that an increased fare removes the losing flight estimate, that a free return shows the actual comparison window and that the wallet stays unchanged. For a batch, verify the shortage through a reserve change and the handoff from gathering to crafting. Record native rendering, travel and receipt observations separately in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Weekly navigation after joining a party [#1140](https://github.com/felipebarbosa4/whatnow/issues/1140)

On December 21, a simulation against published alpha.488 with a scheduler-classified Titan Relics row lost its Sunken Temple arrow on grouping. Inside, even a matching floor pin left only “Weekly in log”. This extends the outdoor report in [#1137](https://github.com/felipebarbosa4/whatnow/issues/1137) with a synthetic case.

The pinned [quest API](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) allows an absent next waypoint. Check the [player map and position](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) on the same floor, the instance, the wing and which items remain. A quest pin cannot prove the boss's exact location. Keep the recovered direction separate from consent to a timed run and from reward credit.

Repeat with all four variants, including two unfinished Dire Maul wings, a mismatched listing and a floor change. Check that the old arrow disappears on the drop. Outside, require a ready and complete weekly, all three items, zero confirmed cost and no conflicting marker for the recovered trip to Pix. Verify live map availability, movement, drops and turn-in separately under [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Delayed login [#1131](https://github.com/felipebarbosa4/whatnow/issues/1131)

The build's [world entry flags](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SystemDocumentation.lua) distinguish login from UI reload. The [level event](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua) identifies the affected unit. Neither establishes when a particular character's level becomes readable.

On December 21 the packaged replay started a 30-minute window, logged out after ten minutes, advanced the clock two hours and withheld the player level until after world entry. Public alpha.485 offered more time with zero remaining. Alpha.486 offered the original 20 minutes. The regression covers all nine classes distributed over the three supported builds. It also reloads the pending choice, waits before continuing and checks a nine-second reload during the active window. Verify login and reload timing separately in a real client.

## Weekly login and Group Finder

### Button placement [#1173](https://github.com/felipebarbosa4/whatnow/issues/1173)

Reviewed December 21. The cue uses [clamp insets](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L1135) to reserve the [lower edge](https://warcraft.wiki.gg/wiki/API_Frame_SetClampRectInsets). The explicit diagnostic compares [frame bounds](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L183) using [effective scale](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleFrameAPIDocumentation.lua#L361) and [visibility](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/SimpleScriptRegionAPIDocumentation.lua#L555). No placement report is saved or uploaded.

In game, Shift-drag the cue to the lower edge. Check both 0.8 and 1.6 scale, display resizing and the wider party button. Verify the button and pointer are reachable beside a long objective, including after reload. Confirm that the control disappears when unavailable and that the preferred scale returns when space allows. Check the mapped and local arrow cases separately. Synthetic geometry alone cannot pass WN-S11.

### Weekly objectives and listing access

### Accepted weekly with status but no direction [#1137](https://github.com/felipebarbosa4/whatnow/issues/1137)

The [alpha.487 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7922516901) showed [Titan Relics](https://guide.wow4ever.se/uppdrag/96088), a visible log and `dungeon source=status`. Replays with scheduler frequency, daily frequency, a task flag or a positive failure each reproduced the same message. The report does not distinguish those cases. The pinned [frequency enum](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1417-L1428) includes ResetByScheduler. [QuestInfo](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1478-L1496) identifies a task separately. Neither field alone proves the boss, the current reset or completion.

Test each active variant with readable objective counts, a drop and native selection. Keep calendar identity and weekly completion separate. With a reported failure or unresolved drops for a differently classified quest, verify the local pointer and **Open LFG**. It only shows the [native listing tab](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua#L107-L118) on click. Do not change a draft, select an activity, search or post in this mode. Change the mode between display and click and check that the stale click is ignored. Native opening and the player's exact remaining items need live confirmation.

### The weekly row itself is missing [#1136](https://github.com/felipebarbosa4/whatnow/issues/1136)

On December 21, a packaged replay on alpha.487 reported two quests but exposed only an unrelated unpriced hand-in by index. Auto lost the direction and shortcut even with one active In Demand ID and readable item objectives. Restoring the row brought back the Upper Blackrock Spire approach. This reproduces a missing cue in simulation. It does not establish how the player's client populated the log.

Build 71542 exposes [membership](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L782-L794), [objective rows](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L451-L465), [completion and failure](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L695-L736) and [turn-in readiness](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1113-L1126) by quest ID. The [indexed view](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L181-L207) can be checked separately from the [quest count](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L286-L295). For this path require a single active variant, readable negative completion and failure, no positive ready flag, a valid weekly clock and matched item names and counts. Do not use the alternate path for an explicitly hidden or rejected weekly row.

Exercise each variant with the row absent, a first drop, a click, stale membership, missing objectives, an imminent reset, completion, deferral and a restored row. Expect the exact next wing, an outdoor bearing and only missing activities in the selection. Check that the log remains partial and no acceptance, reward or booking is created. The redacted field `weekly pickup=direct` identifies the ID lookup. Check the real log, actual arrow and posting separately.

### One visible weekly in a partial log [#1119](https://github.com/felipebarbosa4/whatnow/issues/1119)

The build reports [log counts](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L286-L295) and [active membership by ID](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L782-L794) separately. Only use a partial view for weekly directions and LFG when a visible variant is active and the other three return false. This does not establish pickup availability, reset, progress, or completion.

On December 21, public alpha.485 lost the Upper Blackrock Spire arrow and Join LFG when the simulated total exceeded the visible count by one, frequency was absent and another hand-in lacked a readable price. Restoring frequency brought back the button alone. Test all four variants with a partial log, a drop, an unreadable competing ID, a second active ID and a stale click. Confirm the real log, direction and selected activities separately. The screenshot did not establish which field was missing.

### Another reward is selected [#1128](https://github.com/felipebarbosa4/whatnow/issues/1128)

On December 21, a simulated ready hand-in on public alpha.484 kept its action arrow but lost the weekly shortcut when the weekly readiness field or objective rows were withheld. Alpha.485 replay checks the independent cue at the NPC and on approach, recovered inventory totals, contradictory counts, stale searches and a last outstanding item. Check the actual selection and arrow in game after a log or bag change.

Review the pinned native [listing](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua) and [browser](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua) methods separately from player posting. This change reuses the existing click handlers.

### Several missing drops [#1122](https://github.com/felipebarbosa4/whatnow/issues/1122)

On December 21, simulated positions near Blackmaw Hold or The Shaper's Terrace with all three Titan Relics missing sent alpha.482 toward a boat for Sunken Temple. Near Stratholme with three missing drops, the earlier cue chose Scholomance. The [Titan Relics](https://guide.wow4ever.se/uppdrag/96088) and [other weekly objectives](https://guide.wow4ever.se/uppdrag/96087) identify the drops. Cross-check the zones for [Blackmaw Hold](https://wowbocho.com/forever/dungeon/blackmaw-hold/?ui=en), [The Shaper's Terrace](https://wowbocho.com/forever/dungeon/shapers-terrace/) and [Stratholme](https://wowbocho.com/forever/dungeon/strat-main/). The ordering is an Auto decision.

Alpha.483 replay checks the named local destination, visible arrow and LFG, projected distances, a restricted post, shared entrances, a short reset, stale clicks, roster changes and confirmed progress. In game, verify the bearing from a real zone, the matching LFG activities and the agreed wing after a zone change. Arrival alone grants no credit.

### Active quest with no direction

The December 21 report showed Weekly in log without a direction or dungeon. The [alpha.481 planner marker](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7917649392) is separate from the capture. In simulation the .481 ZIP produced this cue beside an unrelated unreadable hand-in when the frequency, objective rows or readiness field was omitted independently. The report does not identify which one applied. [#1119](https://github.com/felipebarbosa4/whatnow/issues/1119)

Reviewed December 21. The pinned client documents [optional frequency and objective rows](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1489-L1521) and [item counts including the bank](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L425-L441). The listed drops and bosses for [Blackrock](https://guide.wow4ever.se/uppdrag/96075), [Dire Maul](https://guide.wow4ever.se/uppdrag/96076), [Plaguelands](https://guide.wow4ever.se/uppdrag/96087) and [Titan Relics](https://guide.wow4ever.se/uppdrag/96088) have separate catalog identities. Text and item names can differ. Never match by row order. Verify the actual remaining boss, outdoor direction, clicked native filters and item changes on a live character.

### Group Finder after acceptance

On the alpha.480 ZIP a simulated visible weekly showed three outstanding dungeons. Removing only the mode API changed the cue to Check dungeon time and hid the button and local arrow. Restoring the API brought both back. The signed-in alpha.479 report did not establish this condition. [#1116](https://github.com/felipebarbosa4/whatnow/issues/1116)

Reviewed December 21. The pinned UI mirror documents [game mode](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/GameRulesDocumentation.lua#L43-L48), [weekly clocks](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua#L102-L126), [optional frequency](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1489) and [premade group access](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGInfoDocumentation.lua#L63-L68) separately. Check mode-free behavior with explicit frequency, cold item names and a stable reset. Remove the countdown or frequency and verify the shortcut disappears. Deny native access or supply a disjoint post and verify a passive explanation. Restore access and check the arrow, matching selection, search and party meeting point. Live posting still requires the player's role and Post.

### Pickup recovery and indoor directions

The [signed-in alpha.479 Hunter](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7901998215) was idle in Auto with an unreadable charge. The public ZIP reproduced the symptom with an unrelated hand-in and missing game mode or map projection in separate simulations. Neither establishes the live cause. A party change inside Dire Maul West also left Confirm group without its button. [#1113](https://github.com/felipebarbosa4/whatnow/issues/1113) · [#1112](https://github.com/felipebarbosa4/whatnow/issues/1112)

Reviewed December 20. The [map API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L359-L424) provides a world conversion, a child map rectangle and the player position. The [quest API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L228-L293) distinguishes a quest waypoint, log capacity and the quest count. A marker establishes a direction on the verified floor only. The [charge API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L563-L584) provides no basis for assuming a free hand-in when the price is unreadable.

Verify the route at login and after changing zones. Check log space, the actual offer, solo listing, group change inside the correct wing, floor transitions, receipt and the return to Pix in game.

### Weekly party handoff

The public alpha.477 ZIP lost direction in a simulated timed Dire Maul group at Pix. Alpha.478 covers the boat departure, the far shore, a learned flight path, missing projection, a conflicting journal, both time limits and all twelve objectives across the four weekly variants. The approach stays on the deferred status. Check the actual crossing, taxi pane and outdoor meetings in the client. [#1105](https://github.com/felipebarbosa4/whatnow/issues/1105)

On public alpha.478 a synthetic ready weekly had no arrow from Feralas, Ratchet or Ironforge. Alpha.479 exercises all four variants, group exit, reload, pier arrival, matching and conflicting native markers, the reset boundary and progress before the receipt. In game, verify the last objective, leaving the instance, the return to Pix and the actual reward. [#1109](https://github.com/felipebarbosa4/whatnow/issues/1109)

Pack `forever-71542.159` adds two display locations reviewed December 20. [Blizzard](https://news.blizzard.com/en-us/article/24301455/explore-the-new-dungeons-of-world-of-warcraft-forever) places Blackmaw Hold in Azshara. [WoWBocho](https://wowbocho.com/forever/dungeon/blackmaw-hold/?ui=en) and the [Blackmaw guide](https://mmonster.co/wow-forever/guides/dungeons/blackmaw-hold) agree on the outdoor meeting stone at approximately 39.6, 34.0. For Sunken Temple the [outer ruin](https://mmonster.co/wow-forever/guides/dungeons/sunken-temple) at about 70.2, 52.3 is distinct from the [listed portal](https://thewowdb.com/wow-forever/guides/entrances/sunken-temple/). Accounts differ on the stone. Use only the ruin for meeting in the Pool of Tears. No portal or summoning capability is inferred.

Other sites reuse the reviewed public approaches for Dire Maul and Stratholme, the common Spire entrance, the outdoor Blackrock Mountain and Scholomance approaches and the Shaper's Terrace landmark. An unambiguous native entrance retains its existing priority. The two new sites are excluded when reconstructing the previous timing inputs. The previous ZIP and intermediate encounter digests must match.

The alpha.476 ZIP showed **Party ready** without a bearing after both confirmations in a simulated timed party 190 yards from the Dire Maul gate. The alpha.477 regression uses a synthetic 5 yd/s run speed, checks the 38-second estimate, session cutoff and weekly reset limit, walks to the gate and verifies that no completion was recorded. Confirm direction, distance and arrival with an actual party in game. [#1102](https://github.com/felipebarbosa4/whatnow/issues/1102)

In the December 20 alpha.475 candidate replay, joining a party after posting replaced the shortcut with **Check dungeon time** or **Prepare dungeon**. The regression exercises the outdoor confirmation with a synthetic Dire Maul party. It checks separate readiness and gate access, changed objective and group size at click, a roster update, raid, combat, expiry, weekly rollover, departure and return to solo LFG. A timed visit with unknown duration remains deferred. An untimed visit can use the reviewed entrance. Verify the button, party agreement and actual approach in game. [#1099](https://github.com/felipebarbosa4/whatnow/issues/1099)

### Active weekly listing

On December 20 a synthetic solo Hunter in public alpha.474 posted two outstanding dungeons. The timed cue returned to **Check dungeon time** without an arrow. The untimed cue returned to **Prepare dungeon**. [#1097](https://github.com/felipebarbosa4/whatnow/issues/1097)

The [entry API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua) exposes activity IDs and listing changes. Read only those IDs from the active entry. The [parent frame](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua) uses tab 2 for browsing. The [browser](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Browse.lua) starts a search when setting selected activities. Only invoke that method on click, with a visible panel and a fresh nonempty filter. An empty filter could search the entire category.

Replay covers a partial match, completed and ambiguous wings, stale clicks, blocked opening, rejected filters, lost access, party formation, reload and cancellation. Verify active IDs, displayed groups and posting restrictions in game. [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

Reviewed December 21 for [#1170](https://github.com/felipebarbosa4/whatnow/issues/1170). [Tab 1](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua#L99-L110) opens the listing. [OnShow](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua#L132-L149) reloads the active entry, so the shortcut must preserve hidden edits. Verify a live post after the last matching drop, with an unrelated dungeon still listed. Confirm the remaining meeting direction and the visible editor on click. Check that WhatNow does not change activities, search or post.

### Reopening a listing

On December 20, a packaged alpha.473 replay left a hidden draft closed and kept the shortcut visible with access denied. The [parent panel](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua) can close independently of its selected tab. Check [effective visibility](https://warcraft.wiki.gg/wiki/API%3AScriptRegion_IsShown) and the [premade group permission](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGInfoDocumentation.lua). Recheck on [availability changes](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/LFGListInfoDocumentation.lua).

The regression simulates a hidden parent, denied and restored access, failed opening, changed access during opening, an unmatched default and a refused selection. Verify closing and reopening the actual draft, the selected wings and player posting in game. [#1094](https://github.com/felipebarbosa4/whatnow/issues/1094)

### Pickup and dungeon selection

Reviewed December 20 for [#1086](https://github.com/felipebarbosa4/whatnow/issues/1086). Use the catalog's existing giver, ferry, flight graph and four In Demand variants. The [map interface](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua) accepts an override UI map for world projection. Only calculate a bearing on a common map. Terrain, flight availability and quest availability require separate evidence.

The [Camelot loader](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_LFGUtil/Camelot/LFGUtil.lua) selects the Vanilla style. Its [first tab](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_ParentFrame.lua) opens a listing. [Dungeons](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Mainline/LFGVanilla_Constants.lua) use category 2. The [listing UI](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_GroupFinder_VanillaStyle/Blizzard_LFGVanilla_Listing.lua) builds filtered activities and maintains selection, roles and post eligibility. Match available names and compatible map evidence, never pass a dungeon listing ID as an activity ID. Leave restricted creation, role choice and posting to the game. No automatic queue or invitation.

Synthetic checks cover remote and local pickup, a paid week, all four objective sets, stale progress, duplicate wings, an existing draft, combat and an active listing. In game, verify the first bearing, actual offer, role controls, highlighted wings and native submission without blocked actions. [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### Uncached weekly objectives

Reviewed December 20 for [#1089](https://github.com/felipebarbosa4/whatnow/issues/1089). The [quest objective structure](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) provides text, type, completion and counts. It lacks a direct item ID. Match each row by the item's localized name, independently of row order. The [item API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua) provides cache state, a request by ID and the item data result event. Mark the request before calling the client, then re-read the objectives on refresh. The result event alone cannot establish item credit.

A synthetic replay of public alpha.471 with two missing names made no explicit load requests. Once both became available, the cue asked for a dungeon time beside the listing button. The updated replay exercises a failed result, partial availability, conflicting counts, current and deferred preparation, session expiry, another delivery and all four variants. Live cache behavior, arrow placement and native role confirmation still need [signed-in evidence](https://github.com/felipebarbosa4/whatnow/issues/11).

### Weekly pickup flight recovery

On December 20 a replay of public alpha.471 from Theramore opened a timed flight map with a Ratchet offer and no confirmed travel duration. The cue changed from the flight master to an unavailable route, then pointed to the same master again on close. The alpha.472 candidate also reproduced this with insufficient allowance. [#1091](https://github.com/felipebarbosa4/whatnow/issues/1091)

The updated replay covers Theramore to Ratchet and Stonard to Booty Bay. It verifies a fresh common-frame bearing on refusal, withdrawal on lost projection, movement, changes to session and fare limits, a new live offer and no charge for an unbooked flight. The temporary refusal belongs to the observed flight map. It grants no unlock, receipt or fare estimate. Verify map opening, actual payment and landing in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Startup failure

Alpha.385 reported **Unsupported client** with `build=outside coverage` and pack
`forever-71427.155`. The active wowf installation record and running Forever
executable both identify 1.60.1.71542. The diagnostic itself omits the rejected
build. Replaying the published archive against that build reproduces the refusal.
The compatibility check stops before character reads, which explains the unknown
level and class.

## Scope

The [71542 UI export compared with 71427](https://github.com/Gethe/wow-ui-source/commit/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5)
changes the version marker, language dropdown callback handling and Camelot
store subscription handling. WhatNow uses neither handler. The diff contains
no generated API documentation changes. [Blizzard's December 16 hotfixes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-december-16-2026)
include class and encounter adjustments. This review covers startup compatibility
only. Existing catalog sources retain their recorded scope. No new DB2 review
or gameplay measurements are implied.

Alpha.386 pack `forever-71542.156` accepts 71346, 71427 and 71542 under the
existing Forever project, version and interface 16001 checks. An observed
recurring quest can keep its accepted identity across these patches within
the same reset window. Duration estimates remain specific to the client build.

## Verification

The packaged replay exercises all nine class tokens, pins, completion receipts,
remaining time, flight spending, reset rollover and refusal of a different
project, interface or unlisted build. The 34-objective benchmark uses synthetic
data.

## Signed-in recovery

On December 17 the [redacted report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7827505199)
confirmed a level-60 Hunter on 71542 with alpha.386 and pack
`forever-71542.156`. Auto was active for both scopes with no pin. World
reads were enabled. The log, play window and position were readable and
automatic language selection followed enUS.

The selected quest had a point outside the named diagnostic categories and
no bearing. The map waypoint was clear. The report does not identify the
action or establish why no bearing was available. Route quality, reward,
duration and preservation of a particular saved session remain unverified.

## Combat and later guidance

On December 18, a level-60 Hunter on alpha.397 in Auto and Both with
automatic enUS and no pin reported [combat](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7838017462).
The play window was readable. Quest coverage, position, cash and Hearthstone
were unknown. The [later diagnostic](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7838024983)
showed enabled world reads, readable data in those fields and a mapped
non-quest task. Both reports used pack `forever-71542.156`.

The two snapshots cannot identify the first step after combat, the exact
activity, a manual pause, route quality, a hand-in or its reward.
[Issue #855](https://github.com/felipebarbosa4/whatnow/issues/855) tracks
the new diagnostic categories and their live check.

## Eastwall Tower

On December 18 the [signed-in Hunter report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7845317740)
confirmed alpha.400 with pack `forever-71542.156`, Auto, both content types,
automatic enUS and no pin. At level 60 the cue showed Find rugged leather at
Eastwall Tower, 755 yd away. Details named Noxious Plaguebats and asked the
player to measure their haul. The report confirms a mapped Gold action.
It does not establish a return, session length, arrival or competing options.

The public alpha.400 ZIP reproduced the detour on a synthetic map with
an open window and a 30-minute window. [#863](https://github.com/felipebarbosa4/whatnow/issues/863)
tracks the comparison with nearby work and explicit Gold.

## Optional QuestieDB destinations

Reviewed December 18 for [#865](https://github.com/felipebarbosa4/whatnow/issues/865),
following [#738](https://github.com/felipebarbosa4/whatnow/issues/738).
The installed Forever QuestieDB 1.1.15 declares [contract 6](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/docs/api.md).
The [quest schema](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/questMeta.lua)
lists finishers and objectives. It cannot establish a live coin charge.
The [Forever area map](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/support/Forever/Zones/areaIdToUiMapId.lua)
uses AreaIDs and UiMapIDs. WhatNow reads the numeric entry without executing
support text. It skips override aliases and requires matching native area and
zone labels. It uses Forever percentages directly.

The signed-in Dwarven Justice screenshot showed Hand-in pending with
7 min 49 sec left. A separate offline Lua 5.1 replay loaded the installed
provider with simulated game APIs and a CBOR decoder. Quest 3371 returned
NPC 8417, Dying Archaeologist, at 41.14, 25.56 in area 51. The displayed
Searing Gorge location agrees with [Zephras](https://zephras.com/forever/enUS/quest/3371/)
and [recorded hand-ins](https://widsith.app/forever/quest/3371-dwarven-justice).
The advisory stop appeared without spending or reserving coin. A nearby
synthetic player received a direction after a simulated zero charge.
Actual client loading, pathing inside the mine and receipt remain open.

Static reads are keyed by quest ID and phase, expire after 30 seconds and
are bounded to 96 entries. QuestieDB keeps its own data and corrections.
WhatNow reads the enabled provider locally. It does not bundle a database,
build a title index or query a website in play. Repeated names cannot select
a different quest. A unique NPC, object or source for a required item can
supply a stop. An active objective also needs a matching unfinished native
objective. Multiple spawns can supply a name and zone without a precise arrow.
The local direction fallback needs a single unphased point, no known patrol,
no conflicting native waypoint and a usable same-zone approach. Normal
benefit, budget, readiness and timing checks still apply.

### Remaining objectives in alpha.403

For [#865](https://github.com/felipebarbosa4/whatnow/issues/865), the
December 18 replay used the same installed Forever provider and simulated
English client. The [objective groups](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/questMeta.lua)
and [item sources](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/itemMeta.lua)
for quest 5245 resolved four different items with the same object name.
The public alpha.402 showed Check quest log before and after a simulated
collection with Quests selected. In the same setup, alpha.403 showed
Second Relic Fragment and then Fourth Relic Fragment. In 30-minute Auto
the untouched quest was skipped. The last nearby fragment qualified
after three confirmed collections. Moving out of range removed the cue.

The cache holds static identities and sources only. Names and types must
match the current log one to one, with consistent counts and completion flags.
The adapter supports up to 16 creature, object or item objectives per quest.
Without a native point, the nearest usable source on the same map can guide
a qualifying quest. With a native point, Details can identify one matching
stop within arrival range. The native point stays in control. A mixed-target
replay covers an item and a creature. Live naming, collection, actual paths
and hand-in remain to be checked.

## Open hand-in charge

Reviewed December 18 for [#828](https://github.com/felipebarbosa4/whatnow/issues/828).
The [quest log API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L563-L576)
uses a quest ID. The [Forever UI manifest](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Blizzard_UIPanels_Game.toc#L81-L91)
loads the quest frame. The [progress panel](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L220-L244)
reads GetQuestMoneyToGet for required coin. Its [Continue button](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.xml#L91-L110)
opens the next stage. The [reward handler](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L144-L165)
is separate.

Alpha.403 stayed on Hand-in pending with an unreadable log charge in a
simulated ready solo interaction, even with a visible enabled Continue and
a readable progress price. Alpha.404 can use that price during the matching
ordinary hand-in in Auto or Quests. A contradictory log charge blocks the
step. The panel must have an unambiguous quest ID, consistent item terms,
no required currency and an enabled Continue button. A price read here
cannot authorize a remote trip. The payment still has to fit after reserves.
The addon never presses Continue or chooses a reward.

Packaged replay covers a free hand-in, paid delivery, protected cash,
hidden and missing items, combined item and cash reservations, changed
and conflicting observations, panel closure and a separate reward event.
This is an independent reproduction of the missing charge. The earlier
Dwarven Justice screenshot does not show the progress panel. Verify the
real panel, its current price, closure and reward in game.

## Auto quest value and local travel

The [signed-in alpha.403 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7847077831) showed a listed hand-in in Auto with 29 min 26 sec left, no direction and an unknown charge. That time was the remaining play window. [#872](https://github.com/felipebarbosa4/whatnow/issues/872) covers every quest ID.

Reviewed December 18. The [Forever entry for quest 3371](https://zephras.com/forever/enUS/quest/3371/) lists 100 Ironforge reputation and Release Them. Neither establishes a gear upgrade or an affordable trip. The [QuestieDB fields](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/questMeta.lua) supply listed gains and follow-ups by ID. Check the [current faction](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ReputationInfoDocumentation.lua#L46) before showing a gain. A chain link does not confirm eligibility.

With installed Forever QuestieDB 1.1.15 and simulated client reads the alpha.403 package reproduced the location cue. Alpha.405 kept the blocked stop in Details, with the listed benefit and an explanation of the unknown travel time. A local free hand-in 101.4 yards away with a simulated [run speed](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L329) of seven yards per second showed a bearing and about 15 seconds. This direct estimate excludes terrain and quest work. Verify the live route, time, actual reward and alternative task in game.

## Multi-item quest guidance

For [#875](https://github.com/felipebarbosa4/whatnow/issues/875), a simulated Hunter observed the four native item links for quest 5245 with the installed Forever QuestieDB 1.1.15. On alpha.405, Auto selected the second fragment while Details also reported progress on the first. After collection Auto selected the fourth fragment and the progress line still named the first.

In the alpha.406 replay, the item cue followed the second fragment and then the fourth. The selected objective supplies one progress line. A conflicting item ID or creature objective cannot borrow another required item as evidence. Verify this after a real interaction, a change of target and a reward.

## Coin return across local runs

For [#878](https://github.com/felipebarbosa4/whatnow/issues/878), the public alpha.406 ZIP chose the earlier quest key paying 300 copper for an 80-second direct run. A second ready delivery offered 600 copper for a 20-second run. Both were free and the synthetic Hunter had 30 minutes. Alpha.407 chose the second, kept it when the first rose to 2400 copper and switched at 2401 copper. Replay covered nine class tokens, absent or conflicting evidence, prior flight spending, a pin and the moment the longer leg stopped fitting. No live travel time or reward was observed.

The comparison reuses the [running speed](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L329) and existing [reward checks](../plan/PRODUCT_PLAN.md#4-first-use-and-login-routine). Use two real ready solo quests with distinct local waypoints to check the arrow, Details and the first confirmed hand-in. Check that the next recommendation reflects the new position.

## Delayed Hearthstone cooldown

Reviewed the pinned Forever 71542 UI export online on December 18 for [#881](https://github.com/felipebarbosa4/whatnow/issues/881). The generated interfaces identify [the player cast](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4652-L4661), [cooldown start and duration](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L409-L423), [the bag cooldown update](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L634), [the bind name](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/PlayerScriptDocumentation.lua#L253) and [the current subzone](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ZoneScriptDocumentation.lua#L41). These are interface references only. No source code was imported. The three-second limit is a planner choice. Actual event order remains unverified.

With a simulated player cast and a cooldown visible one second after landing, public alpha.407 lost the return point and showed Check route later. Alpha.408 kept the original location, recorded a single 16-second sample and offered Use Hearthstone after readiness returned. An independent timer replay confirmed a delayed read at the three-second boundary. Movement, a changed point, stale or later cooldown, a new spell and another world transition rejected the observation. The optional diagnostic reports a fixed hearth trip category without a bind name, cast ID or coordinates. A real return and interrupted cast still need signed-in verification in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Native markers with multiple possible sources

Reviewed December 18 for [#884](https://github.com/felipebarbosa4/whatnow/issues/884).
The provider groups possible [NPC](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/npcMeta.lua)
and [object](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/objectMeta.lua)
positions by area. WhatNow compares up to 128 stationary, unphased positions
per resolved objective with the game's current marker, using the existing
30-yard arrival radius. Several positions can match the same objective.
Two matching objectives prevent a selection. No multi-position record can
supply a new waypoint or establish a reward, spawn or completion.

With simulated objectives and a live API fixture at 0.309 on a 1,000-yard
map, the public alpha.408 ZIP showed Go to destination and a 16-second run.
The alpha.409 replay named Green shard, showed 0/1 and kept the marker and
run time. Moving the marker changed the item. Completing that objective,
removing the marker or introducing conflicting, phased, invalid or excessive
positions removed the match. In-game target changes and actual pathing
still need a signed-in check.

An additional offline replay used the installed QuestieDB 1.1.15 with
simulated player positions, counts and markers. It identified Plaguebat
(86 positions) and distinguished Plaguehound Runt from Plaguehound in
a three-target objective. [#887](https://github.com/felipebarbosa4/whatnow/issues/887)
covers the exact counted name match. Duplicate labels and inconsistent
quantities suppress it.

## Multiple direct sources for a quest item

Reviewed December 18 for [#889](https://github.com/felipebarbosa4/whatnow/issues/889).
The [QuestieDB item schema](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/itemMeta.lua)
separates direct NPC and object drops from containers. [Carrion Grubbage](https://zephras.com/forever/enUS/quest/5544/)
requires 15 Slabs of Carrion Worm Meat. In the installed Forever database
1.1.15, item 13853 listed three NPCs. Two had positions in Eastern Plaguelands.
The other record supplied no location.

With the installed provider, simulated markers and 3/15 progress, the
public alpha.409 ZIP showed only the zone and a travel cue. Alpha.410
identified the item at both markers. Details followed Carrion Grub and
Carrion Devourer and preserved the respective 40 and 58 second direct run
estimates. These timings depend on the simulated map size, position and
speed. A third marker away from the listed sources identified neither.

The adapter checks up to eight direct sources for an item. Multiple sources
require a live marker and cannot supply a route. A match only describes
a possible source. If two sources of the same item coincide, Details keeps
the count without naming either. If different objectives match, the game
marker stays in control without an item inference. The live client check
still needs a real marker change and an inventory update.

## Combined returns at one quest waypoint

For [#892](https://github.com/felipebarbosa4/whatnow/issues/892) the offline replay
used a synthetic 1,000-yard map, 5 yards per second, 30 minutes and three
ordinary ready free quests. Two at 100 yards paid 700 and 350 copper.
One at 400 yards changed from 2,000 to 4,500 copper. Alpha.410 retained
the shorter trip at both prices. Alpha.411 compared 1,050 over 20 seconds
(52.5 copper per running second) with 2,000 then 4,500 over 80 seconds
(25 then 56.25). It switched on the higher return and switched back when
the reward dropped. Details kept the individual amount distinct from the
stop total. These are synthetic travel estimates, excluding terrain and
interaction time.

The packaged fixture also compares two shared destinations, changes
a waypoint, hides a reward, pins a quest and verifies separate credit at
arrival. Each of the nine class fixtures favors a stronger combined stop
over the single delivery that would beat either individual reward.
Check actual movement, time and quest receipts in the signed-in client.

## Idle Auto with an unknown position

The [signed-in alpha.411 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7852845324)
confirmed build 71542, pack forever-71542.156, a level-60 Hunter, automatic
enUS, both content scopes, no pin and world reads enabled. Auto showed
quest charge status, with readable cash and an unknown position. The report
does not identify the quest, a specific fee, an instance or a map failure.

The build export for [player map position](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L411-L424)
allows a missing vector. [Required money](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L563-L575)
takes a quest ID. Retain that ID and the existing live charge checks.
An unknown or conflicting value cannot authorize a free delivery.

For [#895](https://github.com/felipebarbosa4/whatnow/issues/895), a synthetic
30-minute session on the published alpha.411 ZIP stayed idle when coordinates
and a free charge became readable without a game event. The only scheduled
check was at 1,800 seconds. A second fixture stayed on Check route with a
free alternative and no position. Alpha.412 recovered the first delivery
as the position and charge arrived separately, and found the second route
while the other charge remained unknown. The retry times are product choices.
Recheck in game after zoning. Keep signed-in recovery and actual credit open.

## Recovering across outdoor maps

For [#898](https://github.com/felipebarbosa4/whatnow/issues/898), a simulated
map change on the public alpha.412 ZIP left a free delivery on Waiting for
position. The next timer was 1,792 seconds away. Restoring coordinates a
second later yielded no bearing. In the alpha.413 fixture the new map gets
a bounded retry window. The arrow returns at the first retry when coordinates
are available, even with an unrelated unconfirmed charge. Duplicate events,
an unreadable map, returning to an exhausted map and a price delay alone
cannot renew the wait. The record is temporary and clears when the wait ends.

The [client API mirror](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L46-L59)
allows a missing player map. The adapter still requires a valid outdoor
map and [position](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L411-L426)
to give a bearing. The fixture timing is synthetic. Signed-in recovery
after a map change is still open in #11.

## Gear rewards at separate local stops

For [#1125](https://github.com/felipebarbosa4/whatnow/issues/1125), two synthetic
25-second walks each paid 465 copper. A flight paid 500 copper before a 48
copper fare. Public alpha.483 kept the same quest after the two cape rewards
switched places. Alpha.484 followed the stronger cape in the nine class
profiles. The Hunter example shows +5 versus +2 ranged attack power.
Replay also covers three competing upgrades, a stamina trade-off, a shared
payment, movement, an active farm comparison, a pin and separate receipts.
In game, verify the actual item links, role, fare, movement and reward event.

For [#901](https://github.com/felipebarbosa4/whatnow/issues/901), a synthetic
Hunter with 30 minutes on the public alpha.413 ZIP saw a cape with +2
Ranged Attack Power 80 seconds away. A second free delivery offered +5
with the same Stamina gain and a 20-second run. Alpha.414 selected the
second and displayed both gains and both estimates in Details. It uses
the current map scale and [run speed](https://raw.githubusercontent.com/Gethe/wow-ui-source/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L329)
for a direct estimate. Terrain, dialogue and actual travel remain unmeasured.

The packaged fixture exercises nine class profiles and tests a reversed
log, changed item stats, a pin, insufficient time, missing money or speed,
staged talents, bag space, effects, another group member, shared stops,
other rewards, trade-offs and separate receipts. The comparison requires
a strict role improvement with no extra running time, fee or lost reward
money. Verify the two live item comparisons, movement and actual reward
in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Reconsidering an ordinary walk

For [#904](https://github.com/felipebarbosa4/whatnow/issues/904), the
published alpha.414 ZIP kept an 80-second walk with no listed reward
after a second delivery appeared 20 seconds away. In two synthetic
30-minute sessions the alternative offered either a stronger cape or
six silver. Alpha.415 switched to the verified role gain or coin and
kept the comparison visible in Details on the next refresh.

The replay exercises nine class profiles. It preserves the original
choice for a pin, a known follow-up, a shared stop, a longer walk,
unreadable reward or fee, insufficient bag room, item effects, staged
talents and group play. It checks the separate receipt and compares a
third payout within the running time limit. Estimates use direct
distance and run speed. A real trip, receipt and actual elapsed time
remain open in [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Session expiry in a raid

The [alpha.415 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7858817180) confirms an expired window in Auto on a level-60 Hunter. The instance explained the unavailable outdoor position. The client reported a personal raid save and readable encounters. A separate read-only observation showed a single Session time elapsed cue in Hyjal Summit with the prompt closed. Its earlier opening and dismissal are unknown.

In a simulated raid the public alpha.415 package showed the generic expiry explanation. The alpha.416 regression checks the actionable cue, optional personal progress, stale encounter removal, dismissal, a 30-minute extension and return to the prior outdoor task. Actual extension and encounter display still need signed-in coverage under [#907](https://github.com/felipebarbosa4/whatnow/issues/907).

## Comparing equipment plus coin with coin alone

In a synthetic 30-minute Hunter session, public alpha.416 kept a free 80-second walk for six silver after a second quest offered seven silver and a cape with five more ranged attack power only 20 seconds away. The alpha.417 replay selects the cape, shows both payouts and estimates in Details and removes the comparison when the payout falls below six silver. Estimates cover running only. No market price is assumed for the cape.

The replay checks all nine class profiles and distinguishes a higher-paying third stop, shared stops, incomplete evidence and separate quest receipts. The live comparison, actual run and reward are still open under [#910](https://github.com/felipebarbosa4/whatnow/issues/910).

## Comparing a ready payout with a measured farm

In the synthetic local case, public alpha.417 recommended Felcloth with a 120-second vendor range of five to six silver even though a free one-gold delivery was an estimated 20 seconds away. Alpha.418 preferred the delivery. Equal money alone left the farm first. A verified role gain broke the tie in the nine class fixtures.

A five-minute synthetic farm trip used the 100-second flight minimum and the high sample rate of 70 copper per 300 seconds. Rounding the upper estimate up gave 47 copper before the flight. Quotes of 10, zero and 12 copper left 37, 47 and 35 copper. A separate 140-second Hearthstone trip left 38 copper. The tests check that choosing a walk reserves no fare. No client observation or auction sale is implied. Check the actual reward, travel and result under [#913](https://github.com/felipebarbosa4/whatnow/issues/913).

The first full run exposed [#915](https://github.com/felipebarbosa4/whatnow/issues/915). A retained quest with no destination could make an unbooked farm flight disappear on a money refresh. The regression keeps the checkpoint, checks the offer after refresh, then restores a better ready hand-in. Releasing the proposal leaves the ledger identity, allowance and recorded spending intact.

## Shared rewards and farm returns

Public alpha.418 chose a two-minute Felcloth estimate of up to six silver over two free rewards worth 350 and 400 copper together, 20 estimated running seconds away. It also chose the farm over 950 copper and a role gain there. With only the 700 copper reward left, it chose the delivery.

The alpha.419 synthetic replay checks the combined 750 copper, the faster return against a separate 1,000 copper stop, a third reward, changed fees and withheld reward data. A verified upgrade breaks a 600 copper tie in nine class profiles. A separate receipt advances only its own quest. Check the actual distance, item, money and follow-up under [#917](https://github.com/felipebarbosa4/whatnow/issues/917) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Group visits in Auto, alpha.420

Public alpha.419 left no samples after three simulated 1,000-second Scholomance visits without a selected route. The same fixture in the alpha.420 candidate recorded each visit once per covered encounter, including separate 836-second and 676-second returns. A later selected set objective with a ready group stayed out of an 18-minute window and fit 30 minutes. The fixture checks all nine classes, separate Dire Maul wings, duplicate notifications, wipes, partial encounters, clock drift, group changes, unreadable or nonzero entry progress, mismatched gates, pause, PvP-only and a manual gold goal.

On 2026-12-18 we reviewed the pinned [instance and listing fields](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L100-L125), [encounter events](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L35-L61) and [entrance lookup](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterJournalDocumentation.lua#L24-L39). The pack supplies existing identities. The declarations do not establish which fields or events a signed-in visit delivers. Check those observations and the later time decision under [#921](https://github.com/felipebarbosa4/whatnow/issues/921) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Local payout comparison with listed turn-ins, alpha.421

On December 18 we rechecked the [QuestieDB consumer contract](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/docs/api.md), [finisher field](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/questMeta.lua) and [client objective query](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L451). The provider supplies only the listed stop in this comparison. Readiness, charges, counts, reward components and the receipt come from the client.

In a simulated 71542 session, alpha.420 chose 300 copper at 80 seconds over 600 at 20 seconds when only the closer point came from the provider. Alpha.421 chose the higher rate across all nine class fixtures. The replay also exercises changed payments, native precedence, two listed points, ambiguous or distant spawns, same-point exclusion, charges, item and currency rewards, incomplete counts, a pin, a group, speed restrictions and separate credit.

A second offline replay used installed Forever QuestieDB 1.1.15 for quest 5211. It returned Carlin Redpath in Eastern Plaguelands. With synthetic game inputs the listed stop paid 600 copper at 21 seconds. Alpha.420 kept it when a competing native stop paid 4,000 copper. Alpha.421 picked the listed stop against 300 copper and the native stop against 4,000. These are test inputs. Confirm the route, reward and receipt in game under [#924](https://github.com/felipebarbosa4/whatnow/issues/924) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11). The [outdoor idle observation](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7860732927) lacks enough detail to attribute its cause.

## Verified gear at listed turn-ins, alpha.422

On December 19, 2026, an offline replay used the same [QuestieDB finisher field](https://github.com/Questie/QuestieDB/blob/8495a119bb78f3eddcffe5d4557794247396566b/src/meta/questMeta.lua) and [client quest log contract](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua) as the coin comparison. The installed Forever QuestieDB 1.1.15 supplied Carlin Redpath for quest 5211. The position, completion, money and cape were simulated. Public alpha.421 kept the native 600 copper walk. Alpha.422 selected the listed 700 copper delivery with a verified gain of five ranged attack power over the equipped cape.

In the nine-class replay, a 20-second walk for an upgrade and 700 copper displaced an 80-second walk for 600. Checks cover fixed items, single choices, free bag space, saved gear, effects, charges, ambiguous locations, other currencies, same-slot comparisons, a confirmed zero payment and separate receipts. Running times exclude terrain and interaction. Confirm the real reward, destination and receipt under [#927](https://github.com/felipebarbosa4/whatnow/issues/927) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Continuous movement during idle Auto, alpha.423

On December 19, 2026, public alpha.422 kept the idle cue while approaching both a native objective pin and an eligible QuestieDB turn-in on the same map. Both became actionable after the simulated stop event. Alpha.423 rechecked on entry and withdrew local guidance on exit without requiring a stop. The replay uses the existing [player position query](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/MapDocumentation.lua#L411). Twelve out-of-range samples retained the same plan. Checks cover 251 and 250 yards, unavailable coordinates, another map, changed cost, taxi, pause, stop and leaving the world.

An offline run used installed Forever QuestieDB 1.1.15 for quest 3371. It returned Dying Archaeologist in Searing Gorge. With a simulated free hand-in and movement from outside the radius to about 99 yards away, alpha.423 displayed **Reach turn-in** with a bearing while moving. No movement or hand-in was performed in the live client. The [outdoor observation](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7861438210) does not establish the cause of that idle cue. Confirm a live approach under [#930](https://github.com/felipebarbosa4/whatnow/issues/930) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Gear and coin at a shared waypoint, alpha.424

On December 19, 2026, a timed solo replay on simulated 71542 gave two native points two ready deliveries each. Public alpha.423 picked 700 copper in 80 seconds and reported only 100 copper at the nearer stop. The second quest there offered 650 more copper and a role upgrade. Alpha.424 counted the walk once, selected the item first and showed 750 copper in 20 seconds against 700 in 80. The nine class fixtures used synthetic equipment, payouts, positions and movement speed. No new game records were added.

The replay also checks equal payments, a one-copper shortfall, nearby but distinct points, unavailable room, an item effect, uncertainty, group play, a pin, reordered quests, more than two deliveries, a competing third point and separate receipts. The independent listed upgrade still qualified offline with QuestieDB 1.1.15 supplying the destination for quest 5211. Verify actual rewards, running estimates, role gain and each receipt under [#933](https://github.com/felipebarbosa4/whatnow/issues/933) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Competing equipment at shared stops

On December 19, 2026, the published alpha.424 ZIP retained a +2 role gain with 600 plus 100 copper and an 80-second run. The alpha.425 candidate selected +5 with 550 plus 200 copper and a 20-second run. These are synthetic cape rewards, coordinates and speeds. The same choice held across nine class fixtures and reversed journal order. Details distinguished the current quest payout from the combined amount.

The focused ZIP checks also covered a third upgrade, an identical item, two items at one waypoint, a one-copper disadvantage, a tie in payouts, an independent coin stop, an active pin, missing evidence, a longer run, group play, an item effect, insufficient space and separate hand-in events. Verify actual role stats, each amount, running estimates and separate receipts under [#936](https://github.com/felipebarbosa4/whatnow/issues/936) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

## Five-player Blackfathom Deeps timing

Pack `forever-71542.157` adds a single encounter to the timing inputs.
The compiler removes this addition when comparing the previous pack's timing digest.
The client still checks build, faction, mode, party, role and entrance for each estimate.

Reviewed December 19 against 1.60.1 builds 71346, 71427 and 71542. Each extract has the same relevant rows. [DungeonEncounter](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71542) has three Aku'mai rows on map 48. Difficulty 1 corresponds to 2910. Exclude 2767 on 201 and 2891 on 198. [MapDifficulty](https://wago.tools/db2/MapDifficulty/csv?build=1.60.1.71542) row 16 is the only map 48 row for five players and content tuning 5237. Both other map rows allow ten. [LFGDungeons](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71542) listing 9 uses 5237 but leaves the map and difficulty fields zero. A listing or a difficulty name alone is insufficient. [Difficulty](https://wago.tools/db2/Difficulty/csv?build=1.60.1.71542) calls all three Normal. Require actual party, instance, listing and difficulty corroboration. [Native instance fields](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/InstanceDocumentation.lua#L103) make the listing optional. [Both encounter events](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L40) include difficulty.

The [review record](https://github.com/felipebarbosa4/whatnow/issues/938#issuecomment-7862164520) covers the December 19 extracts. The 71542 DungeonEncounter and MapDifficulty CSV files had SHA-256 digests `0be29d09354dfe7d8ea2985bea49e2d9566c321ad1538fc6a3fad2e3c1b287d1` and `67f5ce283a81942cef51872e70167149d262f23009f511645eb5c11f15ab3e03`. The corresponding rows matched 71346 and 71427.

With simulated entrances for both factions on build 71542, alpha.425 identified map 48 but saved no Aku'mai time. Alpha.426 used three complete 600-second visits for a later estimate. Missing or incorrect listing, a different map, mismatched events and other difficulties could not qualify. The simulated gate is not a published coordinate. Confirm the real listing, events and same-group return under [#938](https://github.com/felipebarbosa4/whatnow/issues/938) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11). Scarlet Commander Mograine still lacks a unique encounter match.

## Cathedral timing and compatible measurements

On December 19, 2026, the 71346, 71427 and 71542 extracts agreed on the relevant identities. [DungeonEncounter](https://wago.tools/db2/DungeonEncounter/csv?build=1.60.1.71542) names High Inquisitor Whitemane for encounter 450 on map 189. Its difficulty field is zero. [MapDifficulty](https://wago.tools/db2/MapDifficulty/csv?build=1.60.1.71542) gives the five-player row difficulty 1 and tuning 5247. [LFGDungeons](https://wago.tools/db2/LFGDungeons/csv?build=1.60.1.71542) associates the same tuning with listing 17. This listing covers several wings. The existing kill criterion is [Mograine 3976](https://db.icy-veins.com/wow-forever/npcs/3976). [Whitemane 3977](https://db.icy-veins.com/wow-forever/npcs/3977) revives him during the [Cathedral fight](https://www.icy-veins.com/wow-forever/scarlet-monastery-cathedral-guide).

Require [encounter start and success](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/EncounterInfoDocumentation.lua#L40). Observe Whitemane alive, attackable and [in combat](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L614), then observe Mograine in the same state and match his later [death event](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L4226). Unit identity may be restricted. The observation holds the GUID only until the fight resolves or the attempt ends. A timer cannot award a kill, loot or achievement.

Pack `forever-71542.158` matched the directed and ordinary group lookups for all 33 Legacy objectives per faction in simulated 71542. The public alpha.426 package missed Cathedral. Six approaches used fixed points and 27 used synthetic journal positions. The Cathedral fixture also passed on simulated 71346 and 71427. Replayed both receipt orders, early falls, unrelated events, hidden identity, wrong wing evidence, wipe, changed exit listing and an estimate from three full visits. Check which native events and unit observations are actually available during the encounter in [#942](https://github.com/felipebarbosa4/whatnow/issues/942) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

The compiler reconstructed pack .157 by removing the paired encounter, then .156 by removing the scoped Aku'mai addition. It checks each timing digest and compares the earlier declaration to the previous archive. The .425 and .426 ZIPs both used three .156 samples averaging 50 seconds. The first .427 candidate ignored them. With the reviewed history the same estimate survives on .427 and the original tags remain unchanged. This does not extend sample freshness or transfer observations between builds. [#943](https://github.com/felipebarbosa4/whatnow/issues/943)

### December 19 · Timed party at a shared entrance

In a synthetic 15-minute session on 71542, public alpha.427 had no Auto task and chose a 37 min 10 sec Graveyard visit under the dungeon focus. The alpha.428 candidate chose the Library in both modes. Three simulated gate returns averaged 8 min 20 sec. The longest plus two minutes required 10 min 30 sec. At that exact remaining time the proposal disappeared. Covered the choice on all nine classes, movement, group agreement, changing the roster, incompatible samples and solo dismissal. Verify a real journal gate, observed timings, cue and credit separately under [#946](https://github.com/felipebarbosa4/whatnow/issues/946) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

### December 19 · Tied upgrades against farming

With two distinct synthetic stops worth six silver each in a 20-second run and a six-silver upper farm estimate over two minutes, public alpha.428 chose the same quest ID even after swapping the capes. The alpha.429 candidate followed the stronger piece across both quest orders and reward assignments in the nine class fixtures. For Hunter, Details compared +5 and +2 ranged attack power. Checked full shared payouts, a third competing upgrade, changed stats, charges, a separate stop with better coin, and independent receipts. These are simulated amounts and timings. Verify the live choice, destinations and receipts separately in [#949](https://github.com/felipebarbosa4/whatnow/issues/949) and [#11](https://github.com/felipebarbosa4/whatnow/issues/11).

### December 19 · Quest observations in one report

Public alpha.429 could report the current pause after a reward but could not identify the first plan that followed it. In simulated 71346, 71427 and 71542 the candidate preserved the first quest selection through a later pause. Tested coalesced events, duplicates, distinct occurrences, combat, missing location and completion evidence, manual records, eviction, reload and redaction. For WN-Q03, observe a live acceptance, approach, completion and hand-in and compare the first plan with a later diagnostic. Never infer an unobserved stage from the report. [#952](https://github.com/felipebarbosa4/whatnow/issues/952) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Reconsidering excluded farms

With five minutes left in simulated 71427, public alpha.430 scheduled the next comparison in 36 seconds for a low yield and 35 seconds for a slow Hearthstone trip. In both cases, an unrelated event after one second already made the free return preferable. On the candidate the timer alone switched at one second. The isolated test also passed on simulated 71346 and 71542. Covered weak, zero and missing proceeds, a slow flight, a slow ground approach, release of the fare reservation and a stale timer after the map closed. Signed-in validation still needs real timings and offers. [#955](https://github.com/felipebarbosa4/whatnow/issues/955) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Competing upgrades during a coin run

Public alpha.431 initially replaced a 5 silver, 80 second delivery with a Hunter cape granting +2 ranged attack power and 6 silver in 40 seconds. Another log event with unchanged rewards switched to +5 and 7 silver in 20 seconds. The candidate chose the latter immediately on simulated 71542. Exercised all nine class profiles, swapped items, a third gear alternative, competing coin totals, cost uncertainty, protected choices, bag space, effects and separate receipts. Confirm native reward stats, both routes and the actual receipt in game. [#958](https://github.com/felipebarbosa4/whatnow/issues/958) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Carried gear after a quest reward

In simulated 71542, public alpha.432 suggested a +2 ranged attack power cape after reviewing a +5 cape in the bags. At the nearby hand-in it put the weaker item first. The candidate compared both against the worn cape and showed a single review. Tested all nine class profiles with both event orders represented, distinct receipts, item removal and equip, unrelated payments, a stronger quest reward, other stat losses, effects, capacity, a protected set, a pin and an open interaction. Observe native bag and reward events separately in game. [#961](https://github.com/felipebarbosa4/whatnow/issues/961) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Historical planner release

Alpha.433 and the candidate used the same pack in simulated 71542. With no readable metadata only the candidate identified its executing release. Verified the marker across nine class profiles with 71346, 71427 and 71542 represented. Covered first use, below cap, incompatible state, combat, taxi, unsupported builds, a failed render, stale metadata, a restricted rollback and recovery. The local checker rejected mismatched, nested, duplicate and truncated data and an older archive without recording support. Native confirmation requires a matching client save after the new release runs. [#964](https://github.com/felipebarbosa4/whatnow/issues/964) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Comparing stops within an ordinary walk

With a free 100-second walk in the simulated log, public alpha.434 kept a Hunter cape with +2 ranged attack power and 6 silver in 40 seconds. Removing that walk restored the better choice. The candidate selected +5 and a combined 7 silver 50 copper in 20 seconds immediately. This uses synthetic items, distances and rewards. Isolated tests covered nine class profiles, a coin lead, reordered observations, an out-of-range payout, cost, uncertainty, effects, capacity, pinning and separate progress. Confirm the actual items, runs and receipts in game. [#967](https://github.com/felipebarbosa4/whatnow/issues/967) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Farm rates and eligibility over time

In a synthetic five-minute session public alpha.435 rounded 10,384 copper over ten minutes up by one during normalization. The candidate preserves 5,192 over five minutes. An 80-second return leaving 7,788 copper in estimated value now meets the exact 50% threshold. With different observations, the previous timer waited 300 seconds even though a refresh after 12 seconds favored the return. The candidate rechecked at 12 seconds. Covered a local alternative, a capped sample, taxi closure, fare reservation and release. These examples use synthetic vendor estimates. Check the actual fare, timer, trip and outcome separately in game. [#970](https://github.com/felipebarbosa4/whatnow/issues/970) · [#971](https://github.com/felipebarbosa4/whatnow/issues/971) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Selected recipe equipment preview

The exported [recipe output function](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUIDocumentation.lua#L646-L660)
and [optional item ID and link](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/TradeSkillUITypesDocumentation.lua#L260-L267)
inform the guarded read. Confirm both against the current schematic.
This reference alone cannot verify availability or the finished item on Forever.

Public alpha.436 returned **No verified task** for a synthetic Hunter
with a ready, learned cape. The isolated alpha.437 package showed the cape,
five additional ranged attack power, two additional stamina, two units of
test silk worth 14 copper to a vendor and eight seconds including the
buffer. All nine simulated profiles passed. The preview expired with
seven seconds remaining. Inconsistent outputs, insufficient materials,
protected items and weaker stats withheld it. The normal Stock request
remained separate. Check real window changes, output links, material
counts, stat differences and post-craft ownership in game.
[#974](https://github.com/felipebarbosa4/whatnow/issues/974) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · One listed reward versus a shared game waypoint

In a simulated 30-minute session the public alpha.437 ZIP kept a cape
with +2 ranged attack power and a second delivery at the same point.
The estimated run was 80 seconds. A +5 cape at a distinct listed point
needed 20 seconds. Both stops paid 750 copper in total. Supplying the
second position through the game restored the comparison on alpha.437.

The isolated alpha.438 ZIP chose the stronger upgrade in both directions
across nine simulated class profiles. The shared point alone counted
two payments. Replays covered journal order, a one-copper trade-off,
changed gear evidence, ambiguous and overlapping locations, pinning
and separate receipts.

An offline replay loaded installed QuestieDB for Forever 1.1.15 with
quest 5211 and simulated character and reward data. The provider supplied
Carlin Redpath in Eastern Plaguelands. Alpha.437 kept the 80-second
destination. Alpha.438 selected the listed 21-second run and withdrew
the comparison when the competing total rose to 751 copper. The items,
payouts, player position and running times are fixture inputs or estimates.
Confirm the actual NPC, route, rewards and receipts in the client.
[#977](https://github.com/felipebarbosa4/whatnow/issues/977) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Local quest travel during movement

In the published alpha.438 package, a simulated level-60 Hunter had one
minute remaining and a listed turn-in inside the local search radius.
A direct run at three yards per second fell from 68 to 34 seconds during
movement. The idle cue persisted until a separate quest event. After that
event the arrow stayed up when the run grew back to 68 seconds.

The isolated alpha.439 package changed the cue in both directions without
a stop or log event. Twelve samples outside the time limit and ten inside
kept their respective plans. Two native destinations shared one speed
read on an unchanged sample. Moving away from one made the other the
only eligible hand-in. The simulation also covered the exact remaining
time boundary, expiry, unreadable speed and clock, changed fee, taxi,
map mismatch, pause, stale callback, pin and independent progress.
These distances, speed and time are synthetic. Check actual movement,
navigation and hand-in events on the supported client.
[#980](https://github.com/felipebarbosa4/whatnow/issues/980) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Open flight map evidence

In a synthetic replay, alpha.439 discarded the quest purpose when a known
stop disappeared from the list. Alpha.440 retained the ready hand-in and
distinguished all seven map and spending outcomes. A fare of 101 exceeded
the simulated allowance of 100. Returning to 40 restored the reservation
without a debit. A different origin, duplicate records, a special offer and
a conflicting landing map withheld the specific explanation. Closing the
map cleared the diagnostic. WN-T04, WN-T05 and WN-T06 still need live
observations of the lists and actual fares.
[#983](https://github.com/felipebarbosa4/whatnow/issues/983) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Quest gold during movement

In a synthetic three-stop test, alpha.440 kept a 600 copper hand-in
after its direct run grew to 44 seconds. A log update revealed a
300 copper hand-in only 17 seconds away. Alpha.441 selected that
originally third-ranked stop during movement and switched back on
the return. Opening Details after a shorter move showed 25 seconds
instead of the initial 16. The replay also covers a listed location,
a shared stop, a new fee, a tie, an unreadable speed, a pin, a cancelled
ticker and twelve stable samples with one speed read each. Verify
real travel, quest payouts and separate receipts in the client.
[#986](https://github.com/felipebarbosa4/whatnow/issues/986) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Moving gear comparison

Public alpha.441 retained the original coin hand-in after movement made
the upgrade run shorter. A simulated log event changed the result.
Alpha.442 selected the upgrade from movement alone. All nine simulated
classes accepted equal 25-second runs and a 700 copper upgrade stop
against a 600 copper hand-in. Returning to the previous position removed
the earlier comparison. A separate one-minute scenario reconsidered
a previously overlong run. Tested a listed destination, a shared stop,
independent receipts, the same worn slot, a fee, a pin, missing speed,
lower pay, bag space, stable samples and a cancelled callback. Native
travel, item eligibility and rewards remain unverified.
[#989](https://github.com/felipebarbosa4/whatnow/issues/989) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Measured farm period during movement

In the public alpha.442 package a synthetic 118-second run grew to
120 seconds in a 30-minute session. The measured farm comparison covered
120 seconds. The cue stayed on the delivery until a log event, then stayed
on the farm when the player moved back. Alpha.443 reconsidered both changes
during movement. The replay covers a new payout, unavailable speed, pin,
cancellation and stable samples. Nine class profiles compared tied upgrades
and a shared reward. A separate flight case reserved and released a
10 copper quote without booking or spending. Verify actual earnings,
travel, fare and receipts in the client.
[#992](https://github.com/felipebarbosa4/whatnow/issues/992) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Hand-ins that come within reach

The published alpha.443 ZIP kept a 6 silver delivery in a simulated
80-second window after a 36 silver run shortened to 77 seconds. A log
update switched the cue. An empty walk also hid a newly shorter reward
until an update. Alpha.444 changes the destination during movement.
The packaged replay covers the strict session boundary, unchanged
samples, an unreadable speed, a new fee and a pin. A separate case
allows equal time against an empty walk and then compares a shared
35 silver stop with a 6 silver stop. No movement grants quest credit.
Verify the actual runs, rewards and receipts on a signed-in character.
[#995](https://github.com/felipebarbosa4/whatnow/issues/995) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Local battleground comparisons before joining

In a simulated 30-minute session on the published alpha.444 ZIP, PvP
and mixed Auto led to Arathi Basin first even though all three recent
totals exceeded the window. Alpha.445 chose Warsong Gulch under both
list orders. The measured mean in the fixture was 19 min 40 sec.
The 24-minute maximum, two-minute margin and 43-second estimated approach
give a 26 min 43 sec allowance. These are synthetic observations.

The replay covers all nine profiles, freshness through arrival, a changed
offer, rank and mark goals, holiday priority, unavailable speed, paid travel,
pinning, strict fit and opening the local queue. The timer changes guidance
without joining a queue. The [Forever PvP overview](https://news.blizzard.com/en-us/article/24303316/how-pvp-progression-in-world-of-warcraft-forever-works)
distinguishes Honor from rank progress and describes holiday bonuses.
The time margin and tie order are planner choices. Verify real offers,
walking time, bonus, waiting and completion on a signed-in character.
[#998](https://github.com/felipebarbosa4/whatnow/issues/998) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Battlemaster comparisons while moving

In the public alpha.445 ZIP, a simulated 1,603-second visit grew to
1,607 seconds and then fit again with 1,604 seconds left. Guidance
waited for a stop. A separate comparison stayed on Aethalas after
Keras Wolfheart became closer until the next battlefield update.

Alpha.446 recovered during movement. Packaged replay covered equality,
a four-second shortfall, both crossing directions, unavailable speed,
a changed live offer, interruption by taxi and the local queue handoff.
Twenty stable samples kept one plan and used one speed read apiece.
No queue enrollment occurred. The approaches, waiting time and actual
matches still require signed-in verification.
[#1001](https://github.com/felipebarbosa4/whatnow/issues/1001) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Timed approaches to agreed dungeons

With a simulated group and three 1,000-second Scholomance visits, the
public alpha.446 package showed **Check dungeon time** 137 yards from
the entrance despite a 30-minute window. Alpha.447 showed **Reach
Scholomance** and the direction to the door. At seven yards per second
the estimate was 20 seconds to the gate and 19 minutes overall, including
the two-minute margin. A 19-minute session left no slack. Approaching
by ten yards restored guidance before stopping.

The weekly replay checks the exact destination, group evidence, reset,
freshness at arrival and a requested finish. A live party still needs
to verify the route, terrain, timing, return and reward.
[#1004](https://github.com/felipebarbosa4/whatnow/issues/1004) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Auto at the profession trainer

In the public alpha.447 package a simulated Hunter with Mining at
75/75 in the second slot saw **No verified task** at a matching trainer
even with a 500-copper price and the same training budget. Alpha.448
showed the quote at review and **Train Mining** with funding.

The replay covers both slots for six primary crafts and three gathering
professions, base and skill line identifiers, a competing Legacy milestone,
unknown cash, protected funds, reserved travel, a capped budget, changed
skill, session expiry and closing the window. Existing English service
matching applies on enUS and enGB. Verify the trainer, actual price,
learned rank and account award separately in the client.
[#1007](https://github.com/felipebarbosa4/whatnow/issues/1007) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Net payout after travel

Public alpha.448 chose a simulated flight of 68–75 seconds to collect
100 copper with a 48-copper fare. Alpha.449 chose a 40-second run for
60 copper. Changing the fare to 30 restored the flight. Restoring the
48-copper offer released the quote without spending.

Focused replays cover equal returns, speed and position changes,
missing currency data, losses, two rewards at one destination, a pin
and free Hearthstone travel. These numbers are synthetic. Check the
offered price, wallet changes and separate receipts in the client.
[#1010](https://github.com/felipebarbosa4/whatnow/issues/1010) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Gear already in your bags or equipped

Public alpha.449 suggested a simulated 48-copper flight or a Hearthstone
trip to collect a weaker cloak. The flight remained after equipping
the stronger piece. Alpha.450 showed **Review stat gain** for the bag
item. In the Hunter case, the two alternatives added 5 and 2 ranged
attack power to the same equipped baseline. After the swap, Auto
dropped the trip and kept the quest open.

The packaged fixture compares all nine class profiles. It checks
a fare change, a second delivery, explicit choices, paid travel,
unknown money, other rewards, saved equipment, item effects and
mixed stats. Verify the native tooltip, flight quote, Hearthstone,
equipment change and independent quest receipt in the client.
[#961](https://github.com/felipebarbosa4/whatnow/issues/961) · [#1013](https://github.com/felipebarbosa4/whatnow/issues/1013) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Farming during travel time

Public alpha.450 offered a simulated 68-second flight to collect
100 copper at a fare of 48. Staying at the local farm for that
time gave a low estimate of 283 copper, including the vendor value
of unsold drops. Alpha.451 chose **Gather Felcloth** and showed
the estimate and 52 copper net in Details. No fare was reserved.

The packaged fixture covers all nine class profiles, a one-copper
change across the decision threshold, a newly readable reward,
a shared stop, full bags, pinning, prior spending, a better nearby
payout and the observation cap for Hearthstone travel. Verify
actual drops, fare changes, travel and independent quest progress
in the signed-in client. [#1016](https://github.com/felipebarbosa4/whatnow/issues/1016) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Quest payout after the flight

In the simulated 71542 client, public alpha.451 chose a 48-copper
flight to claim 35 copper even with a measured Hearthstone return.
Alpha.452 chose the free return. With Hearthstone unavailable and
a second landing offered, it chose the slower 30-copper flight
and showed 5 copper left. Without either route it skipped the trip,
showed the 13-copper loss and kept the quest open.

The packaged replay checks nine class profiles, cooldown expiry,
a saved return, a short window, zero and unknown rewards, a shared
stop, extra benefits, a pin, an explicit goal, spending, reserves
and both sides of the break-even fare. Verify actual fare changes,
the chosen landing and the independent quest receipt in the client.
[#1019](https://github.com/felipebarbosa4/whatnow/issues/1019) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Closing the flight map

Public alpha.452 showed **Check route** for an ordinary ready
quest after closing the flight map. The simulated character had
a readable position, a native quest destination on a different
map and no supported way to get there. Alpha.453 showed
**No confirmed route** and kept the quest open.

The packaged fixture uses two quest IDs and all nine class
profiles. It checks local work, redacted status, the missing
arrow, a known departure, a new Hearthstone route, explicit
choices and a paid journey. Arrival restored **Turn in quest**.
Only a matching event credited completion. Verify these changes
on a signed-in character with an actual flight map and quest.
[#1021](https://github.com/felipebarbosa4/whatnow/issues/1021) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Gear before a cash trip

In a synthetic flight test public alpha.453 still showed **Take
flight** when a stronger cape arrived in the bags. Alpha.454
selected the better of two carried capes. The simulated flight
took 68 to 75 seconds and cost 48 copper. Details showed 4 silver
52 copper left from 5 silver. The flight reserve cleared and
the original quest stayed open.

The packaged fixture covers nine classes, empty and occupied slots,
protected equipment, item effects, a shared stop, unknown rewards,
pinning, a changed quote, prior spending, Hearthstone and arrival.
Verify actual item variants, travel quotes and quest credit in game.
[#1025](https://github.com/felipebarbosa4/whatnow/issues/1025) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · One fare for a shared stop

With two ready quests paying 25 and 12 copper at the same point,
public alpha.454 recommended a flight costing 48 copper in the
simulated 71542 client. Alpha.455 explained the 11 copper loss.
Changing the fare to 36 left a 1 copper gain. Moving one
destination apart prevented a shared payout.

The packaged fixture checks nine classes, cheaper flights, a free
return, changed offers, partial rewards, a pin and prior spending.
Separate comparisons cover a carried upgrade, a measured local
farm and a competing walk. After arrival the first turn-in left
the other quest open. Confirm live quotes, rewards and both
receipts on a signed-in character.
[#1028](https://github.com/felipebarbosa4/whatnow/issues/1028) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Grouped idle state and quest charges

The [signed-in alpha.454 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7872956076)
showed party frames and **No verified task** after combat. The
position was readable, but the hand-in cost and route were unknown.
The report did not establish which quest was selected or whether
a different task qualified.

The [generated quest log reference](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L563-L584)
documents the selected-quest form of GetRequiredMoney and the
quest ID returned by GetSelectedQuest. The adapter checks that ID
before, between and after two price reads only when the explicit
query returned no value. Support on a given client remains conditional.

With simulated 71542 inputs public alpha.455 stayed idle when
only the selected quest exposed the price. Alpha.456 accepted
the verified free hand-in. Tests cover nine classes, a conflicting
price, protected results, a selection change, a paid delivery,
insufficient funds, combat, group changes, an instance, alternate
work and bounded retries. Confirm actual readings and turn-ins
in the signed-in client. [#1030](https://github.com/felipebarbosa4/whatnow/issues/1030) · [#11](https://github.com/felipebarbosa4/whatnow/issues/11)

### December 19 · Personal hand-ins while grouped outdoors

With simulated 71542 inputs, published alpha.456 ignored an exact
free entry in a party. A matching progress panel alone could not
supply a missing log price. Even solo, one hidden item list could
keep the same hand-in blocked after the list became readable.
These are replay findings. The alpha.454 screenshot did not show
an open conversation.

The pinned [active quest API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua#L23-L28)
has an [optional completion flag](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/GossipInfoDocumentation.lua#L399).
Keep [quest readiness](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1113-L1125)
separate from the [progress panel price](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Mainline/QuestFrame.lua#L224-L225).
These references describe interfaces. Their availability on Forever
still needs client evidence.

Alpha.457 simulations cover a personal interaction across nine
classes, shifting party and instance state, paid and free cases,
mixed cash and items, protected reads, recovery from hidden terms,
combat, closing with a paid route active and separate quest credit.
Check real NPC rows, price, item counts and turn-in events in
[#11](https://github.com/felipebarbosa4/whatnow/issues/11). [#1034](https://github.com/felipebarbosa4/whatnow/issues/1034) · [#1035](https://github.com/felipebarbosa4/whatnow/issues/1035)

### December 19 · Personal fares in outdoor groups

In public alpha.457 with simulated 71542 data, joining a party
changed a skipped 48 copper flight for a 37 copper quest into
**Take flight**. A 500 copper delivery also displaced a free
role upgrade until the player left the party.

The pinned [taxi API](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua#L10-L21)
describes nodes at the current flight master. The [flight map](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L228)
reads the fare from the node slot. The planner uses the existing
observations and makes no assumptions about party members.

Alpha.458 replays cover the 11 copper loss, two personal rewards
worth 37 copper sharing one fare, break-even at 37, a gain at 36,
a measured Hearthstone return, a missing charge, combat, protected
equipment, gear across nine classes and a separate receipt.
Actual fares, roster changes, equipped items and turn-ins still
need [signed-in verification](https://github.com/felipebarbosa4/whatnow/issues/11). [#1038](https://github.com/felipebarbosa4/whatnow/issues/1038)

### December 19 · Comparing measured cash routes

The pinned [flight map](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L228)
uses the node slot for the fare. The [item cooldown](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L409-L422)
and [usability check](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1538)
are separate. The comparison uses the existing character observations.
It adds no fare or route duration to the pack.

In a synthetic 71542 session, published alpha.458 spent 48 of a
50 copper payout in its proposed route despite a free return
taking at most 90 seconds in the samples versus 75 by flight.
It also raised a Lua error while formatting a missing lower
bound when a carried upgrade competed with a tram delivery.

Alpha.459 replays compare the two routes across nine classes.
At 288 copper the rates tie and the free route wins. At 289
the flight wins. Checks include a shorter window, a reserved or
cooling Hearthstone, two landings, quote changes, shared payout,
local work, a bag upgrade and separate credit. A measured 60 to
100 second tram ride retains its 220 second upper allowance.
Confirm real quotes, timing and rewards in [QA](https://github.com/felipebarbosa4/whatnow/issues/11). [#1041](https://github.com/felipebarbosa4/whatnow/issues/1041) · [#1042](https://github.com/felipebarbosa4/whatnow/issues/1042)

### December 19 · Choosing between cash destinations

The pinned [taxi nodes](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua#L10-L21)
and [slot fare](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L228)
remain inputs. Ranking is planner policy. All amounts and times below
come from synthetic build 71542 observations.

Published alpha.459 picked a stop leaving 20 copper in 150 seconds
over one leaving 452 in 75 seconds. After a reward change, it kept an
unbooked fare of 80 for a payout of 20 on a substituted delivery.

Alpha.460 compares both stops across nine classes. At 984 less 80
in 150 seconds the rate equals 500 less 48 in 75 seconds. The
cheaper fare wins. One more copper switches the choice. Tests cover
group changes, shared stops, a separate receipt, a shorter window,
changed fares, a pin, carried gear, nearby pay and a measured farm.
Verify actual quotes and receipts in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1045](https://github.com/felipebarbosa4/whatnow/issues/1045) · [#1046](https://github.com/felipebarbosa4/whatnow/issues/1046)

### December 19 · Recovery while waiting for a route

The pinned [unit speed reference](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L328)
lists run speed separately from current speed. The existing direct
walk estimate uses run speed. It cannot establish terrain or arrival.

In a simulated 71542 session, public alpha.460 changed from
**No confirmed route** to **Check route** when a group formed outside.
Both a free bag upgrade and a personal hand-in within reach already
worked. Separately, while waiting for transport the player had to
stop before Auto noticed a newly reachable local reward.

Alpha.461 checks the outdoor cue across nine classes. In a synthetic
one-minute window at five yards per second, movement samples with
300 yards left triggered no log scans. At 280 yards Auto reconsidered
the walk and selected the reward before stopping, solo and grouped.
Checks include a closed flight map, a restored fare, a pin, a chosen
focus, Pause and an individual receipt. Verify live approaches under
[QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1049](https://github.com/felipebarbosa4/whatnow/issues/1049) · [#1050](https://github.com/felipebarbosa4/whatnow/issues/1050)

### December 19 · Personal stops versus travel in a party

The pinned [speed fields](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L328)
and [flight price lookup](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L228)
support the existing personal inputs. Party travel time is unknown.

With simulated build 71542, joining a party on public alpha.461
replaced a 40 second walk worth 465 copper with a flight taking at
least 68 seconds and paying 500 less a 48 copper fare. It also hid a
role upgrade. On a separate route the Hearthstone cue persisted
until movement stopped, even when the local hand-in was in reach.

Alpha.462 checks nine role profiles, equal returns, changed fares,
two deliveries at one point, incomplete rewards and individual credit.
In a two-minute session, a walk initially taking 160 seconds comes
inside the window and then beats an 81 second return. Unchanged
movement samples avoid full log reads. Verify actual terrain,
prices and receipts in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1053](https://github.com/felipebarbosa4/whatnow/issues/1053) · [#1054](https://github.com/felipebarbosa4/whatnow/issues/1054)

### December 19 · Personal walking alternatives and owned equipment

The [run speed field](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua#L314-L328)
describes the player. The estimate uses direct distance and personal
speed. Terrain and the group's pace can affect actual travel time.

In a simulated outdoor party on 71542, public alpha.462 kept a walk
of 80 seconds for 600 copper over 20 seconds for 700, even with a
better item at the second stop. A separate scenario offered a flight
for a weaker reward than an item already carried.

Alpha.463 exercises the two walks across nine class profiles,
checks individual receipts, and covers gear in bags and equipped,
listed destinations and instance exclusions. Confirm actual route
times and reward delivery in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1057](https://github.com/felipebarbosa4/whatnow/issues/1057) · [#1058](https://github.com/felipebarbosa4/whatnow/issues/1058)

### December 19 · Weekly eligibility and action arrows

The [alpha.462 report](https://github.com/felipebarbosa4/whatnow/issues/11#issuecomment-7876178816) shows a readable clock but no destination for an unconfirmed dungeon weekly. The client exposes [quest frequency](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1489) as optional. A missing frequency reproduces the cue on the public package. The report cannot identify the precise missing field.

The simulated Hunter fixture uses a readable clock and an absent frequency across all four supported weekly IDs. Alpha.464 skips the check and directs the player to a separate ready delivery. At arrival only the local action arrow remains. Leaving the world clears both arrows. Neither arrival nor a receipt for another quest completes the weekly. Verify position, visibility and recovery in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1061](https://github.com/felipebarbosa4/whatnow/issues/1061) · [#1062](https://github.com/felipebarbosa4/whatnow/issues/1062)

### December 19 · Native flight targets and blocked fares

The build snapshot ties the [flight pin](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/FM_FlightPathDataProvider.lua#L162-L175) to a [node and slot](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/TaxiMapDocumentation.lua#L127-L138). Match the [open map](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_FlightMap/Blizzard_FlightMap.lua#L80-L82) and enumerate its [pin template](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_MapCanvas/Blizzard_MapCanvas.lua#L347-L350). The [shared taxi panel](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Shared/TaxiFrame.lua#L49-L66) uses a numbered button under the route map. Its [click belongs to the player](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_UIPanels_Game/Shared/TaxiFrame.xml#L15).

A simulated Auberdine departure reproduced two errors in the public alpha.464 ZIP. Removing the quote left an action arrow. A quote of 2,100 copper against a 2,000 allowance appeared unreadable. Alpha.465 renders separate passive reasons. At equality the unmeasured trip still has no timing guarantee. With an eligible open-ended session, the same pointer follows Gadgetzan on each simulated panel, including after reopening. A conflicting pin, restricted slot or wrong map cannot receive it. Verify the active panel, placement, mouse pass-through and clearing on a signed-in client in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1065](https://github.com/felipebarbosa4/whatnow/issues/1065) · [#1066](https://github.com/felipebarbosa4/whatnow/issues/1066)

### December 19 · NPC arrival and stale nameplates

The build snapshot documents [native frame lookup](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/NamePlateDocumentation.lua#L10-L45) and [assignment and release](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_NamePlates/Blizzard_NamePlates.lua#L154-L166). The client may assign a frame after the addition event reaches WhatNow. Keep the existing coalesced retry. While a marker is visible, recheck only its attached plate every 0.2 seconds. Keep the unit identifier in memory for the current attachment only.

In the simulated Argent officer route the public alpha.465 ZIP kept a marker on a hidden plate without a movement or plate event. The alpha.466 candidate switches from a directional arrow at two yards to a downward plate arrow at arrival. Losing the plate restores the action cue while safe. Tests cover hidden and forbidden frames, unit changes, restricted identity, combat and withdrawal without a quest receipt. Confirm positioning, interaction and frame reuse in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1069](https://github.com/felipebarbosa4/whatnow/issues/1069) · [#1070](https://github.com/felipebarbosa4/whatnow/issues/1070)

### December 19 · Moving comparisons between equipment and gold

With simulated game inputs the public alpha.466 ZIP continued to compare a 700 copper upgrade with a 600 copper hand-in while moving, even after the 1,000 copper stop offered the better rate. A full refresh dropped the action to **Go to destination**. An isolated gear improvement also lost its benefit label.

In the nine-class alpha.467 replay, 600 copper in 75 seconds and 1,000 in 125 both yield 8 copper per running second. The original leader stays first. Farther along, 600 in 100 seconds loses to 1,000 in 150. Auto compares that combined stop with the upgrade and 700 copper in 75 seconds. On the return leg it rechecks the tie. The run estimates omit terrain and interaction time. Verify the changing destination comparison, item, payout and separate credit on a signed-in character in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).
[#1073](https://github.com/felipebarbosa4/whatnow/issues/1073) · [#1074](https://github.com/felipebarbosa4/whatnow/issues/1074)

### December 19 · Gear rewards at one hand-in point

The public alpha.467 ZIP favored the second of three simulated capes for its role stat even when the third paid one more copper or added one more Stamina. It also preferred a cape despite a currency on the other quest or a spell on its own quest.

The alpha.468 simulation keeps the normal order in each case. With equal payments and Stamina, the stronger role stat wins even after the journal order changes. Turning in the third quest credits only that quest and allows a fresh comparison of the remaining pair. The fixtures cover all nine class profiles. Check reward visibility, selection and separate credit on a signed-in character in [QA](https://github.com/felipebarbosa4/whatnow/issues/11).

The 71542 interface definitions describe [currency rewards](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L466-L478) and [spell rewards](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestInfoSystemDocumentation.lua#L84-L97) by quest ID. Only two readable empty lists rule out these extra benefits for ranking. Missing or restricted data leaves the comparison undecided.
[#1077](https://github.com/felipebarbosa4/whatnow/issues/1077) · [#1078](https://github.com/felipebarbosa4/whatnow/issues/1078)

### December 19 · Omitted weekly frequency

The [71542 quest log declaration](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1489) allows frequency to be absent. The [acceptance event](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/QuestLogDocumentation.lua#L1241-L1250) supplies the quest ID. The [weekly clock](https://github.com/Gethe/wow-ui-source/blob/d3c9f5a2632e742b0314bd01ac547abf30d4b8f5/Interface/AddOns/Blizzard_APIDocumentationGenerated/DateAndTimeDocumentation.lua#L102-L131) provides the reset information. Reviewed these generated declarations online on December 19. This uses the [existing weekly scope](https://github.com/felipebarbosa4/whatnow/issues/43) and adds no quest or route data.

In the public alpha.468 ZIP a simulated active, ready weekly lost its Booty Bay arrow when only the frequency disappeared. A matching acceptance event did not recover it. The [alpha.462 observation](https://github.com/felipebarbosa4/whatnow/issues/1061) did not establish which field was missing.

The alpha.469 simulation covers all four variants. A previously confirmed entry or a fresh matching acceptance keeps the direction available when the current log omits frequency. Arrival shows the action arrow. Only the matching receipt credits the quest. Tests cover an unrelated acceptance, absent or conflicting evidence, changed mode, reset uncertainty, removal, reload, world exit and a duplicate receipt. Verify actual log fields, arrow changes and rollover in [QA](https://github.com/felipebarbosa4/whatnow/issues/11). [#1081](https://github.com/felipebarbosa4/whatnow/issues/1081)

### December 19 · Comparing a walk, a trip and a local farm

With simulated build 71542 inputs, the public alpha.469 ZIP recommended a 68-second flight worth 237 copper before the 48 copper fare. A nearby quest paid 700 copper for a run of about 31 seconds. The upper local farm estimate was 600 copper over 120 seconds. Raising the flight payout by one copper from 236 to 237 caused the farm to miss its premium threshold and the planner to skip the walk. A subsequent refresh with a measured Hearthstone trip reproduced the lost comparison.

Alpha.470 picks the walk and leaves the fare available. The packaged scenarios cover nine classes, the one-copper threshold, a shared local payout, an equipment tie, a larger remote reward, changed fare, missing reward evidence, pinning, movement through the shorter farm window and independent quest credit. The estimates exclude terrain and interaction time. These are synthetic values. Verify all three alternatives and the next cue after turn-in in [QA](https://github.com/felipebarbosa4/whatnow/issues/11). [#1084](https://github.com/felipebarbosa4/whatnow/issues/1084)

[Installation and rollback](../INSTALL.md).
