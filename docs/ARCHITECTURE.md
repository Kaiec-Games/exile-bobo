# Architecture

Three layers. Arrows only point downwards: the simulation knows nothing about the others.

    app   main, player input, camera, settings            src/app
    view  island, fighters, buildings, effects, sound     src/view      ui  HUD, menus   src/ui
    ----------------------------------------------------------------
    net   how commands reach the simulation               src/net
    sim   rules, bots, collision; runs without a window   src/sim

- **One way in:** every fighter is steered by a `Command` per tick (keyboard, bot or network). `Command.encode()` is 12 bytes.
- **Two ways out:** views read state (`MatchSim`, `Actor`) and react to `MatchSim.event`. The list of events is at the top of `match_sim.gd`. Views never change simulation state.
- **The island is a seed.** `Island.new(seed)` gives heights, places and props, identical for collision and picture. Above bit 32 the seed holds the number of the map (`Maps`). Maps other than the island come from a `Plan`: ground, blocks, walls, storeys and stairs on the grid of the building parts, plus a graph of the ways (`Plan.paths`) that bots follow.
- **The sea** is moved by the host alone: `MatchSim.set_flood(minutes, way)` with "steps", "steady" or "off". Without a flood `phase_left` is the time limit.
- **Maps between versions:** a guest tells how many maps it knows (`Lan.Msg.MAPS`), versions before 0.12 say nothing. If somebody knows fewer, the match is played on the island.
- **Eggs** (`src/sim/egg.gd`) roll in the simulation. `Actor.alive` means on its feet; `in_match()` also counts those about to hatch. The event `down` leaves the egg to hatch, `out` is final.
- **Bombs** (`src/sim/bomb.gd`) lie in `MatchSim.bombs`; `blast()` does everything a bomb does. A guest only shows them.
- **Many instances that change** go through `Swarm` (`src/view/swarm.gd`), never through a `MultiMesh` of your own. Overwriting instances made PowerVR phones (Pixel 11) draw old memory as huge shapes across the sky; one new buffer each time was not enough, two that take turns are. Cannot be seen on other devices.
- **The camera** (`ChaseCamera`) is never below the ground (`Rules.L_GROUND`) and never nearer than `ROOM`; above a slope it rises and looks down a little. `SeeThrough` dissolves built parts, houses, walls and boulders between it and the fighter: they wear a shader with a hole (`cut.gdshaderinc`) only meanwhile. Shots are not affected: they start at `Rules.pivot`.
- **Touch controls** (`src/ui/touch_pad.gd`) are ordinary parts: the `VirtualJoystick` of the engine, an area for looking, buttons. Each follows its own finger; turning is the same for the same distance. In browsers the engine reports every finger as a moving mouse as well (it listens to `pointermove`) without marking it as emulated, so `PlayerInput` ignores the mouse while `Device.touch` is on. Check changes in a real browser on Android, not only with the tests.
- **Fixed tick, free frame rate.** The simulation runs at 60 ticks. Views draw between the last two ticks: `lerp(actor.last_pos, actor.position, alpha)`. Drawing raw positions is what made the prototype judder.
- **Quality** is a table (`src/app/quality.gd`). Views read `Quality.now` in `apply_quality()`, which may be called at any time.

## View interfaces
| Class | File | Methods |
|---|---|---|
| `WorldView` (Node3D) | `src/view/world/world_view.gd` | `setup(island)`, `apply_quality()`, `set_tide(y)`, `prop_hit(id)`, `remove_prop(id)`; owns sun, environment, sky, water, ground, plants, props |
| `ActorView` (Node3D) | `src/view/actors/actor_view.gd` | `setup(id)`, `dress(outfit)`, `apply_quality()`, `update_from(actor, alpha, dt)`, `on_event(e)` (events of this actor), `muzzle() -> Vector3` |
| `BuildView` (Node3D) | `src/view/build_view.gd` | `on_event(e)` for built, piece_hurt, broken, crate, crate_gone, pickup; `show_ghost(kind, xf, affordable)`, `hide_ghost()`, `piece_position(id)`, `apply_quality()` |
| `EggView` (Node3D) | `src/view/egg_view.gd` | `setup(sim)`, `apply_quality()`, `update_from(sim, alpha, dt)`, `place_of(id)` |
| `BombView` (Node3D) | `src/view/bomb_view.gd` | `setup(sim)`, `dress()`, `update_from(sim, alpha)` |
| `Fx` (Node3D) | `src/view/fx/fx.gd` | `setup(muzzle: Callable)` (actor id -> Vector3), `apply_quality()`, `on_event(e, me)` (me: own actor id), `set_tide(y)`, `dust(pos)`, `splash(pos)` |
| `Sounds` (Node3D) | `src/view/fx/sounds.gd` | `setup(position_of, actor_of)` (actor id -> Vector3, Actor), `say(id, voice, priority, me)`, `on_event(e, me)`, `ui(name)`, `set_tide(y)`, `music(on)` |
| `Hud` (Control) | `src/ui/hud.gd` | `setup(sim, me: Actor)`, `on_event(e)`, `watch(actor)`; draws one match |
| `Menus` (Control) | `src/ui/menus.gd` | `open(page)`, `close()`, `back()`, `show_result(sim, me)`; `use(lan)`; signals `play`, `lobby`, `resume`, `leave`, `quit`, `settings_changed(key)` |

## Profiles and looks
`Prefs` keeps the keys in `Prefs.PERSONAL` per profile, all others per device; `Profiles` lists, adds and removes them. An `Outfit` is eight numbers into lists that only ever grow at the end, because they are saved and sent to other devices; shorter ones from before get the usual rest. The cape is skinned to the joints of the fighter (`tools/blender/cape.py`), hats and glasses only follow the head. `Outfit.worn` holds those of the match on screen by actor id; the host works it out for everybody (`Lan.begin`). Always run foreign ones through `Outfit.clean`. Patterns are painted in `fighter.gdshader` from the place of each point at rest, which `ActorView` adds to the mesh.

## Performance budget (whole frame, level "low")
150 draw calls, 200,000 triangles, no real shadows, no screen-reading shaders, no allocation of nodes during play (pools, MultiMesh). "high" may use 450 draw calls and 900,000 triangles.

## Local network
One device hosts and runs the match, up to seven join. ENet for the match (UDP 47811), plain UDP for finding games (47810).

- `Lan` keeps the connection and the list of people, `Finder` finds games: searching devices ask everybody and are answered directly, hosts also announce themselves once a second.
- `Door` stands in front of the host's ENet: it recognises a guest whose address changes during a match (a phone hopping between two Wi-Fi networks) and keeps the line open. Guests need nothing for it.
- `HostSession` runs a normal `MatchSim`. Commands of others go into an `Inbox`, which evens out their arrival; their fighters move by their own commands, so both devices work out the same path. State goes out 30 times a second, events exactly once and in order.
- `GuestSession` feeds a `Replica`, a `MatchSim` that only shows. Others appear about 70 ms late, between two known states. The own fighter obeys at once; if the host's answer differs (`Actor.same_core`), the commands since then are gone over again.
- `Rewind` judges a guest's shot by where the others were on the guest's screen.
- A menu does not stop such a match. A device that stays silent for 10 to 20 seconds counts as gone.

### With a code
Browsers can neither search a network nor use ENet. `Online` is a `Lan` with another connection underneath; everything above it is the same. Browsers only have this way; installed versions offer both (`Menus.use`, setting "way"), so they can play with browsers. They need the WebRTC extension of the Godot project, which `webrtc.sh` fetches into `addons/` (not in the repository). There is none for 32-bit Android: `Online.possible` is false there and only the local network is offered. The extension still tidies up in the background when a connection ends, so `Online._exit_tree` waits a moment.

1. The host gets a random code (`RoomCode`). Slowly worked out from it: the name of a meeting place and two keys. The code itself is never sent.
2. Host and guest meet at `MeetingPoint`, a public MQTT service (test.mosquitto.org) over a web socket. Each listens to a box of its own. Everything is encrypted and sealed for its box; what does not open is ignored. The guest repeats its greeting until the host answers.
3. `DirectLine` is the WebRTC connection: three channels like those of ENet. STUN (stun.cloudflare.com) is only asked for the own internet address. In the same Wi-Fi the devices talk without a detour. There is no relay, so some mobile and company networks cannot be connected.
4. The guest leaves the meeting point once it is connected; the host stays for others.

Browsers stop a page in the background completely, phones an app. Hence the long patience in the lobby, where people switch to another app to pass on the code. The public service promises nothing and is meant for trying things out; before a real release it needs a replacement, only `MeetingPoint` knows it.

`Practice` is a `MatchSim` without opponents, tide and end; its seed is `Island.PRACTICE`. It counts the steps, `src/ui/hud/coach.gd` words them, `PracticeView` marks the place.
