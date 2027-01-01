class_name Rules
## Every number that decides how the game plays. Shared by simulation, bots, view and (later) server.

const TICK := 60
const ACTORS := 8

const SPEED := 7.2
const RUN_SPEED := 1.55     # forwards only, and not while shooting, aiming or carrying
const DUCK_SPEED := 0.5
const DUCK_SPREAD := 0.7    # a ducking dodo shoots more exactly
const DUCK_HEIGHT := 1.2    # instead of HEIGHT
const DUCK_TIME := 0.14
const HEIGHT := 1.8
const AIM_SPEED := 0.6
const WATER_SPEED := 0.5
const JUMP := 9.6
const GRAVITY := 25.0
const EYE := 1.55
const HEAD := 1.32          # hits above this height count as head hits
const HEAD_FACTOR := 1.5

const FALL_FREE := 8.0      # metres that do not hurt: two storeys and a jump
const FALL_DEADLY := 18.0   # six storeys

const CELL := 4.0           # building grid
const STOREY := 3.0
const BUILD_COST := 10
const BUILD_REPEAT := 0.2
const PIECE_HP := 120.0
const MAX_PIECES := 420
const MAX_TIMBER := 200     # enough for 20 parts

const CALM := 38.0          # seconds between two rises, shrinking by CALM_STEP
const CALM_STEP := 6.0
const RISE := 14.0
const RISE_BY := 3.6

const LAY_TIME := 2.0       # squatting, helpless
const HATCH_TIME := 2.0     # from being knocked out to hatching; the egg can still be lost
const HATCH_SAFE := 1.5     # nothing but water hurts a fresh chick
const CARRY_SPEED := 0.5
const EGG_REACH := 1.9
const EGG_HP := 90.0
const EGG_SPEED := 4.2      # downhill; a dodo runs faster
const EGG_KICK := 8.0
const EGG_DRAG := 3.6       # lies still on slopes up to about 8 degrees
const EGG_BREAK_SPEED := 13.5 # a fall of a little more than one storey

const CHICK_SIZE := 0.55
const CHICK_HP := 35.0
const CHICK_ARMOR := 30.0
const CHICK_SPEED := 1.18
const STOMP_SPEED := 4.0    # falling at least this fast flattens small ones

enum Kind { NONE, WALL, RAMP, DECK }
enum Weapon { HOOK, RATTLER, HORN, GLASS, BOMB }

const WEAPONS := [
	{"name": "Hook", "dmg": 28.0, "rate": 2.2, "mag": 0, "pellets": 1, "spread": 0.0, "range": 3.6, "reload": 0.0},
	{"name": "Rattler", "dmg": 10.0, "rate": 8.0, "mag": 28, "pellets": 1, "spread": 0.018, "range": 110.0, "reload": 1.7},
	{"name": "Blunderhorn", "dmg": 9.0, "rate": 1.15, "mag": 5, "pellets": 9, "spread": 0.075, "range": 26.0, "reload": 2.3},
	{"name": "Longglass", "dmg": 65.0, "rate": 0.75, "mag": 4, "pellets": 1, "spread": 0.002, "range": 220.0, "reload": 2.4},
	{"name": "Bombs", "dmg": 90.0, "rate": 1.6, "mag": 3, "pellets": 0, "spread": 0.0, "range": 0.0, "reload": 0.0}]
const HORN_MOST := 20       # shells loaded at once: every further find adds a magazine
const HOOK_ON_PARTS := 1.67 # times the damage against built parts: three blows for one
const HOOK_WIDE := [0.2, 0.4, 0.6, 0.75] # radians to either side that a swing still reaches
## A head hit with the sniper knocks out a healthy dodo without armor, a hit on the body never does.
## Better finds reload faster instead of hitting harder, it is exact only when aiming and standing still, and its ammunition is limited.
const GLASS_HEAD := 1.6     # instead of HEAD_FACTOR
const GLASS_SHOTS := 8
const GLASS_LOOSE := 0.06   # spread without aiming
const GLASS_WALK := 0.022   # added at full speed while aiming
## Bombs: mag is what one find brings.
const BOMB_MOST := 6
const BOMB_PLACE := 2.6     # as far as a dodo can put one
const BOMB_ARM := 0.6       # seconds before touching sets it off
const BOMB_REACH := 3.0     # for taking one: further than touching, so it can be made safe
const BLAST := 4.5          # metres; full damage within the first
const BLAST_EDGE := 0.17    # share of the damage at the rim
const BLAST_COVER := 0.35   # share that gets through a built part
const BLAST_OWN := 0.5      # share its owner takes
const BLAST_PIECES := 3.0   # everything built this close breaks
const SHOVE := 11.0
const TIER_FACTOR := [0.0, 1.0, 1.2, 1.4]
const TIER_NAMES := ["", "Tin", "Coral", "Pearl"]

const BOT_DAMAGE := 0.6
const BOT_DAMAGE_TO_HUMANS := [0.6, 1.0, 1.35] # easy, normal, hard

## Collision layers
const L_WORLD := 1
const L_PIECE := 2
const L_ACTOR := 4
const L_EGG := 16
const L_BOMB := 32
const L_SOLID := 8          # houses, walls, boulders: big enough to hide a fighter from the camera; trunks are not
const L_GROUND := 64        # the island itself

## Share of its full health a dodo loses when it lands at this speed.
static func fall_share(speed: float) -> float:
	return maxf(0.0, (speed * speed / (2.0 * GRAVITY) - FALL_FREE) / (FALL_DEADLY - FALL_FREE))

## Third-person aiming without a camera: shots start on the line the camera looks along.
## The view puts its camera on exactly this line, so the crosshair is right on every machine.
static func look_basis(yaw: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

## size: below 1 for chicks, whose camera sits lower. low: 0 standing to 1 ducking.
static func pivot(pos: Vector3, yaw: float, aiming: bool, size := 1.0, low := 0.0) -> Vector3:
	return pos + Vector3(0, 2.0 - low * (HEIGHT - DUCK_HEIGHT), 0) * lerpf(size, 1.0, 0.15) + Basis(Vector3.UP, yaw).x * (0.6 if aiming else 0.75) * size
