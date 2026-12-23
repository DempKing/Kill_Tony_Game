# Asset Approvals

Nothing has been partner-approved. **No** logo, likeness, recording, music,
architectural drawing or third-party asset is used.

| Asset | Status | Source |
|---|---|---|
| Characters (player, NPCs, panel, band) | Placeholder | 3D: Quaternius base bodies, animations and hairstyles (below) in `Character3D`, with the outfit painted on by a shader in each look's colors. `Portrait` renders the same figures for menus. |
| Crowds | Placeholder | Instanced people baked from the Quaternius bodies (`Crowd3D`) |
| District (buildings, street, props, street life) | Placeholder | 3D, built in code (`District3D`) from the layout in `data/venues/locations.json`; textured with Poly Haven surfaces; street furniture from Poly Haven models (below) |
| Comedy Mothership exterior | Placeholder, **original saucer-marquee design**, not the real building. Deliberately clean and upscale (satin panels, metal fins, glass lobby); early-career clubs like the Rusty Spur and the Cellar keep grimy textures | `District3D._build_mothership` |
| Title screen | Placeholder | The dive-bar stage from `Stage3D` |
| Interiors | Placeholder | 3D rooms, built in code (`Interior3D`) |
| Club / road / theater / arena stages | Placeholder | 3D, built in code (`Stage3D`: dive, lantern, cellar, secret, road club, theater, arena) |
| Street NPC figures | Placeholder | `Character3D`, driven by the hidden `StreetNpc` logic node |
| Kill Tony stage | Placeholder 3D blockout, **not architecturally accurate** | `KtStage3D` + `data/partner/kill_tony_stage_layout.json` (incl. `cameras_3d`) |
| Show logo / signage | Placeholder text only (`logo_asset` empty). The stage sign spells "KILL TONY" in a stock font; it is not the show's logo | `data/partner/partner_content.json` |
| Panel members, host, band | Placeholder figures and names | `data/partner/partner_content.json` |
| "Redban" name and lines | Pending partner review | `data/partner/partner_content.json` |
| Comedy Mothership name | Used as a location label per project spec; exterior is fictional | `data/venues/locations.json` |
| SFX (laughs, applause, stings) | Original, synthesized for this project | `tools/make_sounds.py` → `assets/audio/` |
| Music (band loop, street and room beds) | Original, synthesized for this project | `tools/make_sounds.py` → `assets/audio/` |
| UI icons | Original | `assets/ui/icons/` |
| Joke text | Original, written for this project | `data/material/components.json` |
| Fonts | Anton (titles), Barlow (text) and Patrick Hand (jokes), all SIL Open Font License, plus DejaVu Sans as a symbol fallback (Bitstream Vera/DejaVu license, free for commercial use) | engine; `assets/fonts/DejaVuSans.ttf` |
| Icon | Original placeholder | `icon.svg` |

## Poly Haven textures (CC0)
Surface textures come from [Poly Haven](https://polyhaven.com). They are
released under CC0 (public domain): free for commercial use, no attribution
required (credited here anyway). Each is the 1K diffuse map, downscaled to a
256px tile, in `assets/textures/polyhaven/`. 2D screens draw them through
`Materials`; 3D scenes map them triplanar through `Mat3D.surface`.

| Texture | Source | Used for |
|---|---|---|
| red_brick_03 | https://polyhaven.com/a/red_brick_03 | hostel and Lantern facades, Rusty Spur wall, interiors |
| factory_brick | https://polyhaven.com/a/factory_brick | Spur/Cellar storefronts, road-club stage |
| plastered_wall | https://polyhaven.com/a/plastered_wall | diner, coffee shop, apartments, mart, interiors |
| concrete_wall_003 | https://polyhaven.com/a/concrete_wall_003 | Mothership facade, Cellar stage, Kill Tony backdrop |
| asphalt_01 | https://polyhaven.com/a/asphalt_01 | road, alley, back lots |
| concrete_tiles_02 | https://polyhaven.com/a/concrete_tiles_02 | sidewalks, tiled floors |
| gravel_concrete | https://polyhaven.com/a/gravel_concrete | flat roofs |
| wood_floor | https://polyhaven.com/a/wood_floor | stage floors, interior floors |
| dark_wood | https://polyhaven.com/a/dark_wood | bar counters, panel desk, Redban's station, band riser |
| velour_velvet | https://polyhaven.com/a/velour_velvet | Lantern/theater curtains, panel chairs |
| corrugated_iron | https://polyhaven.com/a/corrugated_iron | Secret Show room |
| dirty_carpet | https://polyhaven.com/a/dirty_carpet | audience floors |

## Poly Haven models (CC0)
Since the 3D conversion, street furniture and stage props are Poly Haven
models, also CC0. Each is the 1K glTF with its textures downscaled to 256px,
in `assets/models/polyhaven/<id>/`, loaded through `ModelLib`. Some files hold
several variants (clean and rusty copies); only the named meshes are shown.

| Model | Source | Used for |
|---|---|---|
| street_lamp_02 | https://polyhaven.com/a/street_lamp_02 | lantern heads on the street-lamp poles |
| fire_hydrant | https://polyhaven.com/a/fire_hydrant | hydrants (clean variant) |
| metal_trash_can | https://polyhaven.com/a/metal_trash_can | sidewalk trash cans (clean variant) |
| utility_box_01 | https://polyhaven.com/a/utility_box_01 | utility boxes |
| potted_plant_02 | https://polyhaven.com/a/potted_plant_02 | sidewalk planters |
| exterior_aircon_unit | https://polyhaven.com/a/exterior_aircon_unit | rooftop AC units |
| bar_chair_round_01 | https://polyhaven.com/a/bar_chair_round_01 | open-mic bar stools |
| metal_stool_01 | https://polyhaven.com/a/metal_stool_01 | the stool on every club stage |
| round_wooden_table_01 | https://polyhaven.com/a/round_wooden_table_01 | Lantern Room tables |
| classic_laptop | https://polyhaven.com/a/classic_laptop | Redban's laptop |
| hanging_industrial_lamp | https://polyhaven.com/a/hanging_industrial_lamp | open-mic room lamps |
| wine_bottles_01 | https://polyhaven.com/a/wine_bottles_01 | bottles on the open-mic bar |

Buildings, the band's instruments and the stage risers are built in code
from boxes and cylinders.

## Quaternius models (CC0)
People and cars come from [Quaternius](https://quaternius.com). Every pack's
License.txt reads "CC0 1.0 Universal (CC0 1.0) Public Domain Dedication"; the
license files are kept next to the models. The packs were downloaded through
Quaternius' itch.io pages (the free "Standard" versions).

| Pack | Source | Files in `assets/models/quaternius/` | Used for |
|---|---|---|---|
| Universal Base Characters (Standard) | https://quaternius.itch.io/universal-base-characters | `characters/` (male and female bodies), `hair/` (six hairstyles) | every 3D person |
| Universal Animation Library (Standard) | https://quaternius.itch.io/universal-animation-library | `animations/ual_basic.res` (8 clips: idle, idle talking, walk, formal walk, sitting idle, sitting talking, dance, interact) | all character animation |
| LowPoly Cars / Realistic Car Pack | https://quaternius.itch.io/lowpoly-cars | `cars/` (sedans, SUV, sports car, taxi, police car) | parked cars |

What was changed:
- **Textures:** downscaled to 512px (eyes 128px).
- **Clothing masks:** `T_Male_ClothesMask.png` and `T_Female_ClothesMask.png`
  are new. `tools/prep_quaternius.py` bakes them from the body mesh.
- **Animations:** `tools/extract_ual_animations.gd` copied the 8 clips out of
  the 7.6 MB library. The full library is not shipped.
- **Recoloring:** car body paint is recolored in code. Skin, hair and clothes
  colors are applied by shaders.

The base bodies ship without clothes, so `Character3D` always paints a shirt,
pants and shoes over them.

## Real people
Tony Hinchcliffe (host) and Brian Redban appear **by name and role only**, in
`data/partner/partner_content.json`, flagged `approved: false`. Their figures
are generic placeholder looks (a stock Quaternius body with a generic outfit and
hairstyle in `Character3D`; `CharacterArt` in 2D), **not likenesses**. Guest
panelists are fictional. Stage positions (Tony at the host seat nearest the
mic, guests along the desk, Redban at a sound station) are a best-understanding
blockout in `data/partner/kill_tony_stage_layout.json`. They are not verified
against reference footage and should be checked by the partner.

## Process for approved assets
1. Put files in `assets/approved/<category>/` and list them here with the
   approver, date and scope.
2. Reference them from `data/partner/*.json` (for example `logo_asset`) and adjust
   the stage layout: panel, band, mic, backdrop, lighting, cameras, signage.
3. Flip the relevant `approved` flags.
4. Real-person dialogue must be reviewed as a unit in `data/partner/`.
