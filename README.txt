WORLD JOURNAL STANDALONE - R3.4 ACCEPTED BASELINE
OpenMW 0.52 | P36 World Journal + R3.4 Quest Rewards
Owner-confirmed gameplay test: 2026-12-01. Accepted Concept B.
Successful CI: https://github.com/AI2024U/World-Journal-Standalone-OpenMW/actions/runs/46647911078

INSTALL / UPGRADE
Back up saves and active configuration. Extract the Data directory to the existing World Journal mod directory and overwrite. For a new install, add Data as a data directory in OpenMW Launcher.
Keep Morrowind.esm, Tribunal.esm and Bloodmoon.esm first. Enable XB77_Quest_Rewards.esm, WorldJournal.omwscripts and XB77_Quest_Rewards.omwscripts once. Disable legacy World Journal priority and reward manifests; do not remove unrelated mods or reset saved receipts. See Upgrade/README.txt and Upgrade/WorldJournal_Upgrade.cfg for safe configuration merging.

R3.4
Collect XP Reward (N) appears beneath Luck in the reference centered Stats panel; a World Journal claim entry and F7 provide alternative recall routes. The bronze button uses the existing P23F texture and native thick frame when available, with outlined native menu glyphs and a gold pulse. The positionable overlay is not a native Stats child; right-click and arrows adjust placement for other layouts. No font binaries included. Three major skills and one minor skill, each 100 XP plus (5 + 2*(player level-1)) percent of the skill requirement; 200 gold per newly detected completed quest. Deferred XP remains queued. Existing previously paid or baselined quests are not automatically repaid.
The owner-provided recording shows Stats access, original picker, skill selection and return to gameplay. CI passed synthetic persistence, exclusivity, scaling, XP carryover and duplicate prevention. Comprehensive DLC gameplay, stock OpenMW layout and every save migration are not independently verified. Inherited asset redistribution rights have not been independently audited. No original game masters, executables, private logs, saves, personal paths or gameplay recordings included.
The earlier release remains available. R3.4 requires no RedSun executable changes or other mods.

--- Historical P36/R2 development notes ---
WORLD JOURNAL - STANDALONE OPENMW 0.52 - P36 QUEST COVERAGE CORRECTION - PRIVATE TEST CANDIDATE

Requires stock OpenMW 0.52, Morrowind.esm, Tribunal.esm and Bloodmoon.esm.
No RedSun, Divinity Orbis, custom engine, or other mod required by the scripts.

Install in a separate test data directory. Extract Data to that directory (or merge its contents into an existing mod directory). In OpenMW Launcher, add the extracted Data directory and enable WorldJournal.omwscripts after the three masters. Disable any older World Journal script manifest; never enable both. Back up saves before upgrading. This package retains the original script path for migration, but stock-engine save migration has not been tested.

Open using the native Journal binding (J by default), M for map, Y + Select/View or F10 fallback. Hold X to track, hold Y for map. Stock port uses a readied weapon/spell gate, not an exact native combat check. No native quest-cap enforcement, reward system or other HUD integration. Quest data is read only.

Includes 91 native base-game local maps, the red exclamation mark and Misty Fog system, and the original three-master audit registry (758 journal IDs, 3357 effective stages, 3357 journal INFO IDs). The journal reads the player's real recorded history and current native stage through the stock API. Any recorded active quest can be tracked; the ten-row display is pagination, not a quest limit. No future journal text is exposed.

P36: Match recorded INFO ID to current stage before placing a clue. World-area fog and exclamation marks remain for geographical evidence. Solstheim locations with verified coordinates receive a labeled coordinate inset (not native terrain artwork). Mournhold/named interior, multiple-location and unlocated clues receive a visible red exclamation mark and recorded clue card, rather than a false world-map location. The player can read full recorded quest history. Two ambiguous 'Arrow' matches are excluded from automatic geographical placement.

Coverage is not complete geographical coverage: original audit contained 714 world-area rows, 61 named interior rows and 2582 unresolved/ambiguous rows. P36 accepts 712 of those coordinate rows (653 Vvardenfell, 59 Solstheim), and all 61 named-location rows in synthetic clue fixtures. Additional existing reviewed clues and runtime name matches may resolve some remaining stages. These are area clues, not verified NPC destinations. Native Solstheim and Mournhold maps and comprehensive per-stage destination review are still missing. Base-game English place names are used. No location is invented for a quest that has no clear geographical evidence.

Verification: 30620 offline assertions using the original registry, synthetic journal fixtures, and data-module/atlas checks; Lua syntax checks; all 144 PNGs checked and unchanged; all 91 atlas references verified; ZIP CRC checked. Stock OpenMW 0.52 gameplay and save migration not yet verified. Redistribution rights for inherited assets have not been independently confirmed. PRIVATE TEST ONLY until those checks are complete. No game masters, BSA, executable, private logs or machine paths included.


OPTIONAL STANDALONE QUEST REWARDS R2
XB77 QUEST REWARDS R2 - ORIGINAL P23F PRESENTATION - TEST CANDIDATE
For R1 users: close OpenMW, back up save and data, merge Data into the existing standalone reward data directory. Keep the exact R1 ESM and manifest enabled, same filenames, and do not reset the reward ledger. Do not run legacy World Journal reward_global.lua / reward_player.lua registrations in parallel. P36 standalone WorldJournal.omwscripts remains unchanged. For new users enable Morrowind.esm, Tribunal.esm, Bloodmoon.esm, XB77_Quest_Rewards.esm and XB77_Quest_Rewards.omwscripts, alongside existing World Journal. Existing finished quests are baselined on first installation; missed past payouts require individual reconciliation. No exe change.
Original P23F menu, panel/button/focus textures, 13 golden celebration frames and horn recovered from RedSun. Only menu resource/module paths are changed to isolate them from World Journal updates. R1 global Lua and ESM are byte-identical. R2 player wrapper retains R1 queue, receipts, event names and script path, restores modal controller/mouse/keyboard handling and delays repeat celebration per quest. A/Enter selects, X/F9 confirms, B/Escape defers; the menu retries after 15 seconds when safe. Stock OpenMW uses the readied weapon/spell fallback, not complete combat detection. RedSun uses its native combat gate if available. No actual OpenMW R2 runtime test; verify one quest, popup and sound, four skill selections, gold, save/reload and DLC quests on a disposable save. Existing pending R1 rewards should remain available; actual migration not verified. No retroactive rewards. ESM master size placeholders unchanged from R1. No crash-atomic reward guarantee. Source asset redistribution permission not independently verified.


R3 CANDIDATE - PERSISTENT XP COLLECTION
Upgrade R2 in place. Back up a save and mod folder. Merge Data, overwrite scripts; keep the existing ESM and both manifests enabled. Do not reset receipts or register older reward scripts.
Dismissed rewards remain queued after save/reload; they no longer reopen every 15 seconds. New quest rewards can still open automatically. Open Stats and click the pulsing Collect XP Reward (N) button, or press F9 in Stats/gameplay. Controller cursor can click the button; verify on hardware. Stock OpenMW does not expose native Luck widget geometry. The button is a separately positioned overlay, not a native attribute row. Right-click it, use arrows to align below Luck, and right-click again to lock. Position is saved per character; default is approximate.
Each selected skill receives 100 flat XP plus (5+2*(character level-1)) percent of its current XP requirement. Rate is captured at claim start; old partly credited selections remain locked. Completed rewards are not paid again. Previously baselined quests are not retroactively paid. Native skill cap 100 retained; unused XP on capped skills is not transferable. Large awards are split across thresholds; allocation waits for observed stat changes. If an update is not observed, receipt stays pending rather than submitting a potentially duplicate chunk. Crash atomicity is not guaranteed. Gold remains 200. Original P23F assets unchanged. No executable change.
This is a candidate. Actual gameplay, positioning, native XP carryover and save migration are unverified.

R3 EXCLUSIVITY: Requires WorldJournal.omwscripts enabled. When World Journal is disabled, reward detection and claim UI are inactive; existing receipts are retained. This update belongs only to World-Journal-Standalone-OpenMW. Keep the existing separate ESM and reward manifest enabled alongside World Journal. No other mod is required or modified.
