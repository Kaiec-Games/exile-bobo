# Exile Dodo

Third-person action on an island that sinks: collect, build upwards, guard your egg and be the last of eight. Seven maps, from a wide island to a town with tall houses and a labyrinth; the sea rises in steps, steadily or not at all. Knocked out, you hatch from the egg as a chick; without one you are extinct. For Windows, Linux, macOS, Android and the browser, against computer opponents or others in the same local network, in English and German. No ads, no account, no tracking.

Runs on ordinary computers. On the graphics level "Low" it is meant for older laptops with integrated Intel graphics; "Automatic" measures and chooses.

**[Play in the browser or download](https://kaiec-games.github.io/exile-dodo/)**

![Dodos on the island](store/feature-1024x500.png)

## Play from source
Open the folder in Godot 4.7 and press F5, or run `godot --path .`

| Key | |
|---|---|
| WASD, mouse, Space | walk, look, jump |
| Shift, C | run, duck |
| Left / right mouse button | fire / aim |
| Q, E, F | build sail (wall), gangway (ramp), raft (floor) |
| G | egg: lay, pick up, put down |
| 1-5 or mouse wheel, R | weapon, reload |
| Esc, F11 | pause, full screen |

Controllers work too. Every key and button can be changed under Settings > Controls, where there are also presets for keyboard and controller and button names for Switch, Xbox and PlayStation. On touch screens the stick and all buttons can be moved and the sides swapped.

### Playing together
Up to eight devices in the same Wi-Fi or local network, in any mix of computers, Steam Decks and Android phones: one opens a game under "Play together" > "Local network", the others see it there and join. The host chooses whether computer opponents fill up the island. All need the same version. No internet, no account.

Or with a code, also over the internet and together with players in a browser: one opens a game under "Play together" > "With a code" (in the browser directly under "Play together"), the others enter the code. The devices then talk to each other directly. To find each other they use two public services, which the game names and asks about first.

### Steam Deck
The normal Linux build notices when it runs on a Steam Deck: full screen at 1280 x 800, larger small texts, the Deck's button names, graphics that fit, a pause after sleep. In desktop mode unpack the Linux zip, choose "Add a Non-Steam Game" in Steam and pick `Exile-Dodo.x86_64`. Back in gaming mode, use the controller layout "Gamepad". Trackpads and gyro may be set to mouse for aiming; they work together with the sticks.

`./build.sh` puts finished builds into `dist/`. `./deck.sh` builds the Linux version and copies it over SSH to a Steam Deck, into `~/Games/Exile-Dodo`; it expects an SSH host named `deck`.

`./share.sh` shows a download page for the Android version in the local network, with a QR code to scan. It runs until Ctrl+C.

All models, sounds and music are made in this repository: models by Blender scripts in `tools/blender`, sound in code. Playing with a code uses [webrtc-native](https://github.com/godotengine/webrtc-native) (MIT, with libraries under MPL 2.0, Apache 2.0 and BSD), fetched by `./webrtc.sh`. Fonts: Fredoka (SIL OFL 1.1) and Luckiest Guy (Apache 2.0).

## License
Copyright © 2026 Kai Eckert, Kaiec Games. GNU General Public License, version 3 or later, see [LICENSE](LICENSE).
