# Makers

These are the scripts that made the game's pictures, maps, models and sounds.

You only need them to make one of those again, or to make a new one like it. You never need them to build, test or play the game: everything they make is already in `tex`, `data` and `snd`. Godot skips this folder because of the empty file `.gdignore`. Leave that file here, or the pictures in this folder end up in the game.

## Read this first: work on a copy

The scripts write straight into the game's folders, and the older ones overwrite newer files. So copy four folders, point the scripts at the copy, look at the result, and bring back only the files you want.

Windows (PowerShell), from the game's folder:

```
mkdir C:\hl-try
foreach ($d in 'tex','data','snd','shaders') { Copy-Item -Recurse $d C:\hl-try\$d }
$env:HL_GAME = 'C:\hl-try'
python tools\makers\posted.py
```

Linux or Mac:

```
mkdir /tmp/hl-try; cp -r tex data snd shaders /tmp/hl-try
HL_GAME=/tmp/hl-try python3 tools/makers/posted.py
```

Every script asks `where.py` where things are. You can start it from any folder.

| Name | What it is | Normally | Change it with |
|---|---|---|---|
| GAME | the game's folder | two folders up from here | `HL_GAME` |
| RAW | the free downloads the scripts read | `work/raw` | `HL_RAW` |
| TMP | what one script leaves for the next, and check pictures such as `cards.jpg` and `marks.png` | `work/tmp` | `HL_TMP` |

`work` is only on your own computer. It is not published. Keep its path in plain English letters: on Windows the picture library cannot open other ones.

After you bring a new picture or `.wav` into the game, open the project in Godot once so it imports it. Keep the `.import` files, they hold the settings.

## What to install

- Python (3.13 was used), then:
  `python -m pip install numpy scipy opencv-python pillow scikit-image scikit-learn trimesh embreex fast-simplification soundfile cairocffi`

The versions below are the ones used here. Newer ones should do.

| Package | Import name | Used by |
|---|---|---|
| numpy 2.5.3, scipy 1.18.1 | `numpy`, `scipy` | nearly all |
| opencv-python 5.0.0 | `cv2` | pictures, maps |
| pillow 13.0.0 | `PIL` | lettering, map marks |
| scikit-image 0.26.0 | `skimage` | `props.py`, `props2_hand.py`, `veg/maps.py`, `veg/papermap.py` |
| scikit-learn 1.9.1 | `sklearn` | `scan.py` |
| trimesh 5.2.6 with embreex 4.4.0 | `trimesh` | `props2.py` |
| fast-simplification 0.2.0 | `fast_simplification` | `props2_hand.py` |
| soundfile 0.14.0 | `soundfile` | sounds |
| cairocffi 1.7.1 | `cairocffi` | `tex.py` only. On Windows it also needs the Cairo library (it comes with GTK) |

- A C compiler, only for two small helpers: `enc.c` (packs sounds, with `qoa.h` by Dominic Szablewski, MIT licence) and `veg/rast.c` (draws plants). They are built into `work/tmp` the first time a script needs them. On Windows get w64devkit or MSYS2 and put its `gcc` on the PATH. This has not been tried on Windows yet.
- Node.js and `npm install -g gltfpack@1.3.0`, only for `scan.py` and `veg/scan2.py`.
- `curl`, only for downloading. Windows has it built in.
- Fonts, only for `posted.py`, `watch.py`, `props2_tex.py` (Open Sans, the variable font, from Google Fonts) and `veg/papermap.py` (TeX Gyre Bonum regular, italic and bold, and TeX Gyre Cursor regular, from ctan.org/pkg/tex-gyre). Put the files in `work/raw/fonts` if the system does not have them.
- ffmpeg is not needed. No script here calls it.

If something is missing, the script says what and stops.

## The order

Only start at the step you need. What matters is that a later script never runs before the one it builds on.

**Pictures, plants and maps**

1. `tex.py`. The very first textures. Only `leaf1.png` is still in the game. It overwrites 13 newer pictures, so never run it on the real folder.
2. `tex2.py ground`. Without the word `ground` it only makes the leaves and grasses.
3. `scan.py`, then `veg/scan2.py`.
4. `veg/cards.py`, then `veg/ground2.py`, then `veg/trees2.py`.
5. `treeline.py`. It changes `holly.png` and `bare.png`, so `veg/trees2.py` has to run before it. To run `veg/trees2.py` again later, first copy `holly_13.png` and `bare_13.png` over `holly.png` and `bare.png`.
6. `veg/maps.py farm pocomoke`, then `veg/papermap.py`, `veg/edge.py` and `shade.py`.
7. `sign.py`, then `scrape_marks.py`, which draws a better scrape over the one from `sign.py`.

`props.py`, `props2_tex.py`, `props2.py`, `watch.py`, `posted.py`, `barn.py` and `mesh.py` can run at any time (`props2_tex.py` uses two pictures from `tex2.py`).

Two scripts start from a copy that is kept here, so they can be run again and again: `treeline.py` from `holly_13.png` and `bare_13.png`, `veg/edge.py` from `veg/farm.json_13` and `veg/farm_p.bin_13`. If you change `veg/cards.py` or the farm in `veg/maps.py`, replace those copies with the new files.

**Sounds**

1. `hr.py`, then `sounds.py`, then `pack.py`. They leave `hr.npz` and `bank_raw` in TMP. The later scripts measure against these, so they are needed even though almost none of those first sounds are left. They also put the very first bank in the copy's `snd`. To go on from the finished bank, copy the finished `bank.*` back in after this step.
2. `sounds2.py`, then `sounds3.py`.
3. `sounds4.py <the snd folder>`.
4. Copy `air`, `wind_low`, `wind_leaf`, `night` and `rain.wav` from `snd` to `work/tmp/sndold`. Then `even.py`, then `even2.py`. The second one keeps the loops it started from in `work/tmp/snd_15`. Delete that folder if you make the loops again.
5. `sounds5.py <the snd folder> bank`.
6. `wind.py`, last. `sounds3.py`, `even.py`, `even2.py` and `rustle.py` all write older versions of `wind_leaf.wav`.

To add a new sound to the bank, copy `sounds5.py`, put your sound in place of the rustles and its name in `MINE`, and run it on a copy of the finished `snd` folder. It adds the sound behind the ones already there and touches nothing else. It needs step 1, but not the private recording.

## What each script makes

"Same" means: run on 1 January 2027 on Linux, on a copy of the game, and every file the game still has from that script came out the same, byte for byte. Files that are zipped inside (`_h.bin`, `_p.bin`, `_s.bin`) carry the time they were made, so there only the contents are the same. On another computer a few pixels can come out a little different. On Windows only the paths, the messages and `feet.py` have been tried, with the Windows version of Python.

| Script | Makes | Needs | Checked now? |
|---|---|---|---|
| `tex.py` | `leaf1.png` (and old files nobody uses) | nothing | same |
| `tex2.py` | `litter`, `litter2`, `turf`, `bark` to `bark4`, `leaves`, `oakleaf`, `grass`, `tall`, `golden`, `wisp`, `blade`. Also `beechleaf`, `twigs`, `briar`, which the game no longer uses: delete them | ambientCG 2K, Poly Haven bark_willow_02 | same. It skips `cedar.png` (not in the game any more) unless there is a picture `fir.png` in TMP |
| `barn.py` | `planks`, `tin`, `concrete` | Poly Haven previews | same |
| `scan.py` | `data/scan.*`, all `s_*.png` except fern | Poly Haven models, gltfpack, internet the first time | same |
| `veg/scan2.py` | `data/scan2.*`, `s_fern` | Poly Haven fern_02 and dry_branches_medium_01, gltfpack, internet the first time | same |
| `veg/cards.py` | `pine`, `pinetuft`, `holly`, `gum`, `bare`, `greenbriar`, `reeds` | C helper. 3 minutes | same as the game or as `holly_13`, `bare_13`. Only `pinetuft.png` differs: the game's one is older and softer. With the four numbers in the note in `needles()` it comes out the same |
| `veg/ground2.py` | `straw`, `sand`, `mud`, `pinebark` | Poly Haven textures, all that `tex2.py` needs, C helper. 2 GB of memory | same, in a copy of the script that works in strips to save memory |
| `veg/trees2.py` | `data/veg.*`, `faraway`, `snagbark`, `cypbark` | the pictures from `tex2.py`, `cards.py`, `ground2.py`, C helper. About 2.5 GB, 4 minutes | same, in a copy of the script that does one colour at a time to save memory |
| `treeline.py` | `treeline`, `holly`, `bare` | `faraway.png` | same |
| `veg/maps.py` | both maps: `data/farm*`, `data/pocomoke*`, `splat_`, `zone_`, `feel_`, `under_`, `canopy_` pictures | `veg/farm_old*` (the first farm, kept here), C helper | same. The farm comes out as first planted; `edge.py` finishes it |
| `veg/papermap.py` | `paper_farm`, `paper_pocomoke` | `maps.py` (both maps) just before, fonts | same |
| `veg/edge.py` | the brushy field edge: final `data/farm.json`, `farm_p.bin` | `splat_farm.png` | same |
| `shade.py` | `data/farm_s.bin`, `pocomoke_s.bin` (where the sun gets through) | `veg.json` and both finished maps | same |
| `sign.py` | `sign_rub`, `sign_prints`, `sign_bed`, and their `.import` files | `mud.png`, `litter.png.import` | same (Godot fills in the rest of the `.import` files) |
| `scrape_marks.py` | `sign_scrape`, the map marks `mark_*` | `litter.png`, `paper_pocomoke.png` for its check picture | same |
| `posted.py` | `posted.png` | font | same |
| `watch.py` | `prop_watch`, `prop_thermo` | font | same |
| `props.py` | `data/props.*`: bow, quiver, grunt call, small gear | nothing | same |
| `props2_tex.py` | the other `prop_*` pictures | ambientCG 1K, `leaves.png`, `bark.png`, font | same |
| `props2.py` (with `p2lib.py`, `props2_hand.py`) | `data/props2.*`: stands, climber, compass, binoculars, gloved hands | nothing | same |
| `mesh.py` | `data/mesh.*`: the tree the ladder stand leans on | nothing | same |
| `feet.py` | `feet.gdshader`, `drift.gdshader` | `ground.gdshader`, `carpet.gdshader` | out of date. Both were changed by hand afterwards. Do not run it over the real ones |
| `hr.py` | `hr.npz` in TMP: how sound reaches each ear | the slab package | same |
| `sounds.py`, `pack.py` | `bank_raw` in TMP, `mert`, `call`, `nock.wav` | three ESC-50 clips, `hr.npz`, C helper | same |
| `sounds2.py` | `breath.wav` | one ESC-50 clip | same |
| `sounds3.py` | the first part of `bank.bin` and `woods.bin`, `cloth`, `creak`, `rung`, `draw`, `letdown`, `shot`, `heart`, raw loops | Freesound, `hr.npz`, `bank_raw`, C helper | same |
| `sounds4.py` (with `walk4.py`) | adds footsteps, water, briars, more birds; `climb_`, `clink`, `rope`, `paper`, `compass_open`, `dawn` | Freesound, and for `bank` the private footstep recording and about 2 GB of memory. C helper | same. `bank` in a copy that saves memory |
| `even.py`, `even2.py` | `air`, `wind_low`, `night`, `rain` as they are now | the five loops in `work/tmp/sndold` | same |
| `rustle.py` | finds the leaf rustles for `sounds5.py` | Freesound 750284, `even2.py` first | same |
| `sounds6.py` | makes `bleat`, `rattle`, `rake`, `ratchet`, `zip` and `bike_` out of nothing but sums. Run it from the project folder: it writes straight into `snd` | plain Python, nothing else | same |
| `sounds5.py` | adds the rustling deer steps: final `bank` and `woods` | `hr.npz`, `bank_raw`, `even2.py` first, C helper | same |
| `wind.py` | `wind_leaf.wav` | Freesound 209339 | same |
| `fs4.py`, `src_ext/*.py` | search and download (see below) | internet | their paths were tested without internet. They last fetched files at the end of December 2026 |

Not made by a script here:

- `mert0.wav` to `mert5.wav` were cut by hand from a private recording.
- The steps on sand and pine needles come from a private footstep recording. Without it `sounds4.py` stops at its `bank` part and says so. Nothing is lost: the finished steps are in `snd/bank.bin`. Whoever has the recording saves it as `work/raw/snd/walk_recording.wav` (one channel, 44,100 Hz).
- The deer in `deer` was made somewhere else. The rest of the shaders were written by hand.

## The downloads

None of these sites needs a key or an account for this. Run these from the game's folder.

**Poly Haven** (CC0)

```
python tools/makers/src_ext/get.py tex 2k bark_willow_02 forest_ground_04 forrest_sand_01 brown_mud_leaves_01 pine_bark
python tools/makers/src_ext/get.py diff 1k weathered_plank_siding worn_corrugated_iron concrete_wall_006
python tools/makers/src_ext/get.py model 1k shrub_02 shrub_04 searsia_lucida dead_tree_trunk dead_tree_trunk_02 tree_stump_01 rock_moss_set_01 rock_moss_set_02 dry_branches_medium_01
python tools/makers/src_ext/get.py model 2k fern_02
```

Keep only one size of each model. With two sizes in the folder the scripts may pick the wrong one.

**ambientCG** (CC0)

```
python tools/makers/src_ext/acg.py 2K Ground011 Ground013 Grass004 Bark001 Bark007 Bark012 LeafSet011 LeafSet030 Foliage001 Foliage002
python tools/makers/src_ext/acg.py 1K Scratches003 Scratches005 PaintedMetal006 Rust003 Rust004 Rubber004 Fabric061
```

**Freesound** (CC0 and CC BY). The titles and makers are in `CREDITS.txt` in the game's folder. `src_ext/CREDITS.txt` is the shorter list from an early version. Anything new you use has to be added to `CREDITS.txt`.

```
python tools/makers/src_ext/fs.py g 66631 114300 179996 204045 209339 209399 216221 249159 251464 261385 265582 329599 329601 334252 342932 344226 379176 384918 391946 392406 405452 423346 447931 455063 464787 467414 503262 512083 513945 541254 574255 574284 578067 578453 618113 628400 635875 636744 663304 683586 683793 683958 684815 703254 703459 708408 726887 736280 737543 750284 766038 770088 797992 797993 797994 804828 811204 816601 827322 837948 846422 850705 857163 880238
```

Of 857163 (night crickets) only the first 4,500,001 bytes were used. With the whole file `night.wav` can come out differently. `fs.py s words` and `fs4.py words` search for new sounds.

**For step 1 of the sounds**

- ESC-50 (github.com/karoldvl/ESC-50, folder `audio`): `4-117630-A-25.wav`, `1-56233-A-9.wav` and `4-188287-A-9.wav`, into `work/raw/esc`. Nothing of these three can be heard in the game any more, only the loudness of the first sounds is still measured. The three clips are CC0, but the collection as a whole may not be used commercially.
- The KEMAR head measurements (MIT Media Lab), which every directional sound uses, come inside a Python package: `python -m pip download slab==1.8.2 --no-deps -d work/raw/slab`

Nothing from OpenGameArt is used.

## Left out

The first map's script (only the part that is now `mesh.py` is still needed), the older deer, and older versions of `props.py`. Nothing here or in the game uses them.
