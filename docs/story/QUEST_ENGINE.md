# SunRacer quest engine — architecture

**Status:** owner approved per-character .exs authoring and a separate experimental branch, quest_engine. Milestone 1 is a read-only content foundation; not a playable quest system.

## Purpose and boundaries

Inspired by EQEmulator's separation of NPC scripts from engine and task machinery, SunRacer should allow routine content to be authored without modifying World or Phoenix Channels. Use compiled Elixir modules for authority, .exs files for NPC and (later) campaign definitions. Preserve First Run and Leaked Routes unchanged until a tested compatibility plan exists. Following the Money revision 0.3 is the first intended playable consumer; no Chapter 3 or later gameplay in this milestone.

## File layout

- apps/sunracer/lib/sunracer/quest/loader.ex — file discovery and literal decoding.
- apps/sunracer/lib/sunracer/quest/definition.ex — initial NPC schema.
- apps/sunracer/lib/sunracer/quest/registry.ex — immutable validated lookup snapshot.
- apps/sunracer/priv/quests/sol/mercury/orin_dask.exs — initial read-only example copied from established dialogue.
- Later: separate campaign definition files under a distinct campaign subdirectory, with explicit schema dispatch; don't load unsupported campaign files into the NPC loader.
- Later: engine, trusted event adapters, transactional effects, versioned persistence and a supervised registry owner.

The existing Core roster remains authoritative for NPC existence, location, room, proximity and services. An authoring file does not create an NPC or confer service authority. The initial registry only verifies structure and uniqueness; checking references against the real roster is required before runtime integration.

## Initial authoring contract

One literal map per .exs file. Use keys npc, station, name, revision and topics. Each topic is a map with id, label and response. Revision is a positive integer; identity strings, labels and responses are nonempty. IDs are stable, case-sensitive strings. Topic IDs must be unique per definition. NPC identity is the pair {station, npc}; the file path and display name are not identity. The format is intentionally small, with unknown fields rejected rather than silently ignored.

Unlike executable EQEmulator scripts, these initial .exs files are parsed as a restricted literal subset of Elixir, not evaluated. No function calls, module definitions, variables, interpolation, aliases, macros, executable expressions, or arbitrary terms. Use existing atoms only; use strings for content identifiers. This is a deliberate safety choice, not a general-purpose Elixir sandbox. A future DSL may produce the same validated data but is deferred. Only trusted, version-controlled content should be deployed. No player upload or remote evaluation endpoint.

Load files from the app's priv/quests directory (or an explicitly supplied directory for tests); return a complete immutable registry or an error. No global mutation occurs while loading. Future supervised publication must validate a full candidate, check active revision compatibility and atomically swap snapshots; on error retain the old one. Never evaluate or read a file per interaction. No live reload endpoint in milestone 1.

## Planned campaign and event model

Campaign definitions own stable chapter/mission/objective IDs, prerequisites, dependency order, allowed events, reward identities, fees and completion rules. NPC files own dialogue and bindings to those objectives, not reward amounts or progression predicates duplicated across NPCs. Cross-character objectives use shared per-pilot persisted state, not calls between scripts. First implement only the demonstrated requirements of The Account Holder.

Trusted producers: existing authenticated station/remote dialogue and explicit acceptance, World-owned navigation and berth facts, committed cargo delivery, owned tactical settlement. Future observations/timers require explicit producers. Adapters must verify pilot, chapter, mission, station/contact/topic, appropriate location or berth, room/range, and attempt identity as applicable. The engine must not treat a client event payload as proof. A read-only topic/offer must not accept a mission or grant evidence.

Transitions should be pure and return permitted effect intents. Persistence and effects remain server-side in Sunracer, not Core. Use the existing progress and reward transaction boundaries; lock and revalidate, atomically apply evidence and permitted economic effects, publish only committed results. Preserve existing 1–10 chapter constraint, stable receipts, and old rows. No per-quest process needed. Do not create a general economy or arbitrary executable callbacks.

Following the Money: Tarek and Sera can be visited in either order; Sera's 40-credit fee is explicitly confirmed and either paid once or fully advanced and offset against the 300 gross reward. Mercury requires the actual station berth and Nadia's evidence. Cinder-04 accepts only owned victory or accepted surrender. No NPC relocation or ordinary service changes. No later revelations.

## Milestones

1. Literal NPC scripts, structural validation, immutable lookup, tests (this change).
2. Campaign schema, cross-file reference validation, dependency graph and pure event/objective transition tests; settle interface with existing Story.
3. Trusted station event adapter and transactional persistence/rewards, with The Account Holder as the first vertical slice. Preserve all legacy gameplay and prove compatibility.
4. Mercury and Cinder-04; verify retry, station authority and multiplayer isolation; manual chapter playthrough.
5. Version-compatible reload/publication and authoring ergonomics only after stable behavior. DSL and graphical editor remain optional.

## Verification

From umbrella root: mix test apps/sunracer/test/sunracer/quest/loader_test.exs; then mix test and mix precommit. The new tests are pure ExUnit tests; an isolated run without database dependencies is also possible:

    elixir -r apps/sunracer/lib/sunracer/quest/definition.ex -r apps/sunracer/lib/sunracer/quest/registry.ex -r apps/sunracer/lib/sunracer/quest/loader.ex -e 'ExUnit.start(); Code.require_file("apps/sunracer/test/sunracer/quest/loader_test.exs")'

No test execution claimed in the editing environment (Elixir/Mix unavailable). No gameplay/manual verification or deployment in this milestone.
