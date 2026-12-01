WORLD JOURNAL P36 + QUEST REWARDS R2 - CLEAN UPGRADE

1. Exit OpenMW and its launcher. Back up saves, active openmw.cfg and previous mod folder.
2. Extract the Data directory to a dedicated World_Journal_Standalone_R2 folder. Do not delete mixed mod or game data directories. Replace all files in the dedicated R2 folder on subsequent updates.
3. Add its Data directory as the final data= entry in your active openmw.cfg, or place it last in the launcher's data directory list. Later data directories take precedence. If an explicit data-local folder contains conflicting assets, back up and remove those specific old copies or resolve the conflict first.
4. Merge WorldJournal_Upgrade.cfg into your existing configuration following its comments. Do NOT replace the entire configuration with this template. Keep the three original masters first. Enable the custom reward ESM once after them, and enable both current manifests once. Disable XB77_WorldJournal_Priority.omwscripts and any other known older reward registrations. Do not run legacy and R2 reward scripts together. The new WorldJournal.omwscripts replaces the old same-name manifest through data precedence.
5. Retain Quest Marker.esp if already loaded in an existing save. Do not enable it for a fresh standalone installation. The standalone P36 manifest does not register the old essential-marker renderer or priority watchdog. Keep unrelated data paths, mods, and settings unchanged.
6. Keep the existing R1/R2 ledger and script paths; do not reset storage. Load a backed-up save, test a new quest and original P23F horn, popup, selection and save/reload. Already finished quests are baselined at first install; no blanket retroactive awards.

No native executable changes. No personal paths, game masters, or save data in public package. R2 passed offline fixtures and packaging; actual OpenMW gameplay and migration still require testing. Original asset redistribution permissions have not been independently verified.
