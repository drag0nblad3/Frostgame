# Additional rulebook implementation

Source editions supplied by the project owner: Perilous Dark (2019), The Maze of Malcor (2018), The Frostgrave Folio (2017). Use original code, UI summaries and authored digital geometry; never bundle source PDFs or their illustrations. Keep Frostgrave 2e as the baseline. Register independently toggleable content; development packs remain locked until a playable slice is validated.

## Perilous Dark — first implementation batch
- pp. 7–15: scenario-scoped single-warband phase sequence, no solo initiative roll, high-threat creatures first (base Fight/Health; explicit scenario type override), remaining creatures by current Health, +2 Will for originally neutral creatures, and turn-end upkeep for the four listed limited-duration spells. The detailed rule says 1–10 expires while the summary reverses the roll; use the detailed rule consistently. The probabilities are identical.
- Solo encounters must not auto-win because only one warband stands; a scenario-specific victory policy must precede the generic fallback. No implicit twelve-turn cap. Explicit scenario limits and extraction policies are still required.
- Next: objective-specific exits, scripted spawns, treasure encumbrance exceptions, creature movement priority including single-contact caster pursuit, scenario-specific XP and treasure, then Writhing Fumes, Isher's Weapon Shop, The Dog Days, The Reavers' Crypt, The Warrens, Hunting Ground, The Doorway, Fire and Ash, The Vaults, Dungeons Deep. Room and dungeon reveal systems follow the common scenario hooks. Cooperative mode deferred; solo uses a full normal 2e roster.

## The Maze of Malcor
- pp. 7–13: audit prior-edition updates against 2e; do not reapply changes to treasure, casting, scrolls, stat rolls or experience already superseded by 2e. Separate optional economy and experienced-wizard options.
- pp. 16–46: twelve ordered Collegium scenarios; first six competitive, latter six special antagonists. Implement Relic Room case movement/search outcomes, Great Hall school modifiers/food hazard, Aviary live objective, Furnace heat and push, then gondolas, remaining encounters, shades and Wraith. No fake playable maps.
- pp. 48–61: Pentangle schools are discoveries, not default wizard creation schools. Add learned spell and grimoire support, shade-specific AI and counterplay. Then treasure, base resources and bestiary.

## The Frostgrave Folio
- Five three-scenario stories: Hunt for the Golem, Sellsword, Dark Alchemy, Arcane Locations, Ravages of Time.
- pp. 18–21: captain requires unique roster slot, initial stat choice, equipment/capacity rules, two chosen tricks with timing and once-per-game tracking, Soldier-phase group activation, independent XP/levels and advancement, survival and permanent injuries, share of incoming gold. Implement as a unified soldier extension; no incomplete hire button.
- Dark Alchemy needs restricted expedition selection, no rival warband, authored extraction and escalating threats; share solo objective infrastructure without automatically applying Perilous Dark rules. Other mini-campaigns require scenario-specific rewards, persistent campaign flags and creatures.
- Reconcile duplicate shared creature IDs across books (e.g. Foulhorn, Nullman, Starfire Elemental) with OR ownership or canonical core variants, not duplicate definitions or compulsory simultaneous packs.

## Verification
Unit fixtures exercise the solo phase sequence, content isolation, Will, expiration and locked packs. Real scenarios, art, reward integration, campaign selection, playtesting and mobile verification remain outstanding. No pack is advertised playable in this batch.

## Batch 2 — Writhing Fumes development encounter
- Reusable gate tests and legal spawn placement. Door coordinates, contact/exit radius and ruin layout are digital geometry choices. Thirty-inch table, five X-pattern markers (diagonal positions snapped to grid), two starting treasures, five large snakes and two Ballista II. Solo reinforcement table uses one d20 each completed turn and no pickup encounters. The roll groups include the cooperative-only 21–25 results for future use; coop remains disabled.
- Gate validation, replayed UI command, exit check, assisted Fight roll, no carrying slowdown, correct completion and unresolved loot loss; no generic last-band victory.
- Ballista's +2 missile damage, ammo exhaustion, knockback using existing forced relocation; vapour snake missile cap, mind-control immunity, ignition on specified spell shots and flaming contact at enemy activation. Entry-contact fire, all alternative direct-damage routes, exact knockback obstruction behavior, full bespoke creature art and spell suppression tests remain to be verified/completed. Caster-seeking and multi-contact avoidance remain unfinished.
- Campaign XP override uses the normal settlement path; escaped campaign members count, not temporary summons. Core 2e XP cap retained. Actual campaign roster deployment and selection need integration before unlocking the pack.
- Batch 1 CI passed 842 unit tests, movement comparison and scenario simulations; roster smoke continues to fail on existing main. Batch 2 test fixtures are new and not yet executed.

## Batch 3 — Isher's Weapon Shop
Paired simultaneous lock occupancy is checked at the start of each turn, without an action or extra roll. Hidden treasure has stable IDs and reveal events. Entry door is the only exit. Authored gnoll variants reuse 2e soldier definitions as specified by the book, and Borock has a 12-inch gnoll damage aura, immunity and forced arrival by turn five (blocked spawn retries). Reinforcements use the correct four-point table and never duplicate Borock. The cabinet, lock marker positions and ruins are original digital geometry. Scenario XP uses its own objectives. Weapon exchange rewards, exact marker visuals, full campaign deployment, bespoke gnoll art and coop remain unfinished. Locked development pack.
