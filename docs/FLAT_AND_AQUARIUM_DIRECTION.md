# TamoTank: Flat and Aquarium architecture direction

Decision recorded 2026-12-27 with Birdie. The immediate goal remains a convincing, smooth betta on an Android wallpaper; the full aquascaping editor, breeding and multi-fish management are explicitly later projects. No existing save needs to reset.

## Three independent axes

- **Resident / simulation** — species, rig, gait, fin dynamics, personality, care state, local position, navigation. The same resident swims in both modes and both viewpoints.
- **Environment** — Flat (the current `showcase` save value) is a 2D presentation surface behind the 3D fish: solid/palette, photo, later gradient and animated image/video. Aquarium (current `tank`) is physical world-space geometry: substrate, plants, rocks, driftwood, leaves, water and equipment. Keep each mode's settings and assets independent; changing environments must not recreate the pet or destroy a custom layout.
- **Camera** — Side is the default; Pond is overhead. Both look into the same scene using a different camera transform. Camera changes should not change fish whereabouts, care, decor coordinates or collision state. The wallpaper is a read-only viewer for the same state; the companion app edits it.

## What exists today vs what needs refactoring

The private 0.14 beta already has independently saved `view_mode`, `camera_view`, image backdrop keys/fit, and motion profile. `AquariumBackdrop.gd` owns the private image asset and 2D rendering; `TankRoom.gd` owns procedural 3D objects; `FishController.gd` and the rig adapter own swimming. These are useful seams, not a full aquarium editor.

Current bounds derive from the side camera's viewport, and the room regenerates from those bounds. That is fine for a screen-filling Flat display, but must NOT become the persisted coordinate system for an architected aquarium. Before adding authored decoration, extract a habitat descriptor and navigation boundary provider. Flat may use aspect-adaptive empty volume; Aquarium owns a fixed metric/normalized world volume independent of the screen, orientation, launcher offsets and camera. Cameras frame that volume; they do not size it. Aquarium and Flat can retain their separate skin/backdrop settings even as the legacy shared backwall migrates. Do not silently reinterpret old saves.

## Future aquarium foundation

- Versioned, local habitat document: stable tank ID, dimensions, substrate, lighting, asset/catalog IDs, world-space transforms, stable per-object IDs, seeded variation. Save transform data, not screenshots or generated mesh trees. Resolve missing assets gracefully; never remove user decor on catalog updates.
- Separately represent decorative appearance, simplified collision/avoidance geometry, and behavior affordances (resting leaf, secluded shelter, clear swimming lane, surface access). Build editor handles and navigation against that common document. Camera changes must preserve layout and resident positions.
- Use real aquascaping as inspiration: planted tanks, intentional hardscape, depth and negative space, species-appropriate habitat, places to rest or hide, room to explore. [Fish For Thought / Fish Tank Review](https://www.youtube.com/watch?v=L0l5YKungsU) is a user-favored design reference. These are product design inspirations, not a claim that every reviewed tank meets husbandry standards. Avoid punitive daily chores, forced purchases or death for missed check-ins.
- Keep material and rendering quality settings independent of editor state. Batch ordinary decor, use bounded materials/lights, inexpensive navigation proxies and scalable optional effects. Wallpaper playback must not run editor logic. Resource and frame-time budgets matter more than feature count on phone.
- Plan stable resident IDs and habitat queries to support multiple fish eventually; one resident remains the contract for the current milestone. No genetics/breeding implementation now.

## Acceptance checkpoints before the editor

1. Flat photo/solid and Side/Pond work on a real device, including wallpaper lifecycle, image selection and restored settings.
2. Camera switching never teleports a fish or changes care history, geometry, collision bounds or unlocked items.
3. Rotate/resize: Flat adapts to display; Aquarium retains stored object transforms and volume.
4. A small authored layout saved by ID loads identically in both views and survives edits/migration; missing asset renders a harmless fallback.
5. One shared obstacle query is used for swimmer navigation; camera/editor/wallpaper consumers cannot mutate committed habitat state inadvertently.

## 0.14 private Android checkpoint

Source: `1dd304e19659868e9cb6ab74e6b3f47711392ad4`. Exported with the exact Godot 4.7.2.stable.official.ed1daf0bf editor, matching previously built native wallpaper shell, ARM64 native fin runtime, Android build tools 35.0.1. Version 14 / 0.14-fluid-motion-study using the existing private beta package and certificate. Both licensed models are present only in the user-private APK; never upload them or the signing key to the repository. Local diagnostic assets excluded from final export. APK archive, signature, alignment, package/version and live wallpaper manifest verified. Matching engine headless backdrop, motion profile, pectorals, swim, whole-fish study and 60/125 Hz simulation soak passed. No physical Android device or graphical emulator available yet, and display-rate setting is not proof of high-Hz device rendering.

Testing on the user's phone is next; keep the original Classic profile available for comparison.
