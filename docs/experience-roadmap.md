# Experience-first roadmap

Preserve standard Frostgrave rules, use the same controllers and floor-aware legality for every board, and never automate spending limited resources or skip a random outcome. Prioritize reducing friction on Android and rewarding tactical decisions. All estimates and prioritization are development choices, not rule changes. No APK builds without an explicit request.

## 1 — Tactical control and decision clarity
- Initial implementation in this branch: tap eligible enemies or collectable treasure from ordinary movement mode to preview an action; camera-only cycling through eligible figures; one-button approach toward visible treasure using existing legal movement candidates.
- Implemented in pass 2: initial opposed-roll odds, mean damage and lethal-damage chances using all 400 d20 pairs and shared combat resolution; current weapons, before later reactions or shields, conditional on the selected target for shots into combat. Spellbook already estimates casting odds.
- Implemented in pass 2: on-demand physical line-of-sight preview at a proposed movement destination, limited to currently detectable enemies; does not perform extra sight queries while dragging.
- Implemented in pass 3: local engagement, scenario-permitted boundary and nearby cover-terrain suggestions, grouped under Maneuvers; no additional routing searches. Distant exit and enemy suggestions are geometric rather than full-route promises. Pass 5: on-demand potential melee/ranged threat labels and proximity lines at current or draft positions, restricted to detectable opponents and selected floors. A cyan start ring preserves the original movement position. Threats are advisory; no exhaustive reach or spell-threat forecasts.
- Implemented in pass 3: conditional ordinary move + fight, shoot or collect, with explicit selection and reauthorization after movement animation. Stops on any extra event, changed RNG, displacement, invalid target or pending reaction. Spell follow-ups still planned.
- Implemented in pass 4: multi-member destination intentions during the group movement pass. Intentions retain floor identity and are revalidated on activation; each actual move requires confirmation.
- Implemented in pass 4: per-figure battle-local standing orders (escort, retrieve/extract treasure, guard, engage, cover), independent of soldier type. Follow Order produces a single normal legal-action preview; manual overrides remain available. Full automated delegation and persistence across battles/checkpoints remain planned.
- Implemented in pass 2: minimum useful empowerment/resistance selection when success is attainable, without automatic consumption of health or items. More smart prompts still planned.

## 2 — Readability and pacing
- Pass 5: player-owned readiness and tactical condition labels at settled action boundaries, toggleable in battle commands. Fixed floor selector synchronization and climbing filter persistence. Pass 6: free two-point ruler on flat or layered supports; shows straight, horizontal and signed vertical distance. More camera/floor outlines remain planned.
- Pass 5: Review last action jumps into the existing recorded journal, skipping housekeeping events. Pass 6: side scores distinguish carried loot from banked loot; well drinkers, tower visitors and disc travellers are tracked in the scenario header.
- Pass 6: optional Adaptive playback alongside Normal/Fast/Cinematic speeds, speeding ordinary movement and lingering over consequential combat and discoveries. Pass 7: optional event-grounded dramatic headlines; scenario-specific snowfall, wind, indoor dust, ash and magical motes use one existing capped emitter and slow deterministic direction updates. Performance mode disables particles. No simulation or RNG changes.
- Continue expressive non-optimal AI behavior with independent character tendencies rather than fixed personality by soldier type.

## 3 — Persistent campaigns
- Pass 9: recruit stat and cost comparison with weapon/trait details, recruitment affordability and eligibility; before/after equipment transfers preview real assignment rules on a copy of the save; named recipients and post-purchase gold. Linked preparation checklist distinguishes actual blockers from optional reviews and prioritizes unresolved reward choices. Pass 10: contextual spell combinations in draft, battle and advancement spellbooks; consistent casting odds including demon exceptions; searchable field guide with action-context entry points and tactical-control explanations. Pass 11: six named reusable starting-roster templates per save slot, loaded only into the unsaved workshop draft; settled-action expedition autosaves coalesced to a minimum 1.8-second interval, serialized by a single isolated worker with atomic replacement and full rule/event/command history but 24 replay frames. Pause flushes the latest safe checkpoint; transitions and settlement join the writer. Manual saves remain separate and retain full replay history.
- Pass 8: stable default names and optional per-member renaming, deployment and snapshot labels, individual participation/takedown/pickup/knockout counters, and an 80-entry settled-expedition chronicle in headquarters. Older campaign and battle saves tolerate missing identity/history fields. Career counters begin when this update is used; reward choice totals are settlement-time snapshots. Appearance, scars and nicknames remain planned.
- Recurring AI rival warbands with persistent injuries, treasure and advancement; use ordinary rules and keep it optional.
- Visual evolving headquarters, campaign city map with discovered locations, and illustrated artifact/creature/spell collection.

## 4 — Additional modes
- Training sandbox, authored tactical challenges, local hotseat multiplayer with correct human reaction ownership and turn handoff.

Excluded at user's request: custom campaign mode, scenario editor, physical dice presentation.

## Verification
Test flat and layered battles, pending reaction and group choices, floor filtering, movement performance on the quarter-inch lattice, save migration, no extra RNG use in previews, Android input/visibility, and rule fidelity. Use existing CI and device testing before merging changes.
