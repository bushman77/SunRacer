# SunRacer — Research and technology

**Revision:** 0.1 · 2026-12-03  
**Status:** Owner approved developing this design direction. Proposed mechanics, content examples and balance require review before implementation. No technology, surface, construction or research gameplay is activated by this document.

**Related:** [Lore](LORE.md) · [Campaign](CAMPAIGN.md) · [Quest engine](QUEST_ENGINE.md) · [World events](WORLD_EVENTS.md) · [Persistence](QUEST_PERSISTENCE.md)

## 1. Design intent

Exploration produces knowledge. Knowledge enables technology. Technology expands civilization.

Research should create reasons to travel, observe, collect, cooperate and build. It must not become a universal experience bar, a login timer, a mandatory grind for every pilot, or a second campaign that all players must complete.

Humanity already has five centuries of interstellar history at the start of First Run. Players are not inventing basic spaceflight, electricity or habitats for the first time. They acquire access to established techniques, learn to reproduce and adapt them locally, and discover genuinely new applications where the lore permits. A basic licensed pilot retains existing ship functions and services without retroactive research requirements.

Research, fabrication, operation and legal authorization are different capabilities. A scientist can develop a design, a manufacturer can build it, a trader can distribute it, and a licensed operator can use it. Pilots may specialize or learn across disciplines. No permanent character class lock is proposed.

## 2. What actually advances research

| Input | Example activity | What it contributes |
| --- | --- | --- |
| Survey data | Scan a planet from orbit, map mineral deposits, monitor radiation | Observations tagged with source, environment and discipline |
| Physical samples | Recover ore, collect atmospheric samples with suitable equipment | Materials consumed by specific experiments |
| Engineering experience | Fabricate and instrument a prototype, conduct an approved trial | Verified test results, not repetitive crafting XP |
| Archives | Recover an existing design or purchase a technical reference | Knowledge or a project prerequisite, subject to access |
| Scientific expertise | Consult a researcher, work with an industrial laboratory | Project access, analysis, training and validation |

A project declares the evidence, samples, prerequisites, facility capabilities and validation steps it needs. Research Data (RD) is a proposed accounting unit for evidence credited within a discipline, not an interchangeable currency or tradable token. Typed evidence is more important than the numerical total; an astronomy scan cannot substitute for an experiment on seals.

A scanner records a verified observation. Repeating the same unchanged measurement must not mint unlimited progress. Distinct locations, conditions, specimens, verified improvements and specifically repeatable contracts may produce useful new evidence. Evidence definitions specify uniqueness and any repeatability rules. Credits and purchased samples may shorten collection work but do not bypass mandatory validation.

No time gate is necessary for the initial project. Later long-running experiments may have meaningful server-controlled processing time, if it reflects laboratory capacity, power, material consumption or logistics. Time alone cannot supply missing evidence or complete a required test.

### Core loop

1. Discover or obtain a research proposal.
2. Inspect requirements and choose to start it.
3. Acquire relevant observations, samples, technical documents or test results through gameplay.
4. Submit the required inputs at an authorized facility and conduct an experiment.
5. Validate the result and acquire the corresponding knowledge or blueprint entitlement.
6. Fabricate, purchase or commission suitable equipment; use it to access new opportunities.

Failure must be comprehensible and recoverable. The first implementation uses deterministic validation, not hidden random failure that consumes a player's entire investment. Experimental risk can be designed later with explicit costs and outcomes.

## 3. Research disciplines and dependency graph

Technologies form a directed acyclic graph (DAG), not a single linear leveling ladder. A node may require multiple prior technologies and a technology can contribute to several branches.

| Discipline | Example subjects |
| --- | --- |
| Engineering | Tools, fabrication, structural assembly, reliability |
| Materials science | Alloys, insulation, seals, radiation shielding |
| Energy systems | Solar generation, storage, distribution, reactors |
| Environmental science | Pressure, atmosphere, life support, radiation, thermal control |
| Survey and planetary science | Mapping, mineralogy, hazard measurement, site selection |
| Propulsion and navigation | Descent guidance, landing equipment, orbital operations |
| Automation and robotics | Mining machinery, maintenance, industrial control |
| Medicine and agriculture | Health systems and sustainable habitats |
| Defensive systems | Shields, defensive sensors and protective equipment |

Initial conceptual graph (identifiers illustrative):

| Technology ID | Prerequisites | Enables |
| --- | --- | --- |
| engineering.foundation | Existing introductory training or equivalent entitlement | Basic workshop methods |
| survey.planetary_basics | engineering.foundation | Survey instruments and site assessment |
| materials.structural_alloys | engineering.foundation | Structural components |
| energy.solar_power | engineering.foundation | Basic power modules |
| environment.life_support | engineering.foundation | Life-support equipment |
| construction.modular_assembly | materials.structural_alloys | Foundation and structural modules |
| construction.sealed_habitat | construction.modular_assembly, environment.life_support | Sealed habitat design |
| construction.basic_outpost | survey.planetary_basics, construction.sealed_habitat, energy.solar_power | Basic outpost construction kit |
| environment.thermal_protection | materials.structural_alloys, environment.life_support | Thermal protection modules |
| navigation.surface_landing | survey.planetary_basics, engineering.foundation | Landing qualification or equipment design |

The basic outpost is not automatically habitable on every world. Environmental compatibility, equipment ratings, site permissions, available construction resources and actual life-support capacity are checked independently. Additional technology may depend on these branches. Nothing in this graph overrides campaign travel restrictions or grants a new ship automatically.

## 4. Planetary accessibility

Geographic capability is a property of the celestial body and local region, separate from a player's learned technology, owned equipment and permission to enter/build. Research cannot change an ice giant into a rocky world.

| Body | Surface landing | Player construction | Representative environmental constraint |
| --- | --- | --- | --- |
| Mercury | Possible in designated regions | Conditional | Thermal extremes, radiation, vacuum |
| Venus | Possible with highly specialized capability | Conditional, late progression | Extreme heat, pressure and corrosive atmosphere |
| Earth | Possible in designated regions | Jurisdiction-controlled | Land use, permits and established settlements |
| Mars | Possible in designated regions | Conditional | Low pressure, dust, radiation, cold |
| Moon | Possible in designated regions | Conditional | Vacuum, dust, radiation, low gravity |
| Jupiter and Saturn | No solid-surface landing | No surface base | Atmospheric operations only with suitable technology |
| Uranus and Neptune | No solid-surface landing | No surface base | Specialized atmospheric or orbital operations |
| Pluto and rocky/icy moons | Possible where terrain and hazards permit | Conditional | Body-specific temperature, radiation, ice and gravity |

Orbital facilities remain a distinct future construction mode. Atmospheric harvesting is not equivalent to surface access and would need its own vehicle and safety rules. These are intended capability categories, not promises that every listed environment will be playable at launch.

Define a body/region capability catalog with stable IDs, surface availability, supported landing/construction modes, environmental profile, required equipment capabilities, legal restrictions and accessible transfer points. Reject unsupported actions server-side; explain the reason in the client before a pilot commits to travel or spends resources. Never advertise impossible landings merely because a player researched advanced propulsion.

## 5. Facilities, equipment and economic participation

- Established station laboratories provide early research services, potentially for an openly quoted fee. Green Starbase is a proposed initial access point, not an addition to the existing NPC roster in this design change.
- Shipboard laboratories require an installed module, sufficient power and appropriate analysis capability. Portable analysis cannot perform every industrial experiment.
- Player-owned laboratories and industrial workshops become possible after surface construction, facility operation and permission systems are implemented.
- A facility capability is distinct from a technology ID and from the facility's owner. The service checks real access, available capacity and operational status, not a client assertion.

Distinguish personal knowledge (nontransferable by default), blueprint entitlement (copying and transfer governed by its design), physical blueprint or license items (if implemented), and finished equipment. A buyer can use a commercially obtained item if they meet its operating, safety and jurisdictional requirements, without reproducing the manufacturer's entire research history.

A proposed first implementation uses nontransferable pilot research unlocks and ordinary server-authorized manufacturing or service purchase. Tradable blueprint licenses, royalties, guild ownership, player service contracts and public markets are deferred until a separate economy and permission design. Avoid a mandatory dependency on online specialists: NPC alternatives should provide essential baseline goods or services at published costs, while specialists can compete on convenience, efficiency or advanced options.

## 6. A first vertical slice: thermal protection

**Working project name:** Thermal Protection Systems. **Location:** an established laboratory, with Mercury orbital/forward-base evidence as a future source. This is an optional technical project proposal, not a new main-story mission and not a change to Orin Dask's existing role or dialogue.

Illustrative flow:

1. Obtain engineering/materials prerequisites (training or project entitlement).
2. Use a suitable scanner to acquire a distinct, verified Mercury thermal observation from an already accessible region.
3. Acquire an appropriate ore sample by permitted mining or purchase.
4. Submit the observation and sample to a materials laboratory; validate a thermal panel test.
5. Unlock the thermal protection design and display it in the research journal.
6. Fabricate or commission a rated protection module once the fabrication service exists.

This deliberately starts without a surface landing or a player base. An orbital survey and existing station service can demonstrate meaningful research, persistence and entitlement before the surface engine is ready. Later, a habitat can require the relevant module rating alongside actual structural, power and life-support components. A blueprint alone never authorizes a Mercury landing.

Use the existing Mercury forward base only within its established accessibility and services; adding a laboratory or new NPC is a separate authored change. The first playable project must not leak future campaign revelations or bypass Leaked Routes / Following the Money sequencing.

## 7. Declarative content and engine boundaries

Proposed file layout, separate from the current quest loader:

    apps/sunracer/priv/
      quests/
      technology/
        engineering/
        materials/
        energy/
        environmental/
        construction/
        navigation/
      research_projects/
      blueprints/
      resources/
      world_capabilities/

Each root has a specific schema and loader. Files contain literal maps, not executable Elixir. Use existing atoms only for schema keys and bounded string identifiers for content. Validate IDs, graph acyclicity, exact reference types, ownership compatibility, known effects, bounded numbers, facility references and unlock targets as a complete candidate before publishing. Reject ambiguous definitions and unsupported features, preserving the last valid catalog. Do not add these maps to the existing NPC discovery root.

Illustrative definition, not executable or accepted by the current loader:

```elixir
%{
  id: "environment.thermal_protection",
  revision: 1,
  name: "Thermal Protection Systems",
  discipline: "materials_science",
  prerequisites: [
    "materials.structural_alloys",
    "environment.life_support"
  ],
  project: "research.thermal_panel_validation",
  unlocks: ["blueprint.thermal_protection_module"]
}
```

An associated project could require:

```elixir
%{
  id: "research.thermal_panel_validation",
  revision: 1,
  technology: "environment.thermal_protection",
  facility: "materials_laboratory",
  evidence: [
    %{kind: "thermal_observation", target: "sol:mercury", quantity: 1}
  ],
  samples: [
    %{resource: "titanium_ore", quantity: 20}
  ],
  validation: "thermal_panel_test"
}
```

The sample ID, quantity, facility, test and unlock names are placeholders for reviewed content and economy balance. No global RD threshold is imposed here. Evidence, resource and test references must resolve against implemented producers before a project becomes available. No arbitrary function calls or content-defined database writes.

Potential boundaries, not existing modules:

- **Core:** server-authoritative simulation, scanning, sample collection, proximity, region access and environment facts.
- **Sunracer.Research:** project lifecycle, eligibility, evidence matching and pure progression decisions.
- **Persistence/Inventory/Economy:** authoritative ownership, atomic input consumption, entitlement and receipt settlement, durable event publication.
- **Technology catalog:** validated immutable definitions and prerequisite indexes.
- **Quest/event scripting:** NPC offers and requested actions; research can consume verified quest receipts or other committed gameplay facts and publish a completion fact. Scripts do not award unverified research or directly execute economic effects.
- **SunracerWeb / Tauri:** technology graph, research journal, requirements, facility interface, and presentation of server results.

Research must also function independently of a campaign. A pilot may initiate a legitimate facility project without receiving a quest, while an authored NPC can introduce or request that same project. This follows the desired entity-driven scripting architecture, but does not require arbitrary NPC code execution.

## 8. Persistence, lifecycle and correctness

The first ownership mode is personal. A definition ID is stable independently of revision; a pilot's technology unlock is once-only. Suggested durable records: technology entitlements; research project instances; evidence provenance and consumption/credit receipts; sample reservation or consumption receipts; validated test results. Exact schemas are deferred until the implementation milestone.

Project lifecycle: discoverable/available (derived) -> active -> ready_for_validation -> completed. Pause/cancellation, facility loss, expiration and refunds require deliberate rules before they can be enabled. No background-only progress or client-provided elapsed time. The first slice can complete with no timer. Later time-based processing uses durable server deadlines and idempotent recovery, not client clocks or unbounded timers per pilot.

Pin active project requirements to an immutable definition revision or use explicit reviewed migrations. Never silently reset progress, change already paid inputs, duplicate an entitlement or invalidate previously lawful equipment operation after content edits. Retain historical receipts. A completed unlock stays completed unless a separately reviewed administrative correction is necessary.

Use trusted gameplay facts with server-issued IDs, source, actor/owner, scope and relevant object identity. A consumed observation may contribute only as explicitly permitted by its authored policy; a project cannot manufacture its own proof. Unique constraints and transactional locks prevent double credit, double sample spending and repeated unlocks across reconnects or concurrent requests. Derive an inventory/account lock order from the existing writers before adding transactions. Do not hold simulation processes waiting for database operations. Publish events only after commit, with a durable outbox where retry is needed. Clients never supply arbitrary evidence, progress, samples, facility authority or entitlement.

Bound evidence matching and avoid dispatch on every physics tick. Project inputs and effects must be inspectable for debugging; structured diagnostics should distinguish missing prerequisites, evidence, resources, facility or incompatible content without logging private data unnecessarily.

## 9. Surface and construction integration

Build a reusable on-foot controller rather than a starbase-only controller: responsive local camera and visual prediction, server reconciliation, collision, input lifecycle and verified interaction range. Proposed walking/sprinting speeds are tuning targets only. Preserve authoritative movement and existing station services.

The owner-approved passenger-taxi direction is detailed in [PLANETARY_TRANSIT.md](PLANETARY_TRANSIT.md): personal ships remain berthed at orbital forward bases, while a dedicated service transfers pilots to approved surface regions without weakening the existing lethal planetary collision rule. The transit design separates pilot location from ship location and defines the return/recovery contract.

Surface regions can be independently supervised simulation maps with terrain, spawn points and environmental data. Start with a bounded landing region and explicit orbit/surface transfer. Do not require seamless planetary descent, entire planet terrain generation or a higher global space simulation tick rate. Each transition verifies the relevant transport and passenger capabilities, pilot eligibility, target/body rules and durable session ownership; a pilot cannot exist simultaneously in mutually exclusive regions or duplicate a ship/cargo by transferring.

A base construction loop could include site survey, claim authorization, material delivery, foundation, habitat, power, life support, machinery and production. Base structures must be durable world entities with stable identity, validated collision placement, ownership, access permissions, storage and operational state. Require atomic resource settlement and server-verified placement; reject overlapping claims/structures and impossible environments. Preserve offline bases and inventories across restarts; any future power consumption or decay while offline requires explicit design. No claim, construction, territory or survival mechanics are implemented by this proposal.

## 10. Delivery milestones and verification gates

| Stage | Scope | Gate |
| --- | --- | --- |
| 0 | This design and owner review | Agree progression model, first project and licensing policy |
| 1 | Technology and project definitions, DAG and reference validation | Reject invalid/cyclic content; no runtime activation |
| 2 | Pure research transitions, durable evidence and unlock settlement | Replay, concurrency, insufficient resources, reconnect and content revision tests |
| 3 | One optional laboratory project and research journal | Actual pilot obtains relevant evidence, spends inputs once, receives one unlock, reconnects successfully |
| 4 | Reusable character movement and bounded surface transfer | Existing station services, movement security, capability denial and transfer recovery verified |
| 5 | One explorable solid-body region and one usable technology-dependent item | Manual surface playthrough, hazards and equipment compatibility verified |
| 6 | Personal base claim, construction and operational habitat | Collision, permission, inventory, power and restart tests |
| Later | Specialized labs, player economy, guild industry, additional worlds | Separate reviewed designs and balancing |

Stages 1–3 can be designed without landing support. Work on the on-foot controller and entity event dispatcher is foundational and may occur before or alongside research; do not start new runtime systems until the current quest review regression gate is satisfied and the owner approves the next implementation milestone. Keep the existing main campaign order unchanged. The Mercury Ledger remains pending, and the current quest work is not replaced by this proposal.

Minimum eventual acceptance tests: invalid references and cycles; exact typed evidence; duplicate and out-of-scope facts; missing prerequisites, facilities or authority; atomic failure and concurrent requests; stable completed unlocks across compatible content edits and reconnect; actual item operation separate from knowledge; no unauthorized landings or construction; existing spaceflight, inventory, station and campaign regressions. Every activated feature needs a real desktop playthrough, plus the umbrella and relevant client suites.

## 11. Decisions still open

- Final discipline names, project prerequisites, item IDs and balancing quantities.
- Whether numeric RD is useful beyond project-specific evidence; defer universal currency, XP conversions and passive research.
- Facility fees, capacity, processing time and refunds.
- Exact blueprint transfer/licensing policy, NPC service prices and player market rules.
- Which solid-body landing region becomes the first surface vertical slice; Earth has been selected as the first passenger route; the exact Earth landing site is still open. Mercury remains a candidate for later thermal research.
- Ground movement, hazard simulation, land claim and offline base policies need their own design reviews.

**Implementation status:** documentation only. No schema migration, code, test cases, NPC, technology unlock, new surface, quest reward or deployment has been created. No gameplay verification claimed. Repository test commands are subject to toolchain availability; see the milestone entries in the roadmap and changelog.
