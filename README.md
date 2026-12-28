# Tidewright (working title)

Offline third-person build-and-shoot prototype. You against 7 bots on an island that sinks: the sea rises in stages, so building upward keeps you alive.
Made with Godot 4.7.2 (GDScript, Compatibility renderer). All models, sounds and terrain are generated in code; the icon is original.

## Run
Open this folder in Godot 4.7.x and press F5.
Keys: WASD move, mouse aim, left click fire, right click zoom, Space jump, Q sail (wall), E gangway (ramp), F raft (floor), 1-4 weapons, R reload, Esc menu.
Bots only, useful for balancing: `godot --headless --path . --fixed-fps 60 -- --auto`
Touch layout on desktop: add `-- --touch`

## Files
- `scripts/main.gd` match flow, island, tide, loot, camera, effects
- `scripts/fighter.gd` movement, weapons, damage, build placement (player and bots share it)
- `scripts/brain.gd` bot decisions
- `scripts/hud.gd` menus, status, touch controls
- `scripts/kit.gd` generated meshes and sounds
- `scripts/piece.gd` built pieces

## Easy values to tune
- `CALM`, `RISE` in main.gd: tide timing
- `WEAPONS`, `SPEED`, `COST` in fighter.gd
- The `0.6` in `_apply_hit` (fighter.gd): bot damage

## Android
An export preset for arm64 is included. In Godot, set the Android SDK and Java paths and install the export templates. The preset exports unsigned, so sign with your own key or turn on signing in the preset.
Change `org.example.tidewright` to your own package name before publishing.

## Not done yet
Online play, several maps, editing or repairing built pieces, settings, saved progress.
