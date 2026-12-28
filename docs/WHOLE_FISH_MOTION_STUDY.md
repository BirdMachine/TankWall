# Whole-fish motion study (A → B → C)

Isolated experimental option. Default remains v0.13; not a release or APK.

## Asset decision
Keep the two purchased Gusai models. Their 77/72-joint rigs have actual spine and fin animation and the 3.0/3.733-second source clip samplers survived mobile optimization unchanged. Source triangle counts 330,509/329,951 became 49,531/43,337 in mobile glTF (visible Godot mesh counts 48,475/42,281). Indexed mesh shape sampling supports preservation of the fin outlines. Split-tail has more individually controllable rays; the broad lower fan of the fan-tail is driven by one joint, limiting internal fold control. A different rig or cloth deformation may eventually improve that region. There is no present reason to purchase another model.

Five user-provided reference recordings were examined for movement and silhouettes, not proprietary implementation. The apparent projected silhouette area varied around 1.9–2.74x between 10th and 90th percentiles; camera and scale affect this, so it is not an anatomical stretch measurement.

## Changes
- A: replace post-skin body shader bending with articulated posterior spine rotations; the fin roots and water inertia solver now follow the same skeleton. Preserve head, root translation, scales and authored facial motion.
- B: share the traveling-wave stroke phase with the thrust envelope, remove duplicate orientation easing, align each rig's nose to actual heading, and coordinate braking/curl/release and bank.
- C: independently sample authored pectoral rotations; conserve pectoral movement during hover; modest active root tuck and slower opening of articulated long fins, layered with the existing inertia solver. All changes are behind the opt-in whole_fish_study flag.

## Running the lab
Requires locally installed licensed models; nothing in this patch distributes them.
From a graphical Godot runtime, `godot --path godot_project --script res://scripts/MotionStudyShowcase.gd`.
Keys: S default side view / T overhead pond / B baseline toggle / 1–2 model variants.
The views share one fish without resetting it when switching camera.

## Checks and limits
Godot 4.8 headless math/pose study: 12 deterministic rate/variant cases at 30/60/120 Hz, zero invalid frames. Peak skeletal bend about 84° split / 87° fan, head alignment dot ≥0.99836, head displacement ≤2.5e-7 units, reversal threshold reached in about 0.64–0.67 s. Sixteen glass cases passed; maximum clamp correction <6e-8 units. Eight existing default regression scripts passed: test_swim, test_pivot, test_corners, test_fin_rig, test_fin_cloth, test_deep_fins, test_living_tank, and test_customization. New test_whole_fish_study covers the experimental behavior. These metrics do not establish biological realism or actual device FPS.

The supplied videos are private normal-speed 30fps offline raster diagnostic views of actual simulated skeleton/skin poses with approximate lighting. The pond's caustic field is concept art. A graphical Godot runtime, actual modifier callback/renderer path, Android lifecycle, thermals, and 120/125 Hz device performance remain to be validated before release. Headless rendering cannot exercise the graphics callback; no claim of rendered GPU validation is made.

## Future scope (not implemented)
- Side view remains the primary/default wallpaper.
- Optional top-down pond view, selectable from the shared care app. Both views should show the same fish/world and persisted care state.
- Investigate launcher-dependent wallpaper page offsets or swipes to change viewpoint; do not require support on all launchers. Provide a normal explicit view selector.
- Multifish is an eventual goal, not part of this iteration. Keep controller, rig, animation and per-fish state instance-scoped; tank/world owns population and later social/spacing interactions. No multiple-fish behavior or changes to fish care now.

## Follow-up flight: Study D and real app integration
- D: pectoral root animation remains source-authored; progressive delay bends the actual weighted distal ray joints, with smooth phase offset and mild inside/outside turn bias. The split-tail's stock pectoral clip animates only the root; the fan-tail has a few additional sparse tracks. Root/mid/tip angle variation during simulated hovering now reaches roughly 14° on each split-tail ray instead of essentially zero, and about 14°/20° on the fan-tail. The tail controller is unchanged.
- Motion page: a reversible **Classic / Fluid · experimental** profile selects the real resident's controller. Old saves preserve Classic. Shape and color/care history remain independent.
- World page: **Side / Pond · overhead** selects a dedicated camera viewing the same resident, not a new fish or a different save. Side is default. Bounds remain derived from the original side camera; pond touches project onto the fish's current horizontal plane. Palette preview restores the selected scene camera.
- World page: **Eco 30 / Balanced 60 / Display rate** selects wallpaper pacing. Display rate asks for the reported screen rate (fallback 120; cap 144). Physics cadence follows the high-rate choice rather than limiting movement to 60 Hz. This is a request to the engine, not a promise of launcher or device frame delivery. Existing visibility pause and memory-pressure 30 fps cap remain.
- World page: **Solid / Image** with fill-screen or fit-whole-image. A native filesystem picker (Android 10+ supported by Godot; verify on the actual device) imports PNG/JPEG/WebP into app-private storage under a content-addressed key. Validate file size and encoded dimensions before decode; scale long edge to 3072 and retain alpha. The separate wallpaper process reads the same immutable image and shared preference; it does not re-request the source URI or write care progress. A missing image falls back to the selected solid color. One image shared by both viewpoints for now; video/GIF not yet implemented.
- No breeder, additional fish, pigeon game, launcher page gestures, or commercial model changes.

### Verification / limits
Godot 4.8 headless: motion, care, palette, room, corner, pivot, fin rig, fin cloth, deep fins and new pectoral, motion/profile/overhead, and image import tests. Headless tests exercise the actual scene scripts and persisted settings but not GPU pixels. The mixed foreground/wallpaper fixture can emit a dummy renderer null-material warning on freeing a scene; assertions pass. D's private diagnostic video is normal speed, rendered offline from Godot poses; it is not a phone recording.
  
Pinned private Android host is Godot 4.7.2 and must not be exported with the available 4.8 engine. Use the private v0.13 rebuild archive and its documented host/SDK/signing workflow for an actual test APK. Do not publish either paid model, signing key, shell, source textures, or private traces. Public builds must use redistributable fallback assets.

### Actual device checklist
1. Install test APK over the private beta with the existing signing identity; verify old care, color and skin settings migrated intact.
2. Select Fluid and inspect long fins and pectorals from side and pond, both models, hover/dart and tight turns. Toggle Classic and verify fallback.
3. Open the native wallpaper picker with both cameras, test Android 10+ system image picker against local, gallery and document-provider images, verify cancellation/invalid file handling and reload from companion while wallpaper is running.
4. Measure display-rate setting on the actual phone/launcher (including high refresh if supported), inspect frame pacing, surface visibility/pause, background battery drain and memory trim; 30/60 remain available if high rate is costly.
5. Check portrait/landscape and multiple home pages. Do not interpret launcher offsets as a guaranteed page index; treat page-swipe switching as a later, measured launcher-specific experiment.

## High-frequency interruption fix
The long 125 Hz soak exposed a controller-level rest interruption bug: if a
caller set resting mid-pivot, the old target heading could survive and snap
on wake. Rest now releases that stale manoeuvre within the controller (the
care UI already did this). Fluid mode also uses explicit axis-angle steering,
signed dorsal recovery, and applies the terminal pivot heading before
returning to cruise. The short reversal, wall and head alignment cases remain
in their original tested range. The 90-second-per-case soak tests both rigs at
60 and 125 simulated Hz with autonomous exploration, follow, rest/wake and
curiosity; these are simulated time steps, not measured display FPS.
