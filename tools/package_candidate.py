#!/usr/bin/env python3
"""Structural archive checks only. No gameplay or rights certification."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
root = Path(__file__).resolve().parent.parent
import subprocess, sys
subprocess.run([sys.executable, str(root/'tools/build_city_r36.py'), str(root)], check=True)
files = sorted(p for p in (root / 'Data').rglob('*') if p.is_file())
assert files and (root / 'Data/WorldJournal.omwscripts').is_file()
assert (root / 'Data/scripts/xb77/world_journal/player.lua').is_file()
allowed = {'.lua', '.omwscripts', '.png', '.wav'}
assert all(not p.is_symlink() and (p.suffix.lower() in allowed or p == root / 'Data/XB77_Quest_Rewards.esm') and '%' not in p.relative_to(root).as_posix() for p in files)
paths = [p.relative_to(root).as_posix() for p in files]
assert len(paths) == len(set(x.casefold() for x in paths))
assert all((root / 'demos' / n).is_file() for n in ('World_Journal_01_Quest_Tracking.gif','World_Journal_02_Misty_Fog.gif','World_Journal_03_Local_Maps.gif'))
assert len(list((root/'Data/textures/xb77/world_journal/local_atlas_p34').glob('area_*.png'))) == 91
out = root / 'dist/World_Journal_Standalone_Candidate.zip'
out.parent.mkdir(exist_ok=True)
upgrade = [root/'Upgrade/WorldJournal_Upgrade.cfg', root/'Upgrade/README.txt', root/'Upgrade/R3_README.txt']
assert all(p.is_file() for p in upgrade)
assert (root/'Data/WorldJournal.omwscripts').read_text().strip() == 'PLAYER: scripts/xb77/world_journal/player.lua'
assert (root/'Data/XB77_Quest_Rewards.omwscripts').read_text().splitlines() == ['GLOBAL: scripts/xb77/quest_rewards/global.lua', 'PLAYER: scripts/xb77/quest_rewards/player.lua']
with ZipFile(out, 'w', ZIP_DEFLATED, compresslevel=6) as z:
    for p in files + [root/'README.txt', root/'QUEST_COVERAGE.txt'] + upgrade:
        z.write(p, p.relative_to(root).as_posix())
with ZipFile(out) as z:
    assert z.testzip() is None
    assert len(z.namelist()) == len(files)+2+len(upgrade)
print(f'Validated {len(files)} mod files; candidate ZIP {out.stat().st_size} bytes. Gameplay not tested.')
