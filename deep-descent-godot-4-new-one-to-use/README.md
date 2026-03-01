# DEEP DESCENT — Godot 4 Port

This is a full conversion of the HTML5 canvas game **Deep Descent** into a **Godot 4** project.

## How to Open

1. Download and install **Godot 4.2+** from https://godotengine.org
2. Open Godot, click **Import**
3. Navigate to this folder and select `project.godot`
4. Click **Import & Edit**, then press **F5** (or the Play button) to run

## Controls

| Key | Action |
|-----|--------|
| WASD / Arrow Keys | Move |
| Space | Shoot |
| Reach bottom of screen | Descend to next level |

## Project Structure

```
project/
├── project.godot          # Godot project config
├── icon.svg               # Project icon
├── scenes/
│   └── Main.tscn          # Main game scene
└── scripts/
    ├── GameData.gd        # Autoloaded singleton: level data & shared state
    └── Main.gd            # All game logic: player, enemies, bullets, hazards, drawing
```

## Game Features Ported

- ✅ 15 levels with unique enemy species
- ✅ All enemy shapes drawn procedurally (jelly, fish, eel, ray, shark, squid, angler, worm, zombie, drake, leech, wyrm, horror, void)
- ✅ All unique enemy abilities:
  - Barracuda ink spray (inverts controls)
  - Moray eel laser + death split
  - Stingray pulse freeze
  - Shark charge dash
  - Squid ink blind
  - Anglerfish magnetic pull
  - Vent worm acid pool (burning)
  - Gulper eel swallow (grows stronger)
  - Zombie fish reanimate on death
  - Crystal drake bullet reflection
  - Shadow leech HP drain
  - Lava wyrm firewall hazards
  - Elder horror tentacle grab (slow)
  - Void entity gravity reverse + curse
- ✅ Status effect system with UI bar (inverted, stunned, frozen, burning, blinded, grabbed, cursed, gravity reversed)
- ✅ Procedural audio (synthesized sounds for all events)
- ✅ Scrolling world with camera tracking
- ✅ Particle effects
- ✅ HP bar per enemy, player HP/score/depth/level HUD
- ✅ Level transition messages
- ✅ Win/death overlay screens

## Notes

- The procedural audio uses `AudioStreamGenerator` — it may have slight differences from the Web Audio API version
- All drawing is done via Godot's `_draw()` / `draw_*` methods on a Node2D (no sprites needed)
- The game loop runs in `_process()` using delta time
- Status effects, enemies, bullets, hazards are all managed as GDScript Dictionaries/Arrays
