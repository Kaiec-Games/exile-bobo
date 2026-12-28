class_name Rules
## Every number that decides how the game plays. Shared by simulation, bots, view and (later) server.

const TICK := 60
const ACTORS := 8

const SPEED := 7.2
const AIM_SPEED := 0.6
const WATER_SPEED := 0.5
const JUMP := 9.6
const GRAVITY := 25.0
const EYE := 1.55
const HEAD := 1.32          # hits above this height count as head hits
const HEAD_FACTOR := 1.5

const CELL := 4.0           # building grid
const STOREY := 3.0
const BUILD_COST := 10
const BUILD_REPEAT := 0.2
const PIECE_HP := 120.0
const MAX_PIECES := 420
const MAX_TIMBER := 500

const CALM := 38.0          # seconds between two rises, shrinking by CALM_STEP
const CALM_STEP := 6.0
const RISE := 14.0
const RISE_BY := 3.6

enum Kind { NONE, WALL, RAMP, DECK }
enum Weapon { HOOK, RATTLER, HORN, GLASS }

const WEAPONS := [
	{"name": "Hook", "dmg": 18.0, "rate": 2.2, "mag": 0, "pellets": 1, "spread": 0.0, "range": 3.6, "reload": 0.0},
	{"name": "Rattler", "dmg": 10.0, "rate": 8.0, "mag": 28, "pellets": 1, "spread": 0.018, "range": 110.0, "reload": 1.7},
	{"name": "Blunderhorn", "dmg": 9.0, "rate": 1.15, "mag": 5, "pellets": 9, "spread": 0.075, "range": 26.0, "reload": 2.3},
	{"name": "Longglass", "dmg": 72.0, "rate": 0.75, "mag": 4, "pellets": 1, "spread": 0.002, "range": 220.0, "reload": 2.6}]
const TIER_FACTOR := [0.0, 1.0, 1.2, 1.4]
const TIER_NAMES := ["", "Tin", "Coral", "Pearl"]

const BOT_DAMAGE := 0.6
const BOT_DAMAGE_TO_HUMANS := [0.6, 1.0, 1.35] # easy, normal, hard

## Collision layers
const L_WORLD := 1
const L_PIECE := 2
const L_ACTOR := 4
const L_SOLID := 8          # big enough to stop the camera; trunks are not

## Third-person aiming without a camera: shots start on the line the camera looks along.
## The view puts its camera on exactly this line, so the crosshair is right on every machine.
static func look_basis(yaw: float, pitch: float) -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

static func pivot(pos: Vector3, yaw: float, aiming: bool) -> Vector3:
	return pos + Vector3(0, 2.0, 0) + Basis(Vector3.UP, yaw).x * (0.6 if aiming else 0.75)
