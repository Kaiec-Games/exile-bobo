# Supply buoy. Also the smallest complete example for new models.
import sys, os; sys.path.insert(0, os.path.dirname(__file__))
from kit import *
reset()
parts = [
    cyl(0.62, 0.55, 0.55, (0, 0, 0.3), color="#ff6b57", color2="#c43f4a", bevel=0.1),
    cyl(0.6, 0.6, 0.16, (0, 0, 0.36), color="#fff0cf", bevel=0.03),
    cyl(0.42, 0.12, 0.7, (0, 0, 0.9), color="#d99a5b", color2="#6e3f35"),
    ball(0.14, (0, 0, 1.3), color="#f2b544", detail=2)]
o = join("crate", parts); occlude(o); export([o], "assets/props/crate.glb")
