# Standalone continuity — P36

- Preserve the P36 original data files; any subsequent code change requires explicit testing.
- Required runtime: stock OpenMW 0.52 and the original Morrowind, Tribunal and Bloodmoon masters. No external mods, custom executable, private paths, saves, settings or credentials.
- Preserve script path `scripts/xb77/world_journal/player.lua` and manifest `WorldJournal.omwscripts` for migration. Migration itself remains unverified on stock OpenMW.
- Keep single-primary tracking, red exclamation marks, Misty Fog, recorded-stage matching, pagination, native maps and existing controls. Use the real recorded journal and read-only APIs. Never invent an objective coordinate or mutate original quest progression.
- No AI-generated game imagery; retain genuine map renders and recorded gameplay. Demo footage is edited from RedSun/P35 and must not be labeled as standalone P36 gameplay proof.
- No percent symbols in package names or paths. Do not bundle other mods, ESMs, BSAs, executables or machine-specific data. No paid builds without authorization.
- Release blockers: record the author's successful P36 test and verify broader stock 0.52 compatibility, save migration, expansion map coverage, unresolved stage handling, and redistribution permissions. A passing archive build does not certify gameplay. Repository is public at the author's direction; asset redistribution permissions remain unverified.
- Build only from files in this repository. The manual packaging workflow outputs one candidate mod ZIP excluding demos and developer files.
