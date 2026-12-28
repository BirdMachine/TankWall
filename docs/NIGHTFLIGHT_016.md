# Nightflight 0.16 — little expressive eyes

The two private purchased rigs have dedicated unanimated leaf joints for each eye and identical eye textures. The right eye has signed negative pose scale; preserve the sign and set an absolute factor, never accumulate it. Both Classic and Fluid can use the independently saved 1.00–1.24× shape control. The original stays default, and the shape change isn't tied to replacing colours or rigs.

Five original iris presets (Jackdaw, Moonstone, Honey, Mint, Orchid), custom color and pigment strength. Only the eye meshes receive an iris shader control. Their shared UV atlas gets a feathered ring mask with pupil and outer rim exclusions, catchlight preservation and original texture detail. Original is zero strength. No original image or paid asset is committed. The shared shader's body and fin materials remain untouched by iris settings. CPU diagnostic multiangle render verified visually; real device shader appearance remains to be checked.

Godot 4.7.2 headless suites passed: eye morph, iris style, frame meter, Flat gradient, customization and motion profile. Eye tests cover signed scale, stable pivot/head, repeatability, original restoration, both fish and motion profiles. Iris tests cover two UV rings, pupil and outside guard, wrapping, both fish, body shader unchanged, save migration and read-only wallpaper refresh. Some pre-existing dummy renderer warnings at scene teardown.

## Betta research leads (not speculative feature claims)

- [Neri 2020](https://pubmed.ncbi.nlm.nih.gov/31586279/) demonstrates sophisticated visual representations in Betta splendens. A fish that investigates visible cues rather than just following a dragged waypoint could feel more aware.
- [Luchiari 2016](https://pubmed.ncbi.nlm.nih.gov/26655891/) reports learned spatial orientation with and without color cues. In a future fixed Aquarium, stable landmarks, favourite sheltered spots and familiarity with rearranged decor can inform behavior.
- [Cantalupo et al. 1996](https://pubmed.ncbi.nlm.nih.gov/8804671/) documents consistent individual right/left eye use during threat and courtship lateral displays. This inspires an optional individual side-view preference for a curious inspection; it does NOT show that all casual curiosity exhibits that lateralization. Never induce perpetual aggressive flair.
- [Prey processing 2013](https://pubmed.ncbi.nlm.nih.gov/23612845/) measured slow head-bobbing movements during chewing/handling prey, not constant motion while cruising. After a successful snack, a small head-and-mouth processing beat would be biologically inspired.
- [Care and use of Siamese fighting fish](https://pmc.ncbi.nlm.nih.gov/articles/PMC9334006/) discusses bubble nests and surface breathing. A future habitat's true water surface, gentle surface visits and bubble nest detail could be lovely; don't treat the edge of a Flat phone screen as the surface and don't force fish into repetitive care chores.

No additional asset purchase as of this checkpoint. Preserve previous APKs for comparison.
