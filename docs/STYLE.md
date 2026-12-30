# Look

Bright cartoon adventure on a sinking island. Big readable shapes, exaggerated proportions, late-morning sun, deep blue sky, puffy clouds, turquoise sea.

- **Shapes:** chunky and slightly crooked. Thick beams, fat rims, bevelled edges (0.04-0.12 m), tapered forms. Nothing thin or perfectly straight. Silhouette first, then two or three details, no noise.
- **Colour:** saturated and warm in the light, blue-violet in the shade. Only the palette in `src/view/look.gd`. Every part gets a gradient towards a darker, cooler bottom (`color2`).
- **Material:** one shared shader (`Look.solid()`), colour and occlusion live in the vertices. No textures, no photo look.
- **Fighters:** fat, bald-faced dodos: bulging eyes under heavy lids, huge hooked beak, stubby wings, pale belly, ammunition belt, guns a size too large. Told apart by body colour and one piece of headgear each. A chick is the same bird, small, with a big head under a hat that does not fit.
- **Origin of everything:** modelled or computed here. No outside assets, and no names of other games anywhere in the repository.
