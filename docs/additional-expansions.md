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
