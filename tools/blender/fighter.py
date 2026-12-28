# The fighter: a stocky diver with a brass lantern for a head, one rigidly skinned mesh.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import *
reset()

BRASS, BRASS_LOW = "#f2b544", "#a5653b"
WOOD, WOOD_DARK, WOOD_LIGHT = "#a5653b", "#6e3f35", "#d99a5b"
STEEL, INK, CLOTH, CORAL = "#54628a", "#14233f", "#fff0cf", "#ff6b57"

BONES = [("hips", None, (0, 0, 0.80)), ("spine", "hips", (0, 0, 0.95)), ("chest", "spine", (0, 0, 1.13)),
    ("head", "chest", (0, 0, 1.47)), ("scarf1", "chest", (-0.2, -0.23, 1.5)), ("scarf2", "scarf1", (-0.35, -0.48, 1.33))]
for s, k in (("L", -1), ("R", 1)):
    BONES += [("upper_arm_" + s, "chest", (0.43 * k, 0, 1.35)), ("lower_arm_" + s, "upper_arm_" + s, (0.57 * k, 0, 1.07)),
        ("hand_" + s, "lower_arm_" + s, (0.65 * k, 0.02, 0.79)),
        ("upper_leg_" + s, "hips", (0.19 * k, 0, 0.76)), ("lower_leg_" + s, "upper_leg_" + s, (0.215 * k, 0.015, 0.47)),
        ("foot_" + s, "lower_leg_" + s, (0.23 * k, 0, 0.19))]
B = {n: Vector(h) for n, _, h in BONES}
parts = []

# legs and boots
for s, k in (("L", -1), ("R", 1)):
    x = 0.23 * k
    parts += on("upper_leg_" + s, [limb(B["upper_leg_" + s], B["lower_leg_" + s], 0.165, 0.142, color=TROUSER, color2=TROUSER_LOW)])
    parts += on("lower_leg_" + s, [limb(B["lower_leg_" + s], B["foot_" + s], 0.115, 0.13, color=TROUSER, color2=TROUSER_LOW),
        soft((0.15, 0.07, 0.13), (0.215 * k, 0.13, 0.47), color=WOOD, color2=WOOD_DARK, bevel=0.03),
        lathe([(0.15, 0.17), (0.165, 0.24), (0.195, 0.33), (0.19, 0.36), (0.14, 0.37)], (x, 0, 0), color=WOOD, color2=WOOD_DARK)])
    parts += on("foot_" + s, [
        soft((0.31, 0.44, 0.075), (x, 0.07, 0.042), color=INK, bevel=0.03),
        soft((0.29, 0.41, 0.17), (x, 0.065, 0.16), color=WOOD_DARK, color2=WOOD_DARK, bevel=0.075, taper=0.82),
        soft((0.27, 0.13, 0.115), (x, 0.225, 0.14), color=BRASS, color2=BRASS_LOW, bevel=0.045),
        lathe([(0.14, 0.17), (0.15, 0.28), (0.1, 0.3)], (x, -0.005, 0), color=WOOD_DARK)])

# hips, belt and pouches
parts += on("hips", [
    lathe([(0.14, 0.66), (0.25, 0.71), (0.285, 0.82), (0.27, 0.93), (0.18, 0.99)], seg=12, sy=0.82, color=TROUSER, color2=TROUSER_LOW),
    lathe([(0.27, 0.85), (0.305, 0.875), (0.31, 0.95), (0.27, 0.975)], seg=14, sy=0.84, color=WOOD_DARK),
    soft((0.15, 0.06, 0.12), (0, 0.265, 0.915), color=BRASS, color2=BRASS_LOW, bevel=0.025),
    soft((0.14, 0.12, 0.16), (0.29, 0.08, 0.83), (0, 0, -1.2), color=WOOD_LIGHT, color2=WOOD, bevel=0.04),
    soft((0.14, 0.12, 0.16), (-0.29, 0.06, 0.83), (0, 0, 1.25), color=WOOD_LIGHT, color2=WOOD, bevel=0.04),
    soft((0.2, 0.12, 0.14), (0.13, -0.245, 0.83), (0, 0, 0.3), color=WOOD_LIGHT, color2=WOOD, bevel=0.04),
    soft((0.05, 0.025, 0.06), (0.14, -0.315, 0.85), (0, 0, 0.3), color=BRASS, bevel=0.012),
    ring(0.085, 0.027, (-0.16, -0.27, 0.81), "y", seg=9, side=4, color=CLOTH, color2=WOOD_LIGHT),
    ring(0.075, 0.027, (-0.175, -0.31, 0.80), "y", seg=9, side=4, color=CLOTH, color2=WOOD_LIGHT)])

# body
parts += on("spine", [lathe([(0.2, 0.89), (0.285, 0.95), (0.3, 1.08), (0.27, 1.2), (0.18, 1.25)], seg=12, sy=0.82, color=SUIT, color2=SUIT_LOW)])
parts += on("chest", [
    lathe([(0.22, 1.08), (0.33, 1.13), (0.405, 1.27), (0.405, 1.36), (0.34, 1.46), (0.22, 1.5)], seg=14, sx=1.12, sy=0.8, color=SUIT, color2=SUIT_LOW),
    # breast plate with a little gauge
    lathe([(0.19, 0.0), (0.175, 0.055), (0.1, 0.085)], (0, 0.265, 1.29), seg=12, rot=(-math.pi / 2, 0, 0), color=BRASS, color2=BRASS_LOW),
    lathe([(0.085, 0.0), (0.075, 0.04)], (0, 0.34, 1.29), seg=12, rot=(-math.pi / 2, 0, 0), color=CLOTH),
    soft((0.015, 0.016, 0.075), (0.018, 0.387, 1.31), (0, 0.7, 0), color=INK, bevel=0.0),
    # wide diving collar
    lathe([(0.3, 1.41), (0.355, 1.455), (0.33, 1.51), (0.21, 1.545), (0.16, 1.55)], seg=14, sx=1.08, sy=0.92, color=BRASS, color2=BRASS_LOW)])
for i in range(8):
    a = math.tau * (i + 0.5) / 8
    parts += on("chest", [lathe([(0.033, 0), (0.028, 0.035), (0.012, 0.045)], (math.cos(a) * 0.33, math.sin(a) * 0.282, 1.485), seg=5, color=CLOTH, color2=BRASS)])
for k in (-1, 1):
    parts += on("chest", [tube([(0.2 * k, 0.27, 1.13), (0.25 * k, 0.315, 1.3), (0.27 * k, 0.24, 1.45), (0.29 * k, 0.02, 1.54), (0.25 * k, -0.24, 1.45), (0.2 * k, -0.31, 1.3)], 0.036, 4, color=WOOD_DARK)])

# back: a frame with two air tanks, a valve wheel and a coiled hose
parts += on("chest", [
    soft((0.54, 0.1, 0.5), (0, -0.335, 1.22), color=WOOD, color2=WOOD_DARK, bevel=0.035),
    soft((0.62, 0.07, 0.07), (0, -0.385, 1.0), (0, 0.04, 0), color=WOOD_LIGHT, color2=WOOD, bevel=0.025)])
for k in (-1, 1):
    x = 0.14 * k
    parts += on("chest", [
        lathe([(0.06, 1.0), (0.115, 1.04), (0.128, 1.09), (0.128, 1.37), (0.11, 1.42), (0.05, 1.46)], (x, -0.465, 0), seg=12, color=SUIT, color2=SUIT_LOW),
        lathe([(0.134, 1.1), (0.14, 1.12), (0.134, 1.16)], (x, -0.465, 0), seg=12, color=BRASS, color2=BRASS_LOW),
        lathe([(0.134, 1.3), (0.14, 1.33), (0.134, 1.36)], (x, -0.465, 0), seg=12, color=CLOTH, color2=WOOD_LIGHT),
        lathe([(0.04, 1.45), (0.05, 1.49), (0.03, 1.52)], (x, -0.465, 0), seg=8, color=BRASS)])
parts += on("chest", [
    tube([(-0.14, -0.465, 1.5), (0, -0.47, 1.545), (0.14, -0.465, 1.5)], 0.025, 6, color=BRASS),
    ring(0.075, 0.018, (0, -0.56, 1.52), "y", seg=9, side=4, color=CORAL),
    lathe([(0.02, -0.04), (0.02, 0.04)], (0, -0.52, 1.52), seg=6, rot=(math.pi / 2, 0, 0), color=BRASS)])
for i, (R, y) in enumerate(((0.14, -0.43), (0.125, -0.48), (0.105, -0.52))):
    parts += on("chest", [ring(R, 0.037, (0.02, y, 1.02 - i * 0.008), "y", seg=9, side=4, sx=1.15, color=STEEL, color2=INK)])
parts += on("chest", [
    tube([(0.14, -0.46, 1.04), (0.3, -0.42, 1.1), (0.34, -0.33, 1.34), (0.27, -0.22, 1.52), (0.17, -0.1, 1.56)], 0.04, 7, color=STEEL, color2=INK),
    ring(0.05, 0.02, (0.337, -0.325, 1.35), "z", seg=8, side=5, color=BRASS)])

# scarf: a fat wrap and two tails that the game swings
parts += on("chest", [ring(0.2, 0.062, (0, 0, 1.56), "z", seg=12, side=6, sy=0.92, color=ACCENT, color2=ACCENT_LOW),
    ball(0.08, (-0.19, -0.2, 1.51), color=ACCENT, color2=ACCENT_LOW, detail=2)])
def tail(p0, p1, w0, w1):
    return aimed(p0, p1, [(w0 * .7, -0.1), (w0, 0.12), (w1, 0.9), (w1 * .5, 1.05)], seg=8, sy=0.42, color=ACCENT, color2=ACCENT_LOW)
parts += on("scarf1", [tail((-0.2, -0.23, 1.5), (-0.35, -0.48, 1.33), 0.075, 0.105)])
parts += on("scarf2", [tail((-0.35, -0.48, 1.33), (-0.43, -0.6, 1.04), 0.105, 0.125),
    soft((0.19, 0.09, 0.05), (-0.414, -0.575, 1.1), (-1.15, 0, -0.55), color=CLOTH, bevel=0.015)])

# arms, big shoulders and gloves
for s, k in (("L", -1), ("R", 1)):
    sh, el, ha = B["upper_arm_" + s], B["lower_arm_" + s], B["hand_" + s]
    down = (ha - el).normalized()
    parts += on("upper_arm_" + s, [
        ball(0.172, (sh.x, sh.y, sh.z + 0.015), scale=(1.0, 0.98, 0.95), color=SUIT, color2=SUIT_LOW, detail=2),
        ring(0.135, 0.028, tuple(sh.lerp(el, 0.42)), "z", seg=9, side=4, color=ACCENT, color2=ACCENT_LOW),
        limb(sh, el, 0.13, 0.11, color=SUIT, color2=SUIT_LOW)])
    parts += on("lower_arm_" + s, [limb(el, ha, 0.112, 0.125, color=SUIT, color2=SUIT_LOW),
        aimed(el, ha, [(0.125, 0.5), (0.165, 0.62), (0.17, 0.96), (0.13, 1.0)], seg=12, color=WOOD, color2=WOOD_DARK),
        aimed(el, ha, [(0.168, 0.66), (0.19, 0.71), (0.168, 0.76)], seg=12, color=BRASS, color2=BRASS_LOW)])
    c = ha + down * 0.11
    parts += on("hand_" + s, [
        ball(0.135, tuple(c), scale=(0.95, 1.05, 1.05), color=WOOD_LIGHT, color2=WOOD, detail=2),
        limb(c + Vector((-0.08 * k, 0.06, 0.02)), c + Vector((-0.09 * k, 0.12, -0.07)), 0.052, 0.046, seg=7, color=WOOD_LIGHT, color2=WOOD)])

# the lantern head
parts += on("head", [
    lathe([(0.17, 1.52), (0.215, 1.555), (0.22, 1.6), (0.19, 1.62)], seg=14, color=BRASS, color2=BRASS_LOW),
    lathe([(0.17, 1.6), (0.228, 1.66), (0.245, 1.73), (0.228, 1.81), (0.17, 1.86)], seg=14, color=GLASS, color2=GLASS_LOW),
    lathe([(0.19, 1.835), (0.262, 1.855), (0.25, 1.89), (0.17, 1.95), (0.075, 1.985), (0.06, 2.01)], seg=14, color=BRASS, color2=BRASS_LOW),
    ring(0.065, 0.022, (0, 0, 2.05), "y", seg=10, side=6, color=BRASS)])
def bar(deg, r):
    c, s_ = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return tube([(c * q, s_ * q, z) for q, z in ((0.2, 1.59), (0.258, 1.67), (0.272, 1.73), (0.258, 1.8), (0.215, 1.86))], r, 5, color=BRASS, color2=BRASS_LOW)
parts += on("head", [bar(38, 0.027), bar(142, 0.027), bar(218, 0.027), bar(322, 0.027), bar(270, 0.024)])
for k in (-1, 1):
    parts += on("head", [ball(0.05, (0.077 * k, 0.228, 1.735), scale=(0.82, 0.55, 1.22), color=INK, detail=2)])

body = join("fighter", parts, auto_smooth=50)
occlude(body, rays=28, reach=0.35, strength=0.85)
rig_o = armature(BONES)
skin(body, rig_o)
export([rig_o, body], "assets/actors/fighter.glb")
