# SunRacer quest engine — architecture

**Status:** owner approved per-character .exs authoring and a separate experimental branch, quest_engine. Milestone 1 passed the owner's targeted and umbrella tests. Milestone 2A adds mission definition validation and all sixteen quest tests pass according to the owner; Milestone 2B implements pure mission transitions and indexed routing (owner reports all tests pass); not a playable quest system. Milestone 3A adds the personal persistence adapter and migration (owner reports everything passes). Milestone 3B1 adds pure dialogue projection and canonical station identity (local verification pending). Global quest scopes and quest-triggered world events approved as architectural direction; see [WORLD_EVENTS.md](WORLD_EVENTS.md).

## Purpose and boundaries

Inspired by EQEmulator's separation of NPC scripts from engine and task machinery, SunRacer should allow routine content to be authored without modifying World or Phoenix Channels. Use compiled Elixir modules for authority, .exs files for NPC and (later) campaign definitions. Preserve First Run and Leaked Routes unchanged until a tested compatibility plan exists. Following the Money revision 0.3 is the first intended playable consumer; no Chapter 3 or later gameplay in this milestone.

## File layout

- apps/sunracer/lib/sunracer/quest/loader.ex — file discovery and literal decoding.
- apps/sunracer/lib/sunracer/quest/definition.ex — initial NPC schema.
- apps/sunracer/lib/sunracer/quest/registry.ex — immutable validated lookup snapshot.
- apps/sunracer/priv/quests/sol/mercury/orin_dask.exs — initial read-only example copied from established dialogue.
- apps/sunracer/lib/sunracer/quest/campaign.ex — single-mission schema, reference and dependency validation.
- apps/sunracer/priv/quests/campaign/sol/following_money/account_holder.exs — first mission definition; NPC scripts for Juno, Tarek and Sera are under sol/green_starbase. Loader.load/1 excludes the root campaign directory; Loader.read_campaign/2 validates an explicitly selected mission against the NPC snapshot.
- apps/sunracer/lib/sunracer/quest/{engine,event,state,effect,router}.ex — pure mission execution, typed internal events, per-pilot state, economic effect intents and indexed routing.
- apps/sunracer/lib/sunracer/quest/{instance,codec,persistence}.ex — personal Ecto instance, explicit state encoding and transactional settlement; see [QUEST_PERSISTENCE.md](QUEST_PERSISTENCE.md).
- Later: trusted event adapters, post-commit publication and a supervised registry owner.

The existing Core roster remains authoritative for NPC existence, location, room, proximity and services. An authoring file does not create an NPC or confer service authority. The initial registry only verifies structure and uniqueness; checking references against the real roster is required before runtime integration.

## Initial authoring contract

One literal map per .exs file. Use keys npc, station, name, revision and topics. Each topic is a map with id, label and response. Revision is a positive integer; identity strings, labels and responses are nonempty. IDs are stable, case-sensitive strings. Topic IDs must be unique per definition. NPC identity is the pair {station, npc}; the file path and display name are not identity. The format is intentionally small, with unknown fields rejected rather than silently ignored.

Unlike executable EQEmulator scripts, these initial .exs files are parsed as a restricted literal subset of Elixir, not evaluated. No function calls, module definitions, variables, interpolation, aliases, macros, executable expressions, or arbitrary terms. Use existing atoms only; use strings for content identifiers. This is a deliberate safety choice, not a general-purpose Elixir sandbox. A future DSL may produce the same validated data but is deferred. Only trusted, version-controlled content should be deployed. No player upload or remote evaluation endpoint.

Load files from the app's priv/quests directory (or an explicitly supplied directory for tests); return a complete immutable registry or an error. No global mutation occurs while loading. Future supervised publication must validate a full candidate, check active revision compatibility and atomically swap snapshots; on error retain the old one. Never evaluate or read a file per interaction. No live reload endpoint in milestone 1.

## Milestone 2A: campaign content schema

A mission map has id, chapter, revision, title, prerequisite, offer, accept, turn_in, objectives and reward_credits. The prerequisite names the previous chapter, required evidence flags and receipt IDs; checking completion (step 10, not skipped) and all receipts is a future runtime requirement. Each contact reference is a map of station, npc and topic. Each objective has id, evidence, requires (objective IDs), event and contact. Initial event kinds are the strings dialogue and fee_confirmed; the latter also has a fee map with credits, insufficient_funds (advance) and preview contact. Offer and acceptance must refer to the same NPC but distinct topics. All binding topics must be distinct and resolve in the NPC snapshot. Objective IDs and evidence keys must be unique, prerequisites must resolve and form an acyclic graph, and total fees cannot exceed gross reward. Both M1 objectives have no dependencies on one another. This validates authored definitions only, not live roster or event authority. A successful preview is not a payment or acceptance; those need separately verified server actions. Future integration must gate visibility and use the confirmation response only after commit. No mission effects or public topic exposure in 2A.

Mission revision 1 is a runtime content revision, distinct from the narrative document's revision 0.3. Topic IDs for explicit acceptance and fee confirmation are newly assigned stable names; no old runtime IDs are changed. The sample dialogue is adapted from the approved narrative, not a change to its facts. Multiple mission routing and pure transitions are implemented in 2B. Subsequent mission prerequisites and whole-campaign sequencing/validation remain to be implemented before Mission 2.

## Planned campaign and event model

Campaign definitions own stable chapter/mission/objective IDs, prerequisites, dependency order, allowed events, reward identities, fees and completion rules. NPC files own dialogue and bindings to those objectives, not reward amounts or progression predicates duplicated across NPCs. Cross-character objectives use shared per-pilot persisted state, not calls between scripts. First implement only the demonstrated requirements of The Account Holder.

Trusted producers: existing authenticated station/remote dialogue and explicit acceptance, World-owned navigation and berth facts, committed cargo delivery, owned tactical settlement. Future observations/timers require explicit producers. Adapters must verify pilot, chapter, mission, station/contact/topic, appropriate location or berth, room/range, and attempt identity as applicable. The engine must not treat a client event payload as proof. A read-only topic/offer must not accept a mission or grant evidence.

Transitions should be pure and return permitted effect intents. Persistence and effects remain server-side in Sunracer, not Core. Use the existing progress and reward transaction boundaries; lock and revalidate, atomically apply evidence and permitted economic effects, publish only committed results. Preserve existing 1–10 chapter constraint, stable receipts, and old rows. No per-quest process needed. Do not create a general economy or arbitrary executable callbacks.

Following the Money: Tarek and Sera can be visited in either order; Sera's 40-credit fee is explicitly confirmed and either paid once or fully advanced and offset against the 300 gross reward. Mercury requires the actual station berth and Nadia's evidence. Cinder-04 accepts only owned victory or accepted surrender. No NPC relocation or ordinary service changes. No later revelations.

## Milestone 2B: pure personal mission execution

The existing mission schema is unchanged. Router.new/2 validates mission definitions against the NPC registry and builds an immutable index keyed by mission ID, revision, action kind and exact contact reference. It rejects duplicate mission revisions. Router.route/3 finds a matching available/active state using the pilot and mission ID; the engine still evaluates status, ownership, scope, dependencies and eligibility. Read-only interactions are not indexed for mutation.

State.new/2 derives a system scope from the chapter prefix; State.new/3 optionally accepts a station, system or global scope. Only personal ownership is supported. The once-only state identity is the pilot/mission pair, intentionally excluding revision, while a state pins its accepted definition revision. Never recreate completed instances on reload. Scope is separate from owner, and even a global personal instance must match the exact authored contact. Region, party, guild, world, counter-based and scheduled activation are not implemented.

Event is a typed internal envelope: id, kind, pilot_id, mission_id, revision, system_id and contact. It checks shape and station/system consistency, not provenance. Only trusted server adapters may construct these events after validation of session, active offer or payment-confirmation context, location/berth, room/range and exact action. An Event struct alone is never proof. No client or public event endpoint has been added.

Engine.apply/3 or /4 accepts a validated definition, a server-owned State and verified Event, plus fresh facts where needed. It returns :ignored or {:ok, next_state, effects}. Acceptance requires authoritative facts for the same pilot: prerequisite chapter step 10, not skipped, every required flag and receipt. Objectives complete only when the matching action and dependencies are satisfied. Offers, previews and declines are read-only; turn-in requires all objectives. Successful transitions record event IDs, objective IDs and evidence. Duplicate consumed events, repeated objectives and repeated completion are ignored. This is in-memory deduplication only, not crash-safe until persistence is added.

A fee confirmation also requires the same pilot's locked nonnegative credit balance. For 40 or more credits, emit a 40-credit debit intent. Otherwise emit a full 40-credit advance intent, no debit. Store funding with the evidence state. Completion emits one reward intent with mission ID as reward identity, gross amount, advance offset and credited amount. No credits are moved by the pure engine. Future persistence must lock, restore and revalidate state and account facts, commit state and effect receipts atomically, and publish dialogue/updates only after commit. Never reuse an earlier successful effect on a retry.

The first runtime integration must validate chapter eligibility and accepted offer/fee confirmation context in existing World paths and translate the authoritative interaction into the typed event; then settle the pure result under transaction. Keep legacy First Run and Leaked Routes untouched. Subsequent mission prerequisites and chapter sequencing, real roster validation, durable deduplication, concurrent settlement, recovery and live integration remain pending.

## Milestone 3B1: station dialogue groundwork

Core MapServer already verifies the parked station ship, room and interaction distance. Successful StationAttendants.talk/5 now returns the canonical station_id as an additive field; World must use that value, not a supplied station or a bare NPC ID. Quest.Dialogue.options/6 and resolve/7 are pure projections of eligible content using a validated mission, restored state, NPC registry, authoritative reply and pilot facts. A previous offer or fee-preview contact is required for acceptance/confirmation visibility. Completed objectives expose read-only review actions; both completed objectives expose turn-in. Options never execute effects. The future World/channel adapter must own and consume session-bound context, recheck location and action, validate live roster, settle via Persistence and publish success only after commit. Do not expose internal action kinds or pre-commit response text as success. No runtime callers are wired in 3B1.

Six quest dialogue tests and one Core station provenance test added. Run mix test apps/sunracer/test/sunracer/quest (44 expected), mix test apps/core/test/core/world/station_attendants_test.exs, then mix test and mix precommit. The owner reported milestone 3A everything passes; exact counts and precommit output unavailable. No execution of new tests claimed here.

## Global quests and world events

Separate geographic scope from progress ownership, activation, lifecycle and visibility. Personal NPC missions remain the first implementation; existing 2A definitions retain their semantics. The engine routes trusted facts by event and active instance, with durable deduplication. World events are server-owned lifecycle instances, not arbitrary script callbacks. Quests may request reviewed world events through committed, idempotent effect intents; actual world transitions generate new trusted facts. Shared event orchestration and persistence remain future work. See [WORLD_EVENTS.md](WORLD_EVENTS.md) for the approved direction, boundaries, proposed layouts and rollout.

## Milestones

1. Literal NPC scripts, structural validation, immutable lookup, tests (owner reports eight targeted tests and the full umbrella suite passed after the sigil fix).
2. A: initial single-mission schema, cross-file reference validation and dependency graph (owner reports all sixteen quest tests pass). B: pure event/objective transitions and indexed mission routing (implemented; owner reports the quest tests and umbrella regression suite pass). Multi-mission sequencing and interface with existing Story remain next integration work.
3. A: transactional persistence/reward adapter as specified in [QUEST_PERSISTENCE.md](QUEST_PERSISTENCE.md) (owner reports tests pass); B1: station provenance and pure dialogue projection (implemented, verification pending); B2: trusted station event adapter with The Account Holder as the first vertical slice. Preserve all legacy gameplay and prove compatibility.
4. Mercury and Cinder-04; verify retry, station authority and multiplayer isolation; manual chapter playthrough.
5. Version-compatible reload/publication and authoring ergonomics only after stable behavior. DSL and graphical editor remain optional.

## Verification

From umbrella root: mix test apps/sunracer/test/sunracer/quest/loader_test.exs; then mix test and mix precommit. The new tests are pure ExUnit tests; an isolated run without database dependencies is also possible:

    elixir -r apps/sunracer/lib/sunracer/quest/definition.ex -r apps/sunracer/lib/sunracer/quest/registry.ex -r apps/sunracer/lib/sunracer/quest/campaign.ex -r apps/sunracer/lib/sunracer/quest/loader.ex -e 'ExUnit.start(); Code.require_file("apps/sunracer/test/sunracer/quest/loader_test.exs")'

Milestone 2A: run mix test apps/sunracer/test/sunracer/quest from umbrella root, then mix test and mix precommit. The owner reported all eight milestone 1 tests and the full umbrella suite passed after commit 0560dbb; counts for the umbrella suite were not provided. The owner subsequently reported all sixteen quest tests pass. No new test execution claimed in the editing environment (Elixir/Mix unavailable); full umbrella regression after 2A and precommit are not independently verified. Milestone 2B: run mix test apps/sunracer/test/sunracer/quest (expected 28 tests), then mix test and mix precommit. Twelve new tests cover the actual authored mission, prerequisites, parallel/ordered objectives, fee modes, read-only actions, replay, scope/owner/revision isolation and routing. Owner subsequently reported everything passes following the requested quest and umbrella test runs; no exact umbrella test count or precommit result supplied. Elixir/Mix unavailable in editing environment; no independent compile/test result claimed. No gameplay/manual verification or deployment in this milestone.
