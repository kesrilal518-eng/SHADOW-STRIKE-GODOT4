# SHADOW STRIKE 3D — Godot 4.3

Playable tactical 3D battlefield. **Real GLB models are instanced in the main scene** (soldiers, jeep, factory, house), not left unused in a folder.

## Features

- Real GLB assets (infantry with animations, military 4x4, buildings)
- FPS player: WASD, mouse look, jump, sprint, raycast shooting, ammo, health
- Enemy AI: patrol → detect → chase → attack, health, death
- Animation player lookup for Idle / Walk / Run on imported GLB
- Rain (GPUParticles3D), directional + fill lighting, fog, glow, SSAO
- HDRI support (`assets/hdr/grasslands_sunset_2k.hdr`) when present
- Mobile UI: virtual joystick, look zone, FIRE button, HUD
- Android export preset (`export_presets.cfg`)
- GitHub Actions workflow to fetch assets + attempt APK export

## Controls

| Input | Action |
|-------|--------|
| W A S D | Move |
| Mouse | Look (click window / Esc to capture) |
| LMB / Fire | Shoot |
| Space | Jump |
| Shift | Sprint |
| Touch | Joystick (left), look (right), FIRE button |

## Setup

1. Install **Godot 4.3** (standard).
2. Clone this repo.
3. Run `./tools/fetch_assets.sh` if `assets/models/` is empty.
4. Open the project in Godot, wait for GLB import.
5. Play `scenes/main.tscn` (F5).

## Android

### On PC
Project → Export → Android. Install templates/SDK when prompted. Export APK.

### CI
Push to `main` or run **Build Android APK** workflow. Artifact name: `shadow-strike-android`.

> Full CI APK success requires Godot export templates + Android SDK licenses on the runner. The workflow fetches models and attempts export; check the Actions log and artifacts.

## Credits

- Soldier, jeep, factory, house: **vinish.dev** (CC BY 4.0) — credit required
- HDRI: user-supplied grasslands sunset conversion
- Code: this project

## Structure

```
assets/models/   # GLB (fetched or committed)
assets/hdr/      # HDRI
scenes/          # main, player, soldier, mobile_ui
scripts/         # player, soldier, main, mobile_ui, rain
tools/fetch_assets.sh
export_presets.cfg
.github/workflows/build-android.yml
```
