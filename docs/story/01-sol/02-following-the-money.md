# Phase 01 — SOL · Chapter 02: Following the Money

**Design revision:** 0.2 · 2026-12-01
**Status:** complete chapter design, awaiting approval. No implementation. No gameplay change is authorized by this document.

**Revision 0.2 (2026-12-01), owner decisions:** escape-as-victory withdrawn from this chapter and placed at [Chapter 4](../CAMPAIGN.md#the-unwinnable-encounter-proposed) against an encounter designed to be unwinnable; Sera's historical depot payment replaced by a live, progression-gated access-processing fee the pilot pays; Orin Dask's name accepted and settled.
**Previous:** [Leaked Routes](01-leaked-routes.md) · **Next:** Supply Line (outline only).

Follow [MISSION_DESIGN.md](../MISSION_DESIGN.md), [CAMPAIGN.md](../CAMPAIGN.md), [LORE.md](../LORE.md), [FACTIONS.md](../FACTIONS.md), [CHARACTERS.md](../CHARACTERS.md) and [TIMELINE.md](../TIMELINE.md). This chapter is set in the existing Year 500 SOL campaign. No system unlock, optional quests, repeatable contracts, new economy or permanent NPC relocation.

## 1. Narrative purpose

Leaked Routes ended with a certified audit: a separately billed access-processing charge, reference VX-204, associated with the distribution of the pilot's route, with the beneficiary masked behind a clearing account. Juno Rook named the money as the next lead and nothing else.

This chapter establishes that VX-204 was not a single irregularity. The same clearing reference has been buying *access to handling schedules* — when and where cargo actually moves — from more than one operator, over months, under contracts that look ordinary one at a time. A route leak explains one ambush. A standing subscription to the movement of freight explains a campaign.

The pilot does not learn who holds the account. They learn that the account exists, that it has been paying industrial operators for scheduling access, and that one of those access purchases routed onward to a handling contractor in the Jovian lanes that appears on no manifest. That contractor is Chapter 3.

**Player experience:** begin with commercial paperwork at the familiar station, fly out to Venus to get the clearing house to name what the charge actually bought, then dock at the Mercurial Forward Base — an industrial posting with no services and no reason to be friendly — and ask an operations supervisor to pull his own billing records against his employer's interest. Carry what he finds home through an attempted interception.

**Ending lead:** a chain of compromised contracts points to a clandestine outer-system operation moving equipment through Jovian handling. Do not identify the Directorate, the Resonance Array, the Architects or the final SOL culprit in Following the Money. The three Leaked Routes suspects remain plausible and unresolved.

## 2. Eligibility and locations

Chapter 1 must be complete: chapter `sol.leaked_routes`, step 10, with `station_distribution`, `exchange_reference`, `dispatch_original`, `clearing_audit`, `intercept_resolved` and `case_delivered` committed, and all three Leaked Routes reward receipts present. A pilot who skipped or paused Chapter 1 is not eligible. Existing credits and standing are not prerequisites; the pilot may have spent or changed either.

Chapter 2 is eligible on that completion but begins only after an explicit offer and acceptance with Juno Rook at the Green Starbase Mission Office. The pilot may continue ordinary sandbox activity instead. No initial enemy staging.

| Contact/location | Existing identity | Chapter function |
| --- | --- | --- |
| Juno Rook, Green Starbase | `missions` / `mission_office` | Issuer, evidence review, chapter debrief |
| Tarek Sol, Green Starbase | `trade` / `trade_exchange` | Identifies the clearing house and which operators it billed |
| Sera Vale, Green Starbase | `resupply` / `depot` | Traces the station's own consignment paperwork against the same reference |
| Nadia Pell, Venus freight exchange | Chapter 1 proposed remote contact | Confirms what the VX-204 charge actually purchased, and that it recurs |
| Orin Dask, Mercurial Forward Base | `operations` / `main_hangar` (implemented; name accepted, witness role proposed) | Produces the refinery's own access-processing log; the chapter's witness |
| Cinder-04 | **New proposed mission-scoped raider vessel**, unaffiliated, Dart class | Attempts to intercept the pilot's Mercury-to-station return |

No new permanent NPC is required. Nadia Pell and Orin Dask already exist as proposed characters with fixed locations; this chapter gives each new eligible dialogue and neither moves, loses a service role nor changes availability for pilots outside the chapter. Mara, Ilya and Eno remain at their counters with no required participation. Cinder-04 is a callsign, not a named person, not shared traffic and not a proven agent of anything.

**Why Mercury.** The Mercurial Forward Base became dockable in the 2026-12-01 station milestone and has a conversational operations post and no commercial services. That makes it the right location for this chapter and not merely an available one: the pilot must physically go to an industrial berth, with no repair bench and no broker, and ask a working supervisor for billing records that embarrass his own operation. The station's documented faction emphasis is reliability and technical standards, and its refinery genuinely produces rare ores and refined minerals, so handling schedules there are worth money to somebody.

## 3. Evidence and knowledge boundaries

As in Chapter 1, evidence is authored story knowledge bound to the pilot and chapter, unlocked by validated interactions and selected server-side. It is not a physical item, uses no cargo slots, has no trade value, cannot be transferred between pilots and persists through death and reconnect. All references below are fictional and local to this story.

| Evidence key | Source and proposed content | What it proves / does not prove |
| --- | --- | --- |
| `leaked_routes.clearing_audit` | Existing Chapter 1 evidence | A charge under VX-204 was billed against the route distribution through a clearing account. No beneficiary. |
| `clearing_counterparty` | Tarek's commercial record of the clearing house's billed operators | The clearing house billed several industrial operators under the same reference family. Shows a pattern of customers, not an owner. |
| `depot_consignment` | Sera's depot paperwork, released on payment of a current access-processing fee | The charge is an ordinary, live commercial mechanism that the pilot must pay themselves, not a rarity worth noticing. Clears nobody and implicates nobody. |
| `account_confirmed` | Nadia's follow-up extract at Venus | VX-204 purchased *scheduling access*, not a route copy, and the same account has purchased it repeatedly. Establishes recurrence and intent to track movement. Still no named holder. |
| `refinery_access_log` | Orin's own access-processing log at Mercury | The account bought Mercury handling schedules on a standing basis, and one purchase lists an onward handling contractor in the Jovian lanes that is on no manifest. The chain is real. The organization behind it is not identified. |
| `transit_secured` | Server-verified settlement of the pilot's own Cinder-04 encounter | Somebody wanted the log stopped. Confirms the record matters; identifies nobody. |
| `ledger_delivered` | Juno's validated hand-in of the assembled chain | The investigation has a named onward contractor and is ready for Chapter 3. |

Chapter 1 evidence is read, never rewritten. Delivering the chain does not erase it. Do not expose the Directorate, the Resonance Array, the Architects, Chapter 3 contacts or the eventual SOL culprit before the relevant objective. Orin Dask never names a suspect and never characterizes the investigation; he produces his own billing records and nothing more.

### The suspects after this chapter

Helios dispatch, the Solar Merchant League and Green Starbase all remain plausible, and the chapter deliberately implicates the pilot's own side a little: the Green Starbase depot appears in the same billing family for an ordinary consignment. That is a coincidence of commerce, not a clue, and Juno says so. The design must not let a player conclude the station is guilty, nor that it has been cleared.

The clearing account holder remains an explicit open decision. The onward Jovian contractor is a new thread, not an answer.

## 4. Mission sequence and proposed rewards

Three separately accepted, nonrepeatable main-story assignments. Rewards are design proposals for review, not current game values.

| # | Stable proposed mission ID | Title | Issuer | Completion | Credits |
| --- | --- | --- | --- | --- | ---: |
| 1 | `sol.following_money.account_holder` | The Account Holder | Juno Rook | Return both commercial records to Juno | 300 |
| 2 | `sol.following_money.mercury_ledger` | The Mercury Ledger | Juno Rook | Confirm at Venus, then obtain the log at Mercury | 500 |
| 3 | `sol.following_money.secure_the_witness` | Secure the Witness | Orin Dask | Carry the log home through interception and debrief Juno | 700 |
| | | Total | | | **1,500** |

One cost is charged against the pilot: a 40-credit access-processing fee at Sera's desk in M1 (section 5), so the chapter's net payout is 1,460. No standing adjustment, equipment grant, cargo consumption, trade price change or passage clearance. The escalation over Chapter 1's 1,200 is deliberately modest.

**The fee is a progression-gated mechanic, not flavour.** The access-processing charge is the chapter's subject, and the pilot should pay one rather than only read about one: it makes the mechanism concrete, establishes that such charges are cheap and unremarkable, and earns the later realization that a year of them is a programme. The fee exists only from this chapter onward, so no pilot is charged before the story has explained what the charge is. **It must never soft-lock a pilot:** if the pilot cannot cover 40 credits, Juno's investigation budget advances it and the amount is itemized against the M1 reward instead, so a pilot with a zero balance can always proceed. Both paths are recorded on the receipt. Use one story reward receipt per mission with the stable mission ID as reward identity, or an explicitly reviewed equivalent. Never change a reward identity when editing text.

**Deliberate activity variation from Chapter 1:** Chapter 1 ran investigation, then navigation and verification, then combat and delivery. Chapter 2 runs commercial investigation, then travel culminating in a *docking and station conversation at a hostile-indifferent industrial base*, then a protected return under interception. The new material is the berth and the witness, not a new combat rule.

**Evasion is deliberately not a success condition here.** An earlier draft let the pilot complete the return by simply outrunning Cinder-04. That is withdrawn: an escape route offered against a winnable opponent teaches a player to avoid every encounter, and it spends a strong narrative device on a routine raider. Escape earns its place only where victory is genuinely impossible, which is a scripted beat the campaign should hit exactly once. Its placement is [Chapter 4, Beyond the Frontier](../CAMPAIGN.md#the-unwinnable-encounter-proposed); Cinder-04 keeps the Chapter 1 outcome set.

## 5. Mission 1 — The Account Holder

**Prerequisites:** Chapter 1 complete and receipted; no Chapter 2 acceptance yet; valid docked position within range of Juno's existing office.
**Offer topic:** `following_money.offer_account_holder` — "About the clearing account".
**Accept topic/action:** conversation-bound explicit acceptance. Opening the topic is read-only. Declining leaves the assignment available.

### Offer scene

**Juno:** "I've had the audit a while now. A clearing account paid to process access to your route, and the clearing house won't tell me who it was acting for. That's legal, and it's the whole point of using one."

**Pilot option — So the trail stops there?**

**Juno:** "No. An account that only did this once is a mystery. An account that does it regularly is a business, and a business leaves invoices with people who aren't hiding. Tarek can tell me which operators that clearing house has billed. Sera can check whether our own depot ever paid it, because I want to know that before somebody else tells me."

**Juno:** "Three hundred credits. Bring me both records. And Sera's answer stays between us until I've read it."

**Player choices:** Accept the audit / Not now.

### Objective and event specification

| Objective ID | Player action | Verified producer / predicate | Durable effect and next objective |
| --- | --- | --- | --- |
| `accept_account_holder` | Accept Juno's offer | Authenticated World station interaction; exact offered mission, Chapter 1 completion, Juno proximity, server recheck under lock | Mark mission active; expose two investigation topics |
| `collect_clearing_counterparty` | Ask Tarek "Who else does that clearing house bill?" | `World.station_talk` with validated `trade`, current topic, actual room and range | Record `clearing_counterparty` |
| `collect_depot_consignment` | Ask Sera to release the depot record and pay the access-processing fee | Same station authority, validated `resupply`, current topic, explicit payment confirmation | Deduct the 40-credit fee once, atomically with recording `depot_consignment` |
| `report_account_holder` | Return to Juno, select "Report the billing records" | Validated `missions` topic with both records committed | Complete M1; unique 300-credit receipt, credited once; make M2 offer eligible |

Tarek and Sera may be consulted in either order. No completion through ordinary shop conversation, general greeting, remote topic call or another pilot's dialogue. Repeat reads return the same approved information without further progression.

### Dialogue and objectives

**Tarek, topic `following_money.clearing_counterparty`:**

"Clearing houses don't hide their customers from other customers; that would make them useless. I can tell you who else they've billed under that reference family. Three industrial operators, one of them the Mercury refinery, and all of it filed as access processing. That's not contraband. It's somebody paying to read schedules. Whether they're entitled to read them is a different question, and not one a broker gets to ask."

**Sera, topic `following_money.depot_consignment` (first request):**

"I can pull our consignment paperwork, but not for free, and I want you to watch why. The exchange won't release a depot record to a third party without an access-processing charge. Forty credits. Same mechanism you're investigating, same clearing house, billed to you under the same reference family."

**Pilot option — Pay the forty credits.**

**Sera:** "Paid. Here's the paperwork." *(pause)* "You're in that ledger now too. That's the thing nobody says about these charges: they're not exotic. Anybody can buy one, every day, for pocket change. Which means a whole year of them doesn't look like anything at all until somebody adds them up."

**HUD active:** "Speak to Tarek Sol and Sera Vale at Green Starbase." Checks: clearing counterparty / depot consignment. Once both committed: "Report the billing records to Juno Rook."

**Juno, topic `following_money.report_account_holder`:**

"Our own depot is in the same billing family. Good. I'd rather know. It means the charge is common enough that paying it proves nothing about anybody, including us, and it means three hundred credits bought me a reason not to jump at the first name I saw."

**Juno:** "The Mercury refinery is on that list, and Mercury is a forward base with nothing to sell you and no reason to flatter you. If someone has been buying their handling schedules, their operations office will have paid the invoice."

**Committed completion radio:** Juno: "Billing records logged. Payment confirmed. Ask me about the Mercury ledger when you're ready to fly."

No travel or combat staging for M1. Normal station services remain available throughout.

## 6. Mission 2 — The Mercury Ledger

**Prerequisites:** M1 completed and receipted; valid contact with Juno.
**Offer topic:** `following_money.offer_mercury_ledger` — "The Mercury ledger".
**Accept topic/action:** explicit acceptance at Juno. Declining leaves it available.

### Offer scene

**Juno:** "Two stops. Nadia Pell certified the original audit, so she can tell you what that charge actually bought — a route copy and a scheduling subscription are not the same purchase, and I want it in her words, not mine."

**Juno:** "Then Mercury. Dock at the forward base and find the operations supervisor. Ask him for his own access-processing log. He is not obliged to give it to you and his employer will not thank him. Ask properly."

**Juno:** "Five hundred credits when you have the log. Don't tell him what we think it means. I want what his records say, not what he thinks I want to hear."

**Player choices:** Accept the assignment — 500 credits / Not now.

### Objective and event specification

| Objective ID | Player action | Verified producer / predicate | Durable effect and next objective |
| --- | --- | --- | --- |
| `accept_mercury_ledger` | Accept Juno's offer | Validated `missions` contact, M1 receipt present, recheck under lock | Mission active; objective set to Venus |
| `confirm_account` | At Venus, open the local contact and ask Nadia what VX-204 purchased | Authoritative navigation: correct pilot, SOL, Venus, idle, no tactical encounter; validated remote contact and exact topic | Record `account_confirmed`; objective set to Mercury |
| `obtain_refinery_log` | Dock at the Mercurial Forward Base, walk to Orin Dask, ask for the access-processing log | Server-confirmed berth at `sol:base:mercury` (`docked_station_id`), validated `operations` contact, room and range, exact topic, `account_confirmed` committed | Record `refinery_access_log`; complete M2; unique 500-credit receipt once; make M3 offer eligible at Orin |

Nadia before Orin is mandatory: the log request depends on knowing what to ask for, and Orin refuses a vague request. Arriving at Mercury, or docking there, never completes anything on its own. The berth must be verified from the server's own `docked_station_id`, never from the map the pilot happens to be in.

### Dialogue and objectives

**Nadia, topic `following_money.account_confirmed`:**

"I wondered whether you'd come back about that. The charge wasn't for a copy of a document. It was for processing access to a schedule — the right to be told when something moves, for a defined period. People buy it legitimately all the time: insurers, hauliers, port agents."

**Nadia:** "What I can tell you now that I've looked properly is that this account has bought it more than once, from more than one operator, across most of a year. One purchase is an irregularity. A standing subscription to other people's movements is a programme, and somebody is budgeting for it. I'll certify that much. I won't name a holder I can't see."

**HUD after Venus:** "Dock at the Mercurial Forward Base and speak to Operations."

**Orin, topic `following_money.refinery_access_log` (first request):**

"You want our billing. Not our output, our billing." *(pause)* "I asked you what an access-processing charge was, last time you were in. Now you're asking which ones we've paid. That tells me what the answer was."

**Orin:** "I'll pull it, and I'll tell you why. We run to tight standards here because the alternative kills people, and a standard you can buy your way around isn't one. If somebody has been paying to know when our ore moves, I'd like that written down by me rather than discovered by an inspector."

**Orin:** "Standing access since the spring. Paid through a clearing account, same reference family you'll have seen. And one line I don't like: a handling contractor out in the Jovian lanes, listed as the onward party on a consignment that never appears on our manifests. Our ore doesn't go there. Somebody's does."

**HUD:** "Return the Mercury ledger to Juno Rook." (Issued only after M3 acceptance; see below.)

**Committed completion radio:** Orin: "Log transmitted to your ship. Five hundred credits, on the Helios account, not mine. Before you undock — a word."

M2 settles at Mercury. The pilot is paid for obtaining the log, not for delivering it; delivery is M3 and is separately accepted. This mirrors Chapter 1, where Nadia settled M2 and then offered M3 on Juno's authority.

## 7. Mission 3 — Secure the Witness

**Prerequisites:** M2 completed and receipted; pilot still docked at the Mercurial Forward Base with a valid Orin conversation.
**Offer topic:** `following_money.offer_secure_witness` — "A word before you undock".
**Accept topic/action:** explicit acceptance at Orin, on Juno's authority. Declining leaves it available at Orin whenever the pilot is berthed there again.

### Offer scene

**Orin:** "I pulled that log against my own operation and my name is on the query. I'm not asking for protection; I'm asking you to get it to your liaison before somebody decides the simplest fix is that it never arrived."

**Orin:** "I'll file it as a routine standards review. That keeps me boring. What it does not do is help you, because if anyone is watching that account, the interesting ship in this system for the next few hours is yours."

**Orin:** "Seven hundred credits, authorized by Rook. Get it to Green Starbase. I don't care how."

**Player choices:** Accept — 700 credits / Not now.

### Objective and event specification

| Objective ID | Player action | Verified producer / predicate | Durable effect and next objective |
| --- | --- | --- | --- |
| `accept_secure_witness` | Accept Orin's offer while berthed at Mercury | Validated `operations` contact, M2 receipt, berth verified, recheck under lock | Mission active; arm a single Cinder-04 attempt for the next qualifying voyage |
| `resolve_transit` | Undock and make the Mercury-to-Green-Starbase passage | Correct owned encounter, correct origin and destination, authoritative outcome: victory or accepted surrender | Record `transit_secured`; objective set to Juno |
| `deliver_ledger` | Dock at Green Starbase, walk to Juno, select "Deliver the Mercury ledger" | Validated `missions` topic, proximity, all chapter flags committed | Record `ledger_delivered`; complete M3; unique 700-credit receipt once; chapter step 10 |

### Scoped encounter: Cinder-04

A single private, server-staged raider vessel on the pilot's own return leg, using the Chapter 1 Breaker-09 pattern: authorized staging, private visibility, exact attempt ownership, controlled cleanup, no effect on other pilots' traffic. Unaffiliated, stock Dart class, same baseline as Breaker-09. No new permanent NPC model.

**Outcomes match Breaker-09:** the pilot destroys Cinder-04, or it surrenders at the existing 50% threshold. Nothing else settles the transit. Fleeing to Green Starbase does not complete the mission; the encounter is cleared and rearmed on a fresh qualifying voyage, exactly as a cancelled voyage is. This keeps the chapter inside proven machinery and reserves escape-as-victory for the one encounter designed to be unwinnable.

**Hail on stage:** "Mercury traffic, you are carrying a standards review that does not concern you. Dump it and continue."

**On surrender:** "Taking damage. Not for this. Not for a filing clerk's paperwork."

No hail identifies an employer. Cinder-04 knows there is a review and that it left Mercury; it does not know what is in it, and must never name a faction, the clearing account holder or anything from a later chapter.

### Final debrief

**Juno, topic `following_money.deliver_ledger`:**

"Standing access, three operators, most of a year, and an onward party in the Jovian lanes that doesn't hold a manifest. That's not a leak any more. Somebody has been buying a map of how freight actually moves in this system, and paying maintenance on it."

**Juno:** "I still can't name the account. I can name the contractor it paid, and that one has an address. Seven hundred credits, and Dask's name stays off the filing — he gave us this, he doesn't get to carry it."

**Juno:** "Rest. Then we talk about what's moving through Jupiter."

**Committed chapter-complete radio:** "Ledger secured. Payment confirmed. Come back when you're ready to look at the Jovian contractor."

**HUD:** "Following the Money complete. Await the next assignment from Juno Rook." Do not offer a playable Chapter 3 until its design and implementation are approved.

## 8. Durable state, acceptance and compatibility

The existing `story_progress_step_range` constraint requires step 1–10 for every row, so this chapter is mapped into that range exactly as Chapter 1 was. Final implementation may use these steps or an equivalent reviewed mapping. Keep objective and reward identities stable.

| Step | Meaning | Transition |
| ---: | --- | --- |
| 1 | Eligible; M1 offer available | Valid Juno acceptance -> 2 |
| 2 | M1 active; collect both billing records | Both flags -> 3 |
| 3 | M1 hand-in | Verified Juno report + reward -> 4 |
| 4 | M2 offer available | Valid Juno acceptance -> 5 |
| 5 | M2 active; Venus confirmation | Valid Nadia extract -> 6 |
| 6 | M2 active; Mercury log | Verified Orin log + reward -> 7 |
| 7 | M3 offer available at Orin | Valid Orin acceptance -> 8 |
| 8 | M3 active; protected transit | Verified victory, surrender or arrival -> 9 |
| 9 | M3 active; Juno hand-in | Verified delivery + reward -> 10 |
| 10 | Chapter complete | No additional progression or payout |

Use a new chapter key, proposed `sol.following_money`, and a revision marker. Do not reuse `prologue` or `sol.leaked_routes`. Step 1 may be derived from a completed Chapter 1 until first acceptance; creating a row on first read must not itself constitute acceptance.

Chapter selection must now distinguish three chapters, not two. The existing prefilters, recovery paths and reconnect logic must never interpret a `sol.following_money` step as a `sol.leaked_routes` step or a prologue step; Chapter 1's step 8 intercept and Chapter 2's step 8 intercept are different encounters with different origins and different valid outcomes. Completed prologue and Chapter 1 rows, evidence and receipts are preserved untouched.

A committed scene is emitted once per transition; reconnect snapshots show current state and never replay a completion as a new event. Pause behaviour follows whatever is settled for Chapter 1; this chapter proposes no new pause semantics and no abandonment of accepted assignments.

## 9. Recovery matrix

| Failure / interruption | Required behavior |
| --- | --- |
| Decline any offer | No acceptance, payment or staging; return to that NPC whenever eligible. Orin's M3 offer survives undocking and relaunching |
| Leave or disconnect during station investigations | Preserve committed flags; return to the missing contact |
| Wrong contact, wrong planet, undocked at Mercury | Reject the action; retain the objective; give current location guidance without granting remote access to a station service |
| Asking Orin before Nadia | Refuse with in-character dialogue, record nothing, retain the Venus objective |
| Death before or after obtaining any record | Normal respawn; retain committed records and receipts; return to the appropriate contact |
| Death or destruction during the Cinder-04 transit | Normal respawn; retain `refinery_access_log` and the M3 acceptance; clear the attempt safely and rearm for a fresh qualifying Mercury-origin voyage; no reward, no duplicate staging |
| Fled the encounter, arrived or not | Not success. Clear the pending state safely and rearm on a fresh qualifying Mercury-origin voyage |
| Cancelled voyage, wrong destination, replayed voyage | No settlement; clear eligible pending state safely; require a fresh Mercury-origin, station-bound voyage |
| Disconnect during the tactical encounter | Use the existing tactical settlement and reconnect boundaries; if unresolved and the lease is cleared, rearm; never silently mark success |
| Full hold | Evidence uses no cargo slots and occupies no inventory |
| Pilot cannot cover the 40-credit fee | Juno's budget advances it; the amount is itemized against the M1 reward. Never a blocked objective, never a repeated charge, never a negative balance |
| Repeat reads of Sera's topic after paying | Return the committed record; charge nothing further |
| Duplicate, concurrent or stale acceptance or settlement | Reject, or idempotently return the committed state; no extra credits, no duplicated scene |
| Mercury berth unavailable or the pilot cannot dock | The forward base is a permanent fixture of its own orbital region; if docking is blocked by a defect, that is a release blocker for this chapter, not a story recovery path |
| Faction hostility affecting transit | No new mandatory standing gate. Verify a practical route to Venus, Mercury and Green Starbase exists for a pilot at any legitimate standing, or specify a narrowly authorized recovery before release |
| New version or rollback | Preserve the prologue, Chapter 1 and Chapter 2 evidence and receipts; do not reset active assignments; evaluate schema and release compatibility |

The retry is deliberate and limited to a valid new voyage. No repeat payout. A stock Sunracer with available repairs must be sufficient against a stock Dart, and a pilot who keeps losing must be able to repair, refit and try again indefinitely without a soft lock. Verify in playtest that repeated failure is survivable and not merely theoretically recoverable.

## 10. Player-facing UI and capability boundaries

Reuse the existing station dialogue, NPC offer presentation, story HUD, radio, Atlas, combat and docking. Nadia uses the Chapter 1 remote-contact pattern. Orin uses the ordinary docked station conversation that already exists at the Mercurial Forward Base. Separate offer display from acceptance everywhere. Browser, native and SBS must present the same objective and the same validated commands.

| Existing capability | New, chapter-specific work |
| --- | --- |
| Chapter engine, receipts, pure transitions, chapter selection (built for Chapter 1) | Third chapter module and its registration; three-way chapter selection and prefilters |
| Validated station contacts and topics; station-scoped attendant rosters | New topics for `trade`, `resupply`, `missions` and `operations` without weakening proximity checks |
| Mercury forward base docking, berth identity, interior and the `operations` post | Story objectives predicated on a verified `docked_station_id`, which no existing objective uses |
| Venus remote contact (Nadia, Chapter 1) | One new eligible topic at an established contact |
| Private Breaker-09 staging, ownership, settlement and recovery | Cinder-04 script with Mercury-origin checks and a new **arrival-without-resolution** success path |
| Story prompts, radio, snapshots | Chapter-2 prompts, three offers, completion and reconnect behaviour |

**Named implementation dependencies.** These do not exist today and must be built or explicitly waived before this chapter can be implemented:

1. **Story objectives keyed to a berth.** `obtain_refinery_log` and `accept_secure_witness` require the story engine to verify the pilot is docked at `sol:base:mercury` specifically. The berth identity exists on the server as of the 2026-12-01 station milestone, but no story objective consumes it.
2. **Station-scoped story topics.** `Sunracer.Story.topics/2` is keyed by bare contact id, so a topic offered to `operations` would appear at any future station that also named a post `operations`. Attendant rosters and character models were made station-scoped in the station milestone; story topics were not. This chapter puts real campaign content on a forward-base post and should close that gap.
3. **A progression-gated service fee.** `collect_depot_consignment` charges the pilot an access-processing fee (section 5). No existing station service deducts credits as part of a story objective, and the fee must be gated on chapter progression, settled inside the same transaction as the record, and incapable of soft-locking a pilot with no credits.
4. **Three-chapter selection.** Chapter selection and recovery prefilters were extended from one chapter to two for Leaked Routes. Confirm they generalize rather than assuming two.

No new GLBs, planetary interiors, live wormhole transport, faction systems, general record database, side quests or further chapters in this milestone.

## 11. Verification and acceptance plan

### Automated tests required before gameplay signoff

- Preserve every First Run and Leaked Routes transition, receipt, evidence flag and recovery path. A Chapter 2 pilot must not disturb either earlier row.
- Completed Chapter 1 eligible; incomplete, paused or skipped Chapter 1 not eligible; repeated login accepts nothing.
- M1: offer and decline; direct accept without an offer rejected; wrong room or range rejected; Tarek and Sera in either order; hand-in requires both records; 300 credits exactly once under concurrent calls.
- The Sera fee is charged exactly once, atomically with the record, never on a repeat read and never under concurrent calls. A pilot with 0 credits completes the objective with the fee advanced and itemized against the M1 reward, never blocked and never left with a negative balance. A pilot who has not reached this chapter is never charged the fee by any existing service.
- M2: separate acceptance required; Orin before Nadia rejected with no recorded evidence; arriving at Venus or Mercury completes nothing on its own; **undocked conversation with Orin rejected**; a berth at Green Starbase does not satisfy the Mercury predicate; 500 credits once.
- M3: no staging before acceptance; offer survives undock and relaunch; wrong origin, wrong destination and replayed voyage rejected; exact private encounter ownership; invisible to and unusable by any other pilot; no staging during an unrelated active tactical hold.
- Victory and accepted surrender each complete the transit exactly once and only for the owning pilot. Fleeing to the station without settling does not complete it. Death, defeat, cancelled voyage and reconnect rearm only when safe, with no duplicate staging or payout.
- Final Juno hand-in requires every chapter flag, correct proximity and a committed transit; 700 credits once; step 10. Chapter 2 pays exactly 1,500 credits across three receipts and nothing else; no standing, equipment, trade-price or travel change.
- Chapter selection never confuses a `sol.following_money` step with the identically numbered `sol.leaked_routes` or prologue step, in progress, prefilters, recovery or reconnect.
- Two pilots at different stages share the Mercury roster, berths and interior correctly; one pilot's Chapter 2 topics never appear for the other; Orin's baseline four topics remain available to a pilot with no Chapter 2 progress.
- Browser, native and SBS objective and offer consistency; stale offers rejected; no future spoilers; no replayed completion scenes on reconnect.
- Run the repository's required Mix and JS workflows and record actual results and limitations. No claim of test success without execution.

### Manual playthrough

1. Start from a pilot who has legitimately completed Chapter 1. Verify the three Leaked Routes receipts and the current balance before starting.
2. Decline Juno's offer once. Verify trade, repair and outfitting still work and no mission started.
3. Accept The Account Holder. Speak to Tarek and Sera in either order. Verify the 40-credit fee is charged once at Sera's desk and is not charged again on a second read. Report to Juno. Verify the 300-credit receipt and the net balance.
3a. Repeat step 3 on a pilot deliberately reduced to a zero balance. Verify the record is still released, the advance is itemized against the reward, and the balance never goes negative.
4. Accept The Mercury Ledger. Try Orin before Nadia and verify no advance and no recorded evidence. Fly to Venus, confirm with Nadia.
5. Fly to Mercury. Attempt the log request while still in flight and verify refusal. Dock, walk to Orin, obtain the log. Verify the 500-credit receipt and that his four baseline topics still work.
6. Accept Secure the Witness. Undock and relaunch once before leaving, to confirm the offer survives.
7. Fly Mercury to Green Starbase. Verify Cinder-04 stages, is private, and that a second pilot can neither see nor settle it.
8. Exercise both outcomes across runs: a victory and a surrender. Then exercise a flight to the station without settling, confirm it does not complete, and verify a clean retry on a fresh voyage.
9. Dock at Green Starbase, walk to Juno, deliver the ledger. Verify the 700-credit receipt, step 10, and 1,500 credits total for the chapter.
10. Reconnect. Revisit Tarek, Sera, Nadia and Orin. Verify no lost evidence, no double reward, no NPC relocation, Alpha Centauri still locked and Chapter 3 not live.
11. Record actual results, combat balance, the fee's effect on a low-credit pilot, and any friction. Review before writing Supply Line.

## 12. Approval decisions

Review before implementation:

- Three missions and the Green Starbase / Venus / Mercury / Green Starbase route, and the use of the Mercurial Forward Base as a required campaign destination.
- Orin Dask as the chapter's witness, promoting him from flavour post to campaign character. **His name is accepted as of 2026-12-01 and is not up for review**; what needs approval is the witness role.
- Cinder-04 as the scoped intercept callsign, with Chapter 1's victory-or-surrender outcomes. Escape-as-victory is withdrawn from this chapter and placed at Chapter 4; confirm that placement.
- The Green Starbase depot appearing in the same billing family: deliberate, and intended to implicate nobody while keeping the station plausible.
- The onward Jovian handling contractor as the lead into Supply Line, with the clearing account holder and the SOL leaker both still unresolved.
- 300 / 500 / 700 credits against a single 40-credit access-processing fee, net 1,460; no standing or item reward and no other economy change.
- The fee mechanic itself: that the pilot pays a real charge of the kind under investigation, that it is gated to this chapter onward, that 40 credits is the right size, and that advancing it against the reward is the correct no-soft-lock rule.
- The four named implementation dependencies in section 10, particularly berth-keyed story objectives and station-scoped story topics.
- Proposed chapter steps within the existing 1–10 constraint, contact authorization, version compatibility and pause behaviour.
