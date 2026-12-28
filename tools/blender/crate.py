# Supply buoy: a fat painted float with a rope belt and a brass lamp post. Also a small example for new models.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from rig import lathe, ring, tube
reset()
parts = [
    lathe([(0.36, 0.0), (0.56, 0.07), (0.66, 0.26), (0.65, 0.4), (0.53, 0.58), (0.34, 0.66)], seg=14, color="#ff6b57", color2="#c43f4a"),
    lathe([(0.665, 0.25), (0.69, 0.3), (0.68, 0.38), (0.655, 0.43)], seg=14, color="#fff0cf", color2="#f7dda0"),
    lathe([(0.37, 0.63), (0.39, 0.68), (0.3, 0.72), (0.12, 0.75)], seg=12, color="#f2b544", color2="#a5653b"),
    lathe([(0.11, 0.74), (0.075, 1.0), (0.13, 1.04), (0.11, 1.09)], seg=8, color="#d99a5b", color2="#6e3f35"),
    ball(0.11, (0, 0, 1.17), color="#ffe08a", detail=2),
    ring(0.66, 0.035, (0, 0, 0.17), "z", seg=16, side=5, color="#f7dda0", color2="#b9805a")]
for i in range(4):
    a = math.tau * (i + 0.5) / 4; c, s = math.cos(a), math.sin(a)
    parts.append(tube([(c * 0.3, s * 0.3, 0.7), (c * 0.5, s * 0.5, 0.7), (c * 0.66, s * 0.66, 0.46), (c * 0.67, s * 0.67, 0.19)], 0.026, 5, "#f7dda0", "#b9805a"))
o = join("crate", parts); occlude(o, strength=0.8); export([o], "assets/props/crate.glb")
