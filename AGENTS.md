# AGENTS.md

Guidance for AI coding agents working in this repository. What the game is becoming: [docs/CONCEPT.md](docs/CONCEPT.md). Read [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and [docs/STYLE.md](docs/STYLE.md) first.

Godot 4.7.2, GDScript, Compatibility renderer (OpenGL 3.3) because it runs on old integrated graphics. PC game with mouse and keyboard or a controller, unlike its sister apps. GPL-3.0-or-later.

## Ground rules
- No tracking, no ads, no server of our own. Network is only used to play with others (`src/net`): in the local network, nothing is sent before its page is opened; with a code over the internet, off until the player allows it, and nothing is sent unless a game is opened or joined. Name every outside service on that page (`Menus._ask_online`). No outside assets. No names of other games anywhere, including commits.
- English and German: every text through `tr()`, German in `src/ui/texts.gd`. Plain language, no jokes.
- `src/sim` must run without a window and never refer to views, input or sound.
- Nothing may flicker: draw positions interpolated between ticks, no full-screen flashes, no coplanar faces.
- Fighters may be steered from another device: in `src/sim` say `sim.tell()` instead of `event.emit()` for what a fighter does itself, use `grounded` instead of `is_on_floor()`, and add new state of a fighter to `Actor.core()` and `Wire`. Change `Lan.PROTO` whenever devices with the old version could no longer play along.
- Maps: `src/sim/maps`. The number of a map travels in the seed above bit 32, so add new ones only at the end of `Maps.LIST` and never change what a seed gives: the island (0) must stay exactly as it is, older versions play along there. `tests/maps.gd` checks that.
- A choice is saved the moment it is made (`Prefs.put`).
- `Device.deck` stands for a Steam Deck (`--deck` pretends one). Font sizes go through `UiTheme.px`, so nothing gets too small there.
- Places of touch controls come from `TouchPlaces` only. `Steps` decides where a controller or the arrow keys go next, on every page; parts standing side by side carry the meta `side`.
- Steam shows every controller as an Xbox one. `Bindings.ask_steam` reads from Steam's own list what it really is.
- Text fields go through `Menus._field` or `_by_finger`: with fingers only the game's own keys (`KeyPad`), never the keyboard of the phone.
- Never write a key into a text: `{jump}` and the like, filled by `Bindings.fill`. New actions go into `Bindings.ACTIONS` and every preset.

## Commands
```sh
./webrtc.sh                                                          # once: fetches the WebRTC extension, needed to play with a code
godot --headless --path . --import                                   # after adding files or classes
tests/run.sh --headless --fixed-fps 60 -s tests/sim.gd               # rules, four full bot matches, 20 s
tests/run.sh --headless --fixed-fps 60 -s tests/egg.gd               # rules of the egg; with "-- roll": rolling on the island
tests/run.sh --headless --fixed-fps 60 -s tests/build.gd             # rules of building: support, collapse, limit
tests/run.sh --headless --fixed-fps 60 -s tests/maps.gd -- data      # every map: the same twice, all starts joined; "-- 2": bot matches on map 2, run several at once
tests/run.sh --headless --fixed-fps 60 -s tests/flood.gd             # the sea in steps, without a break, off, time limit
tests/run.sh --headless --fixed-fps 60 -s tests/siege.gd             # somebody waiting on a high ramp must not win against bots
TW_HOME=$(mktemp -d) tests/run.sh --resolution 1280x720 -s tests/mapview.gd -- cards   # pictures of the maps; cards: those of the menu
tests/run.sh --headless --fixed-fps 60 -s tests/bomb.gd              # putting down, taking, trigger, touching, what a blast breaks
TW_HOME=$(mktemp -d) tests/run.sh --resolution 1600x720 -s tests/type.gd -- --touch --level=low  # own keys for text, buttons stay on phones
TW_HOME=$(mktemp -d) tests/run.sh --resolution 1600x720 -s tests/arrange.gd -- --touch --level=low --seed=7  # moving the touch controls, swapping sides
tests/run.sh --resolution 1600x720 -s tests/thumb.gd -- --touch --level=low --seed=7  # the left thumb never moves the camera
TW_HOME=$(mktemp -d) tests/run.sh --resolution 1600x720 --fixed-fps 60 -s tests/camera.gd -- --level=low --seed=7  # never inside rock, built parts in the way are cut
tests/run.sh --headless --fixed-fps 60 -s tests/hurt.gd              # falling, sniper, timber limit
TW_HOME=$(mktemp -d) tests/run.sh --headless -s tests/profiles.gd    # profiles and outfits
TW_HOME=$(mktemp -d) tests/run.sh -s tests/wardrobe.gd -- --level=low --seed=7      # choosing a profile and a look
tests/run.sh -s tests/watch.gd -- --level=low                        # out: watching the others; also with --touch
tests/run.sh --headless --fixed-fps 60 -s tests/practice.gd          # walks through the practice island
TW_HOME=/tmp/tw tests/run.sh --resolution 1280x800 -s tests/deck.gd -- --deck       # Steam Deck; tests/ui.gd takes --deck, too
tests/run.sh --headless -s tests/sounds.gd                           # stored sounds and voices
TW_HOME=/tmp/tw tests/run.sh --resolution 1280x720 -s tests/pad.gd -- --level=low     # controller, changing buttons
LIMIT=80 tests/run.sh --headless -s tests/lan.gd                     # two devices over a bad line, 40 s; tests/lan_app.gd: the whole game twice
tests/run.sh --headless -s tests/meet.gd -- --meet=ws://127.0.0.1:8493   # codes, encryption, meeting point, failures
tests/online/run.sh [public]                                         # two browser pages play together, 1 min; public: through the real services
tests/online/share.mjs                                               # copying and sharing the code inside a frame as on itch.io, see its head
tests/online/apps.sh macOS Android                                   # installed versions that play by themselves, against each other or a page (one.mjs)
tests/run.sh --headless -s tests/clip.gd                             # weapons, beaks and tails stay out of walls
tests/balance.sh                                                     # numbers from 16 bot matches, under a minute
TW_HOME=/tmp/tw tests/run.sh --resolution 1280x720 -s tests/play.gd -- --level=low    # whole game by script: smoothness, building, budget
TW_HOME=/tmp/tw tests/run.sh --resolution 960x540 -s tests/flicker.gd -- --level=low   # pixels that jump back and forth
./build.sh [Windows|Linux|macOS]                                     # dist/
./deck.sh [copy]                                                     # build Linux and copy it to the Steam Deck (SSH host "deck"); copy: last build again
./build.sh Play                                                      # the bundle (.aab) for Google Play, through Gradle, 3 min the first time
store/make.sh                                                        # all pictures for Google Play, then checks store/listing.md
./site.sh                                                            # release on GitHub, browser version into the folder of the website
./itch.sh [copy|web|dry|status]                                      # build and upload to itch.io; copy: last build again; web: of that only the browser version; dry: only check
/Applications/Blender.app/Contents/MacOS/Blender -b --factory-startup -P tools/blender/<script>.py
godot --path . -- --watch --level=low --fps --seed=7                 # bots only, for looking and measuring
```
`tests/` also has a picture test per area. Runs side by side need separate `TW_HOME` folders, or they corrupt Godot's shader cache and windows stay blank.

## Publishing on itch.io
Page: https://kaiec.itch.io/exile-dodo, public. Upload only when asked to: everybody gets the files at once.
1. Raise `config/version` in `project.godot` and both `version/code` in `export_presets.cfg`, run the tests, commit.
2. `./itch.sh`, then `./itch.sh status`: all five channels (`html5`, `windows`, `linux`, `mac`, `android`) must show the new version. A new upload keeps the settings of its channel, such as "played in the browser".
3. Start the browser version on the page once.

butler only uploads files. Texts, pictures, colours and visibility are changed on the website; `store/itch/page.md` holds what is set there, keep it up to date. AI use is declared there, keep the wording.

If only the browser version has changed, `./build.sh Web` and `./itch.sh web` are enough; the others then keep their older version.

## Website and Google Play
- Public page: https://kaiec-games.github.io/exile-dodo/ with the browser version under `play/`, in the repository `kaiec-games.github.io`. Downloads are the files of the latest GitHub release, under names without a version. Only when asked to: `./site.sh` after a build of all systems, then commit and push the website.
- The page starts the game like itch.io does: in a frame with a button for full screen, on phones in full screen at once. So the game itself has no such button, only the setting.
- Every update adds about 17 MB to the history of the website, so not for every small version.
- If the game sends anything new anywhere, change the privacy page `exile-dodo/privacy/` in both languages and the data safety answers in `store/listing.md` first.
- `store/listing.md` holds everything for the Play Console. Presets `Android` (APK) and `Play` (bundle) must have the same version code; raise both.

## Renderer pitfalls
- The first use of a material costs up to 0.1 s. Draw it once unseen at the start (`BuildView._warm_up`, `EggView._warm`, `Fx.setup`).
- In browsers the frame may have no height or width for a while (itch.io, when a phone leaves full screen). Sizes then become endless and controls lose theirs for good. `html/head_include` in the Web preset keeps the last real size and puts upright phones sideways after a tap; `tests/online/shrink.mjs` shows it.
- A MultiMesh with custom data also needs `use_colors = true`, or vertex colours turn black.
- `sway.gdshader` and `fighter.gdshader` repeat the lighting of `stylized.gdshader`; change all three together.
- `ALBEDO` takes sRGB values here; vertex colours are stored as sRGB.
- A sun with shadows is added in sRGB, one without in linear space. `Look.balance()` evens out the brightness; call it after switching shadows.
