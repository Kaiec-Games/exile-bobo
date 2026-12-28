# Look

Bright cartoon adventure on a sinking island. Big readable shapes, exaggerated proportions, late-morning sun, deep blue sky, puffy clouds, turquoise sea.

- **Shapes:** chunky and slightly crooked. Thick beams, fat rims, bevelled edges (0.04-0.12 m), tapered forms. Nothing thin or perfectly straight. Silhouette first, then two or three details, no noise.
- **Colour:** saturated and warm in the light, blue-violet in the shade. Only the palette in `src/view/look.gd`. Every part gets a gradient towards a darker, cooler bottom (`color2`).
- **Material:** one shared shader (`Look.solid()`), colour and occlusion live in the vertices. No textures, no photo look.
- **Fighters:** divers in fat suits with a glowing lantern as head.
- **Origin of everything:** modelled or computed here. No outside assets, and no names of other games anywhere in the repository.
