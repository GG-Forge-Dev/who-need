# WhoNeed

[Español](README.es.md)

Addon for WoW Forever (client 1.60, Interface 16001), made by [GG Forge](https://gg-forge.com/en/?ref=whoneed). In English, Spanish and Portuguese.

A thin bar under each of the game's loot roll windows shows who is winning or who won with what roll; click it to open the list of every player with their choice (Main spec, Off-spec, Transmog, Greed or Pass), roll and class. It reads the game's own loot history and never touches the game's loot windows, so it does not clash with UI addons and never leaves a dead zone where you cannot click or turn the camera.

## Usage
- `/whoneed` or the minimap icon: settings.
- `/whoneed move`: drag the panel; again to lock it (locked, it ignores the mouse).
- `/whoneed test`: a sample roll, to see and place the panel.
- `/whoneed reset`: panel back to its place.
- `/whoneed minimap`: show or hide the minimap icon.
- `/whoneed debug`: print what the game reports for each roll (for testing).

## Lightweight
About 30 KB zipped. It only works when the game reports a change in a roll: no background timers, and the panel is created with the first roll.

## Development
```
cd tools && npm ci && cd ..
node tools/check.js
node tools/test.js
```
Releases are published to CurseForge and Wago by pushing a `vX.Y.Z` tag (see `docs/publicar.md`).
