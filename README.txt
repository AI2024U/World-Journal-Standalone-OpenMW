WORLD JOURNAL - STANDALONE OPENMW 0.52 - P36 QUEST COVERAGE CORRECTION - PRIVATE TEST CANDIDATE

Requires stock OpenMW 0.52, Morrowind.esm, Tribunal.esm and Bloodmoon.esm.
No RedSun, Divinity Orbis, custom engine, or other mod required by the scripts.

Install in a separate test data directory. Extract Data to that directory (or merge its contents into an existing mod directory). In OpenMW Launcher, add the extracted Data directory and enable WorldJournal.omwscripts after the three masters. Disable any older World Journal script manifest; never enable both. Back up saves before upgrading. This package retains the original script path for migration, but stock-engine save migration has not been tested.

Open using the native Journal binding (J by default), M for map, Y + Select/View or F10 fallback. Hold X to track, hold Y for map. Stock port uses a readied weapon/spell gate, not an exact native combat check. No native quest-cap enforcement, reward system or other HUD integration. Quest data is read only.

Includes 91 native base-game local maps, the red exclamation mark and Misty Fog system, and the original three-master audit registry (758 journal IDs, 3357 effective stages, 3357 journal INFO IDs). The journal reads the player's real recorded history and current native stage through the stock API. Any recorded active quest can be tracked; the ten-row display is pagination, not a quest limit. No future journal text is exposed.

P36: Match recorded INFO ID to current stage before placing a clue. World-area fog and exclamation marks remain for geographical evidence. Solstheim locations with verified coordinates receive a labeled coordinate inset (not native terrain artwork). Mournhold/named interior, multiple-location and unlocated clues receive a visible red exclamation mark and recorded clue card, rather than a false world-map location. The player can read full recorded quest history. Two ambiguous 'Arrow' matches are excluded from automatic geographical placement.

Coverage is not complete geographical coverage: original audit contained 714 world-area rows, 61 named interior rows and 2582 unresolved/ambiguous rows. P36 accepts 712 of those coordinate rows (653 Vvardenfell, 59 Solstheim), and all 61 named-location rows in synthetic clue fixtures. Additional existing reviewed clues and runtime name matches may resolve some remaining stages. These are area clues, not verified NPC destinations. Native Solstheim and Mournhold maps and comprehensive per-stage destination review are still missing. Base-game English place names are used. No location is invented for a quest that has no clear geographical evidence.

Verification: 30620 offline assertions using the original registry, synthetic journal fixtures, and data-module/atlas checks; Lua syntax checks; all 144 PNGs checked and unchanged; all 91 atlas references verified; ZIP CRC checked. Stock OpenMW 0.52 gameplay and save migration not yet verified. Redistribution rights for inherited assets have not been independently confirmed. PRIVATE TEST ONLY until those checks are complete. No game masters, BSA, executable, private logs or machine paths included.
