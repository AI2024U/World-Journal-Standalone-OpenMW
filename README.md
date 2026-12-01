# World Journal — Standalone OpenMW

P36 user-confirmed working baseline. A self-contained journal and exploration mod for stock OpenMW 0.52, using original Morrowind game data. No RedSun, Divinity Orbis UI, custom engine or additional mod is required by the scripts.

## Requirements
- OpenMW 0.52
- Morrowind.esm, Tribunal.esm, Bloodmoon.esm (original game and both expansions, supplied by the player)

## Installation
Register the `Data` directory in OpenMW Launcher and enable `WorldJournal.omwscripts` after the three masters. Disable older World Journal manifests and back up saves before upgrading. See [installation and compatibility details](README.txt).

## Visual demonstrations
These edited promotional demonstrations use original recorded RedSun gameplay and P35 screenshots; they are not new standalone P36 gameplay verification. No AI-generated imagery was used to produce these GIFs.

### Quest tracking
![Quest tracking](demos/World_Journal_01_Quest_Tracking.gif)

### Misty Fog
![Misty Fog](demos/World_Journal_02_Misty_Fog.gif)

### Local maps
![Local maps](demos/World_Journal_03_Local_Maps.gif)

## Coverage and release status
758 original journal IDs, 3,357 stages, 91 native base-game local maps. 712 coordinate rows accepted in synthetic P36 fixtures, 61 named location rows; the original audit reported 2,582 unresolved or ambiguous stages. No invented geographical pins. Solstheim has a coordinate inset; native Solstheim and Mournhold maps remain outstanding. See [coverage](QUEST_COVERAGE.txt) and [continuity](CONTINUITY.md).

The author reports successful P36 gameplay testing. Save migration, comprehensive geographical coverage and inherited asset redistribution permissions remain unverified. The packaging workflow creates a self-contained candidate ZIP from this repository without downloading anything from another mod repository. Demo GIFs are documentation, not installed game assets.
