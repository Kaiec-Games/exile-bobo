# Concept: Exile Dodo

Status: the egg prototype (step 1) is built; stomping and the limits on the sniper are in it as well. The dodo model and the chick from step 4 are built too. The rest of steps 2 to 6 is open. Test it before going on. The name was checked in TMview on 1 January 2027: no entry for "Exile Dodo", and none of the entries for "dodo" or "exile" alone (EU, Germany, USA, WIPO, classes 9, 41, 42) is for a similar game as far as they can be seen there. The package ID never changes.

Points marked **(proposal)** are not decided yet. All numbers are starting values for testing.

## In one sentence
Eight heavily armed dodos fight, build and guard their eggs on a sinking island.

## Story
> The dodos never died out. They were exiled to an island that is on no map.
> Now it is sinking. The other birds have flown away. The dodos have to build.

A dodo cannot fly, so the only way up is to build. The last dry spot has room for one.

## What stays
Last one left wins, one human against seven computer opponents, sea rising in stages, timber, sail, gangway and raft, breakable buildings that come down once nothing connects them to the ground, breakable props, buoys with loot.

## The egg
Every dodo has one egg per match, and so one second life.

- **Laying:** possible once, anywhere on solid ground or a building. The dodo squats for 2 seconds and cannot move or shoot. A loud plop gives the place away to everyone nearby.
- **Rolling:** the egg rolls down slopes, slowly enough to catch on foot. Walls stop it, a flat floor holds it. A nest is therefore something you build.
- **Carrying:** a dodo can pick up any egg, its own or a foreign one, and put it down elsewhere. One at a time. While carrying it walks at about half speed and cannot shoot, strike or build. Moving the own egg is mainly for hiding: the plop has given the first place away. To bring the egg higher, build the ramp first, then come back for the egg. A hit does not knock the egg loose. Under fire the choice is the player's: keep walking, or let go of the egg, which is instant, and fight back while it may roll away. A dodo knocked out while carrying drops the egg. If it was its own, it hatches where the egg comes to rest **(proposal)**.
- **Stealing:** a foreign egg can be carried off, taken to the sea, hidden, or kept as bait. The thief is just as slow and unarmed. The owner keeps seeing the marker and can give chase **(proposal)**. If the owner is knocked out meanwhile, it hatches in the thief's wings, and both are free to fight **(proposal)**.
- **Kicking:** walking into any egg pushes it. Quicker than stealing, but nobody controls where it rolls.
- **Losing it:** the egg is gone when the sea reaches it or when it takes enough damage. If the floor under it breaks, it falls; a fall of more than one storey breaks it **(proposal)**.
- **Hatching:** a dodo that is knocked out while its egg is intact hatches from it after a short moment, wherever the egg is then.
- **Extinct:** knocked out without an intact egg. Only then is a dodo out and gets its place. A dodo that never laid has no second life.

The question that carries the match: lay now, or higher up? Early is safe for the moment, but the tide comes for the egg. Late lasts longer, but you may be knocked out first. Then: leave it, or hide it somewhere else? Moving it means a slow walk without weapon or building, and someone may be watching.

### The chick
What hatches is small and fast, with a helmet and weapons far too big for it. It has little health, starts with the hook only, and stays a chick until the end of the match **(proposal)**. For about 1.5 seconds after hatching nothing can hurt it, so that a bomb beside the egg is mean but not hopeless.

### Small things can be stomped
A full-size dodo that lands on a chick or a shrunken dodo knocks it out. One rule for everything small.

### Hiding places
Hiding only works if there are places for it: bushes, huts, the shipwreck, behind rocks and barrels, inside own buildings. An egg must fit there and stay put. Low places hide well but drown first. Opponents see an egg only by looking; no marker, nothing on the map. Bots may only go for eggs they have seen or heard being laid.

## Weapons
Fast, direct arcade shooting. The weapons look serious, the birds do not. All designs and names are our own.

| Weapon | Role | Notes |
|---|---|---|
| Hook | melee, timber | as now |
| Machine gun | all-round | from the Rattler |
| Pump gun | close range | from the Blunderhorn, plus a strong shove |
| Sniper | long range | from the Longglass, held back by the rules below |
| Bombs | traps | small sea mines. Put down within 2.6 m, never thrown, and they do not roll. The trigger (the button for aiming) sets off all own ones; they also go off when another dodo touches them or when they are shot. The egg button takes one within 3 m, own or foreign: it is safe then and belongs to whoever took it. Break every part within 3 m. Three per find, six at most |
| Shrink gun | trick | target is chick-sized for about 6 seconds: weak and stompable, but faster and able to slip through gaps |
| Ship's cannon | rare, one shot | goes through a tower; the recoil throws the shooter, the only way a dodo flies |

### Keeping the sniper in check
It should be the best choice at long range and a poor one everywhere else.
- **A head hit knocks out, a body hit never does.** 65 damage, 104 to the head: enough for a dodo at full health, not for one with armor. Two hits on the body do it as well. Better levels reload faster instead of hitting harder. Chicks and shrunken dodos do go down in one hit.
- **It gives you away.** A glint while aiming and a thick, lasting trail from the shooter.
- **Useless in a hurry.** Accurate only when aiming and standing still; without aiming the shot goes wide.
- **Scarce ammunition.** About 8 shots per find, no endless reloading. Only this weapon, the bombs, the shrink gun and the cannon run out.
- **Weak against eggs and buildings.** A hit makes an egg roll but does not break it, and hardly scratches a wall.

Measure it: in bot matches and test rounds the sniper should not cause clearly more knockouts per find than machine gun or pump gun.

## Hook and pump gun
The hook is a real choice close by: it swings about 40 degrees to either side and knocks out a healthy dodo with four blows, fewer to the head. Own parts, eggs and bombs are only hit when aimed at. Every further pump gun brings five shells, up to 20 loaded at once; after that the usual five are reloaded, without end.

## Humour
It comes from what happens: eggs rolling away, bombs going off at the wrong moment, tiny birds with huge guns. Texts stay plain and serious ("Brindle is extinct."). No joke texts, no catchphrases.

## Moving
Walking, running (forwards only; not while shooting, aiming or carrying), ducking (half speed, lower, more exact), jumping. Under something low a dodo stays down.

On a controller running lasts until the stick is let go, ducking until the button is pressed again. The preset "Builder" has a building mode: triggers and right shoulder then place wall, ramp and floor.

The pattern "Glowing" has to be earned: more than 70 % of the last 10 matches won, at least 5 played (`Profiles.glows`). Leaving a match before the end counts as lost, a broken connection does not count. Below that the dodo is plain again, above it glows again. It is easy to see from afar on purpose. Everyone can look at it in the profile.

With fingers every button and the stick can be dragged elsewhere, and the side for looking around can be swapped (Settings > Controls > Touch controls). The stick stays on the other side. A button on the side for looking also looks while it is held.

Falling hurts after about two storeys and a jump (8 m) and is deadly from six (18 m), whatever the armor. Water breaks the fall.

A dodo carries at most 200 timber, enough for 20 parts.

## Look of the player
Several profiles on one device: name, look, results and controls belong to the profile, everything else to the device. With more than one the game asks before every start who is playing. A look is colour, second colour, pattern, hat, something above the head, and shoes. All of it is there from the start, nothing has to be earned or bought. Computer opponents never wear the colour of a player.

## Voices
Every dodo has its own pitch, chicks speak much higher. They squawk when hit, scold when their egg is taken or lost, chuckle over a stolen one, cluck after laying and call "doo-doh" when all is quiet. Only dodos within about 28 m can be heard talking, and whoever ducks keeps quiet.

## Maps and flood
Chosen before the match by the player or the host, or at random. Island (wide, different every time), labyrinth (loops around an arena), town (houses with several storeys), fortress (attack and hold), gorge (three ways between two ends), atoll (islets and footbridges), building yard (small, plenty of timber). Every map has loops instead of dead ends and high ground to fight for.

The flood rises in steps, steadily or not at all. Without it a match ends by time limit, where most knocked out and then most health decide, or when one is left.

Waiting on top of a high ramp must not win: bots climb after whoever stands there or break the parts that hold it up.

## Practice island
A map of its own, laid out by hand in `Island`: no opponents, no tide, no end. Seventeen steps show every move, every weapon, building and the egg; each can be skipped. Seven dodos stand still as targets and get up again. Afterwards everything stays open.

## Look
- Round dodos: bulging eyes, big beak, stubby wings, ammunition belt, grim stare. Exaggerated and expressive.
- Eight birds must be told apart at a distance, by body colour and one item of kit each. Every egg carries its owner's colour.
- Island, sea, buildings and palette stay as in [STYLE.md](STYLE.md).

## Risks
| Risk | Answer |
|---|---|
| Losing the egg to a small bump annoys | slow rolling, walls hold it, a marker only the owner sees shows where the egg is |
| Players only guard their egg | the tide forces a move, floors break, carrying leaves you unarmed |
| Everyone lays on the summit | accepted: it makes the summit the most dangerous place |
| Chicks are too hard to hit | very little health, stomping |
| Matches take too long | one egg only, the tide keeps its pace |
| Too much at once to understand a defeat | bombs, shrink gun and cannon stay rare; a short note says what happened |
| Bots look stupid | laying, carrying, guarding and kicking are part of the prototype, not added later |

## What it means for the code
- The egg belongs in `src/sim`: position and rolling are computed there on the fixed tick, against ground and pieces. Views only draw it, interpolated.
- `Command.EGG` is the one button for laying, picking up and putting down.
- The bomb trigger is the button for aiming while bombs are in hand, also for fingers.
- New events: egg laid, picked up, put down, kicked, lost, and hatched. `out` keeps meaning finally out.
- Bombs shove (`Rules.SHOVE`). The pump gun and the recoil of the cannon do not yet.
- `tests/sim.gd` gets cases for rolling, tide, carrying, hatching and extinction.

## Order
1. **Egg prototype:** laying, rolling, carrying, kicking, hatching, and bots that use it. 
2. Bombs (done), the shove of the pump gun.
3. Shrink gun and stomping.
4. Dodo model, chick and voices (done).
5. Machine gun and pump gun remodelled, ship's cannon.
6. Trademark check (done).

**Test after step 1:** play ten matches. Did chasing the egg make you laugh, and were "now or higher up?" and "leave it or hide it?" real decisions? If not, change the egg before building anything on top of it.
