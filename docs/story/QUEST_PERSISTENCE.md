# Quest engine persistence — milestone 3A design

**Status:** Milestone 2B passed the owner's quest tests and umbrella regression suite. Milestone 3A code and migration are committed using the owner-generated timestamp 20261203022850. Owner reports everything passes following the local migration/test instructions; exact migration output, suite counts and precommit status were not supplied. Not deployed. Existing Story, Core and reward behavior are unchanged.

## Storage

Use a separate personal mission instance table (quest_instances) instead of overloading the 1–10 step story_progress rows. Keep the current story_progress rows and Story module authoritative for First Run and Leaked Routes. A quest instance is not yet an additional legacy chapter row.

Implemented initial table contract:

- user_id: required foreign key to player_accounts, following existing account deletion convention.
- mission_id: stable nonempty string; unique together with user_id, independent of definition revision.
- revision: positive integer, pins the accepted definition.
- status: active or completed; absent row means available, subject to eligibility.
- scope_kind and scope_id: persisted geographic scope (initial campaign uses system/SOL); scope is server selected, not supplied by the client.
- data: JSON-compatible map for completed objective IDs, evidence keys, funding decisions and successfully consumed event IDs; encode atoms with explicit allowlisted strings and sets as lists. Reject invalid or incompatible rows, never silently reset them.
- accepted_at and completed_at: server timestamps; completion immutable once settled.
- timestamps: UTC microsecond convention.

No persistent row or effect on offer, preview, decline or ineligible interaction. Use the database uniqueness constraint as a final defence against duplicate acceptance. This is deliberately a personal-only table; do not design world or party ownership via nullable foreign keys until their storage and contribution rules have been reviewed. Future shared event instances can use separate tables and contracts.

Reuse Sunracer.Story.Reward and its unique user_id/reward_id constraint for mission payouts. Record reward_id equal to mission_id; credits is the actual credited amount. Details contain chapter, definition revision, gross credits, advance offset, credited amount and itemized funding paths. For M1 direct debit, receipt credits=300; for advance, credits=260. Persist the fee/funding decision with objective completion, not as a second reward receipt. No migration to existing reward rows.

## Transaction boundary and compatibility

Legacy Sunracer.Story.record_leaked_routes locks the pilot's prologue row before checking eligibility, mutating chapter progress or updating player_accounts. Preserve that order when the new engine reads legacy prerequisites or settles credits; inspect other account writers and audit lock order before runtime wiring.

Implemented internal settlement sequence, never callable from raw client events:

1. Resolve a validated, revision-pinned mission from the registry and an Event from a trusted station adapter. No arbitrary caller-provided content or account facts at the public boundary.
2. Begin Repo.transaction. Acquire the existing prologue row lock first, then read/lock the completed prerequisite chapter, then the player account and quest instance in a consistent order. Missing account or required prior row fails closed. Do not create a prologue row just to accept a later quest.
3. Restore the active/completed instance or construct an available state if absent. Verify identity, revision and scope. For acceptance, obtain chapter step 10, skipped=false, all evidence flags and required reward receipts from the database. For fee confirmation, read the account's current nonnegative balance while locked.
4. Run the pure Engine.apply/4. For ignored results, perform no progress write or economic effect. For a successful result, persist the updated instance including event ID and funding decisions; settle only the supported effect intents in the same transaction.
5. Debit 40 only if the locked account has sufficient credits (guard the update against insufficient balance). Otherwise record the full Helios advance without debit. No partial debit. Reward insertion must succeed once under the existing unique receipt key, then credit the computed amount. An unexpected existing reward receipt alongside incomplete state is an inconsistency, not a reason to credit again or fabricate completion; fail closed and investigate. Any write failure rolls back progress and money together.
6. Publish HUD/dialogue/receipt only after commit. Do not emit completion or success messages from an uncommitted transaction. On reconnect, read current state/receipt without replaying effects.

A state update plus credits plus reward receipt is one database transaction. The pure engine's processed IDs alone do not protect against concurrent workers; row locks, stable instance identity and the receipt constraint are required. No per-player GenServer or extra database dependency needed.

## Integration order and test gate

1. Generate an Ecto migration using the repository's Mix task, in the sunracer app; review timestamp and account FK convention. Add schema and strict JSON-compatible state codec, round-trip tests and database constraints.
2. Implement internal settlement adapter with the existing Repo and Reward schema, no Phoenix/World wiring. Test both fee paths and boundary balances (0, 39, 40), invalid prerequisites, partial failure rollback, repeated acceptance, replay across reload, inconsistent existing receipt and no duplicate payouts. Add actual concurrency tests using separate database connections where practical; single sandbox connection does not demonstrate race safety.
3. Inspect actual station talk/acceptance/confirmation paths, bind actions to authenticated sessions and exact station/room/range, require offer/fee context, expose only eligible topics, and emit committed state. A valid Event struct is not authorization. Legacy First Run and Leaked Routes continue on existing paths. No new shared world events yet.
4. Run quest tests, full umbrella suite, mix precommit, and a manual Account Holder playthrough with both funding paths and reconnect. Validate the chapter HUD and sequence before enabling Mission 2.

Local migration generation (from repository root):

    cd apps/sunracer
    mix ecto.gen.migration create_quest_instances

The owner generated 20261203022850_create_quest_instances.exs locally; the branch now contains the populated version at that exact path. Back up the local untracked blank migration before pulling. Run mix ecto.migrate in apps/sunracer for the development database and mix test apps/sunracer/test/sunracer/quest from umbrella root for the test migration and test suite. Expected 38 quest tests (28 previously reported passing plus 10 new persistence tests). Then run mix test and mix precommit. No local migration or test execution claimed in the editing environment. FK deletion uses delete_all for owned mission instances; compare with account deletion conventions during review. The current implementation has an internal trusted-index API only, no post-commit publication, and no independent-connection concurrency test yet. The rollback test exercises an enclosing transaction. All live station authority checks, actual gameplay, lock-order audit of other writers and deployment remain pending.

Milestone 3A owner-reported verification passed. Milestone 3B1 adds a pure dialogue projection and canonical Core station_id; live mutation, independent-connection concurrency tests and the other-writer lock-order audit remain pending.

Milestone 3B2 wires the authenticated development-only station adapter. Successful dialogue effects are returned after the persistence call commits; Core proximity is a point-in-time observation, not held across database settlement. Seven adapter tests and one negative channel test added; no local execution claimed. Main story HUD, independent DB concurrency and full writer lock-order audit remain pending. See QUEST_ENGINE.md for activation and verification.

Owner manual verification: direct payment 1,700 -> 1,660 -> 1,960 credits, post-reboot balance unchanged and Juno does not reoffer M1. Presentation now reads persisted state and actual reward receipt; no storage changes. Manual advance and independent-connection concurrency checks remain pending. HUD/dialogue fixes require local retest.
