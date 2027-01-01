# Hunting Limited: handoff

Everything the next session needs to carry on with the game. Written January 1, 2027, at version 1.7.2.

Read all of it once. After that, use it to look things up.

1. [Where things stand](#1-where-things-stand)
2. [How to work with Jeremy](#2-how-to-work-with-jeremy)
3. [How the game is put together](#3-how-the-game-is-put-together)
4. [Build, test and post, step by step](#4-build-test-and-post-step-by-step)
5. [Design rules and decisions](#5-design-rules-and-decisions)
6. [What was tried and dropped, and why](#6-what-was-tried-and-dropped-and-why)
7. [Lessons that cost time](#7-lessons-that-cost-time)
8. [Known problems, unfinished work, and what's next](#8-known-problems-unfinished-work-and-whats-next)
9. [What isn't here](#9-what-isnt-here)
10. [What has and hasn't been tested on Windows](#10-what-has-and-hasnt-been-tested-on-windows)

---

## 1. Where things stand

- **Version 1.7.2 is out.** Players get it from the start screen. The source here is exactly that version, and a build from this copy comes out byte for byte the same as the file players have.
- The game is finished enough to play every day: two properties, a 28-day November season, saves, tags and scoring, trail cameras, a ladder stand and a climber, and deer that see, hear, smell and remember.
- **One thing is waiting on Jeremy:** he hasn't yet said whether 1.7.2 stopped the white flash on deer, which he saw in the woods and on the trophy page in 1.7 and 1.7.1. Ask him before doing anything else. If it's still there, go to section 7 first.
- Nothing else is half done. What comes next, in order, is in section 8.

Three places hold the project:

| where | what |
|---|---|
| branch `source` | this: the whole Godot project, the tools and these notes |
| branch `main` | the public page, and the files players' games fetch when they update |
| Releases, `v1.1` | the installer new players download. It still holds version 1.1 and then offers the newest update |

---

## 2. How to work with Jeremy

He makes this for himself, his friends, and anyone who finds the page. He knows deer and hunting far better than any notes do, and he is not a programmer.

- Use plain words. Say what changed in the game, not in the code.
- Do all the technical work. He plays, looks, listens and decides.
- When he describes something odd, get a picture or a video of the exact moment before deciding what it is.
- If something needs his say, put it aside, carry on with the rest, and ask at the end.
- Tell him how it's going during long jobs.
- Show him what he asked for, tested. If part of it couldn't be tested, say which part.
- **Ask before anything becomes public:** a version, the source, an issue, a comment, a release, the page's text.
- **The page is public.** Nothing personal goes on it: no hunt logs, no saves, no user folder names, no email address, no photos or recordings he sent for reference.
- His real season is on his computer. Tools and tests must never touch it. `tools/hl.py` takes care of that. Starting the game any other way, by double-clicking it in `work/play` or pressing play in the Godot editor, uses his real season. Section 4 says how to run something by hand safely.

---

## 3. How the game is put together

Godot 4.5.1, GDScript, the Forward+ renderer, Windows. No plugins and no C#.

### What a player has on his computer

| file | what it is |
|---|---|
| `Hunting Limited.exe` | the plain Godot 4.5.1 release program, renamed |
| `Hunting Limited.pck` | the base game, version 0.3. It never changes |
| `update.pck` | everything that differs from the base: nearly the whole game by now, about 290 MB |
| `Previous update/` | the version before, so he can go back |
| `override.cfg` | only on computers with few processor threads. The game makes it itself |
| `hunt_log.txt` | what the deer noticed and why. Reading it spoils the hunt |

Saves and settings are in `%APPDATA%\Godot\app_userdata\Whitetail - Evening Sit`: `season.json`, `season_2.json` and so on, and `settings.cfg`.

The game starts in `boot.gd`, which lays `update.pck` over the base game and then opens `main.tscn`.

### Never change these

Changing any of them breaks the game for people who already have it, unless everyone runs a new installer.

- **The project's name in `project.godot`**, "Whitetail - Evening Sit". It was the game's first name, and it decides where saves are kept.
- **`tools/base/`**, the program and base pack every player already has.
- **The Godot version.** Players have the 4.5.1 program. An update can't replace it.
- **The address in `scripts/updater.gd`** and the layout of `version.json`, `pieces/` and `versions/` on `main`. A player's game reads `versions/<its own version>.json` to know which pieces it already has, so old ones stay there for good.
- **Old saves have to open.** Anything new that's kept in a save needs a default in `load_()` in `scripts/season.gd`.
- **`boot.gd` and `boot.tscn`** run from the base pack before the update is laid over it, so a change there never reaches anyone. Keep `boot.gd` free of references to the game's scripts.

And two limits that come from the same thing:

- **Project settings don't reach players in an update,** because the engine has read them before `update.pck` is loaded. Set such things from code when the game starts.
- **New scripts don't use `class_name`.** They arrive in an update, after the engine has started, so don't count on it knowing new names. Use `preload("res://scripts/x.gd")`, as `stands.gd` and the newer files do. The names that already exist (`Land`, `Air`, `Ears`, `Buck`, `Bow`, `Hud`, `Scenery`, `Squirrel`) are fine.

### The scripts

The code is dense, with long lines and a plain-English comment above most functions. Those comments are the best guide to it.

| file | what it does |
|---|---|
| `boot.gd` | loads the update, then the game |
| `scripts/main.gd` | the hunt itself: time, weather, the hunter's body (walking, cold, heart, scent), keys, menus, how a hunt ends, and every built-in test. `VERSION` is near the top |
| `scripts/buck.gd` | every deer's mind: nose, ears, eyes, nerves, habits, what he does next, how far he goes when hit |
| `scripts/season.gd` | saves (12 slots), the deer that live on each property and what they remember, tags, scoring, the next year |
| `scripts/trails.gd` | works out each save's own deer trails over the real ground. They shift a little every season |
| `scripts/sign.gd` | rubs, scrapes, tracks, droppings and beds along those trails |
| `scripts/land.gd` | the ground: heights, trees, brush, cover, and the twigs an arrow can hit |
| `scripts/scenery.gd` | draws the woods: trees, ground, grass, light, sky, fog, shade, and the graphics settings |
| `scripts/air.gd` | wind, evening thermals, and where your scent goes |
| `scripts/ears.gd` | sound. Deer, squirrels and arrows are stored ready-filtered for 24 directions around a real head, and other sounds for fewer, so headphones tell front from back. Also distance and echo |
| `scripts/bow.gd` | the bow in your hands, the pins and the arrow's flight |
| `scripts/gear.gd` | what's in your hands, and how long it takes to change it |
| `scripts/stands.gd` | ladder stand, climber, bow hook, compass with watch and thermometer, gloved hands |
| `scripts/cams.gd` | the four trail cameras and their pictures |
| `scripts/chart.gd` | the paper map |
| `scripts/hud.gd` | sight pins, binoculars, rangefinder |
| `scripts/pages.gd` | settings, how to play, trophies, trail camera pictures, deer you've seen, report a bug |
| `scripts/keys.gd` | what every key does, two keys for each action |
| `scripts/trail.gd` | blood |
| `scripts/squirrel.gd` | squirrels |
| `scripts/updater.gd` | finds, fetches, checks and installs updates |
| `scripts/deer_kit.gd` | the one place that says which deer the game uses |
| `scripts/kin.gd`, `scripts/horns.gd` | left from the first deer. Kept only to match bucks in old saves to new ones |

### The deer

Everything you see of him is in `deer/`, and `deer/README.md` explains how the game talks to it. In short: the game says where he goes and what he's doing (`pose`, with a word such as `walk`, `graze` or `peer`), and the body works out every movement.

| file | what it does |
|---|---|
| `body.gd` | puts him together, chooses how finely he's drawn, answers where an arrow hit |
| `move.gd`, `gait.gd`, `fit.gd` | every movement: gaits with planted feet, looking, bedding, falling; the shape of each body |
| `breed.gd` | what one number turns into: body, coat, marks, age |
| `kin.gd`, `horns.gd` | who each buck is from year to year, his score and his nickname |
| `antler.gd` | grows his rack. Size by age is the `SIZE`, `MASS` and `POINTS` tables near the top |
| `hide.gd` | the skin in several levels of detail, and the hair |
| `*.gdshader`, `*.gdshaderinc` | skin, hair, antlers and how light falls on them |
| `deer.tres` | the sculpted deer, already baked |

### The rest

- `shaders/`: ground, leaves, bark, water, sky, blood, gear. Ground, leaves, bark and litter share their light in `sun.gdshaderinc`, which also limits how bright their shine can get. Water, blood, the gear's metal and cloth, and scrapes have their own, without a limit.
- `data/`: the two maps (`farm.*`, `pocomoke.*`), plants, props and scanned models, packed for the game to load itself. `*_s.bin` is the soft shade far trees throw.
- `tex/`: textures. `snd/`: sounds. Most are packed in `bank.bin` and `woods.bin`.
- `fonts/`, `CREDITS.txt`.
- `tools/`: building, testing, posting, the installer, and `tools/makers`, the scripts that made the textures, maps and sounds. Godot ignores this folder.
- `work/`: made by the tools. Never on GitHub, and safe to delete.

### How a deer thinks

`buck.gd`, in one page, because this is what will be worked on next.

- He is always in one state: bed, travel, stage, feed, alert, curious, chase, flee, hit, down, gone or laid.
- He walks a trail in small random choices: amble, stop, look, nibble a bush. Evenings go from bed to food, mornings run backwards.
- `alarm` runs from 0 to about 1.2. Past 0.85 he runs, a little sooner from his bed or with your scent in his nose, later behind a doe. It calms slowly.
- **Hearing:** loudness less distance, against the wind and his own steps.
- **Sight:** movement counts most, then an upright shape close by, light, angle and height. Deer rarely look up. What he sees builds up over time, and he stares longer when he's far away, which gives you time to freeze.
- **Scent** mostly puts him on edge. Only a jumpy deer with a strong noseful runs from it.
- **Grunts:** a buck may get curious and circle downwind. Does don't come to them, they only look up for a few seconds. More than three calls, or calling while he stares, hurts.
- **The mert** stops him and puts him on alert.
- **At the shot** he may duck, depending on his mood.
- Each buck has his own boldness, and a wariness that grows when he's spooked and carries over from day to day. A missed or badly scared buck stays away a day or two.
- A buck chasing a doe hardly notices you. She notices a little. Button bucks wander and aren't careful.

---

## 4. Build, test and post, step by step

### What to install

| what | why | paste this in PowerShell |
|---|---|---|
| Git for Windows | downloading and posting the project | `winget install -e --id Git.Git` |
| Python 3.9 or newer | runs the tools. Nothing extra to add to it | `winget install -e --id Python.Python.3.13` |
| GitHub CLI | the list of bugs and ideas | `winget install -e --id GitHub.cli`, then in a new window `gh auth login` (GitHub.com, HTTPS, sign in with the browser). Jeremy has to do the signing in |
| NSIS | only for making a new installer | `winget install -e --id NSIS.NSIS` |

They can also be downloaded from git-scm.com, python.org (tick "Add python.exe to PATH"), cli.github.com and nsis.sourceforge.io. Quit and reopen the Claude app afterwards, or it won't see them.

Godot isn't on the list: `setup` fetches the right one and checks it. Leave about 5 GB free, and keep the project out of OneDrive (Documents and the desktop often are in it). A short path such as `C:\HuntingLimited` is best, because the engine makes very long file names.

**Before the first commit** on Jeremy's computer, give this project GitHub's stand-in address for his account. Commits are public, and without this they'd carry whatever real address Git knows. `post` refuses to go on without it.

```
git config user.name JeremyTheEsh
git config user.email 37585087+JeremyTheEsh@users.noreply.github.com
```

### The one command

Everything goes through `tools/hl.py`, run from the top of the project. If Windows doesn't know `python`, use `py`.

```
python tools/hl.py setup        once on a new computer, or any time something seems off
python tools/hl.py status       which version is here, which one players have
python tools/hl.py build        the finished game, in work/play
python tools/hl.py test         every check
python tools/hl.py pictures     pictures to look at
python tools/hl.py play         try the build with a copy of the season
python tools/hl.py practice     everything posting does, without posting
python tools/hl.py post         make it public (only with --approved). "post source" for the source alone
python tools/hl.py live         check that players really get it
python tools/hl.py run ...      any of the game's own test switches, safely
python tools/hl.py installer    a new setup program
```

Run `python tools/hl.py` by itself for the short help. What each step printed is kept in `work/logs`. On a slow machine without a graphics card they took: `setup` 5 minutes, `build` half a minute, `test quick` 2 to 3 minutes, `test` 11 to 13, `practice` half a minute, an installer 5. The first `build` also downloads 280 MB. Give them a long time limit or run them in the background, one at a time. If one is cut off halfway, the Godot or the game it started may still be running. Stop that before trying again.

### Making a version

1. **Start clean.** `git pull`, then `python tools/hl.py status`.
2. **Make the change.** Run `python tools/hl.py test quick` as you go (a few minutes), or only what you touched, such as `test deer saves`.
3. **Raise `VERSION`** in `scripts/main.gd`. Players' games only update to a higher number.
4. **Write `tools/whats-new.txt`:** the version on the first line, then one or two notes in a player's words, at most 62 letters each. The start screen has no room for more.
5. **`build`.** It packs everything that differs from the base game, keeps untouched pictures exactly as players already have them so nobody downloads them again, and starts the result in the real Windows program.
6. **`test`.** All of it, on this exact build. `post` refuses anything else.
7. **Look at it.** `pictures`, and open every one. Most things that went wrong in this game were seen, not reported by a test.
8. **Have a fresh agent that didn't build it test it,** from the build in `work/play`, before Jeremy sees it. Give it these notes and what changed, and ask it to try to break it.
9. **Let Jeremy try it:** `python tools/hl.py play`. It opens the build with a fresh copy of his season, and nothing he does there touches the real one. `play --keep` carries on from his last try. (`play --my-season` uses the real one. Only if he asks for that.)
10. **`practice`.** A pretend player on the version that's out now updates from a pretend page on this computer. It tells you how much players will download.
11. **Commit the source,** then show Jeremy what's new, how big the download is, and what couldn't be tested. **Ask if you may post it.**
12. Only after a yes: **`post --approved`**, then **`live`**, which waits for GitHub and updates a pretend player from the real page.
13. Update this file and the list on GitHub.

Credits: when a new texture, model or sound comes in, add it to `CREDITS.txt` and copy that file over `data/credits.txt`, which the game's Credits page shows. The `files` check makes sure they match.

### Ending a session

Update this file and commit. `python tools/hl.py post source` looks for anything that shouldn't be public and lists what would go out. Show Jeremy that list. After a yes: `post source --approved`. Players notice nothing until `main` changes.

### Changing the public page

The page people see is `README.md` on the `main` branch. `practice` starts from a fresh copy of that branch in `work/site` every time, so to change the page: edit `work/site/README.md`, show Jeremy, and after a yes commit and push it from that folder, with the stand-in address. Its download button points at release `v1.1`. A new release needs a new address there.

### The checks

`test` runs these. `test quick` leaves out the ones marked slow, windowed or built.

| check | what it covers |
|---|---|
| `files` | nothing personal, damaged or too big for GitHub |
| `scripts` | every script, scene and shader file loads |
| `deer` | the body: family, saves, every gait, bedding, hits, falling |
| `antlers` | typical size by age, and how rare big racks are |
| `rules` | keys, tags, scoring, cold, scent, how far a hit deer goes, held against what's normal in 1.7.2 |
| `saves`, `days` | save pages, mornings and evenings, a new season |
| `oldsave` | a save made by version 1.6 opens with nobody missing |
| `cameras`, `trails`, `gear`, `ladder`, `climber`, `chase` | what they say |
| `hunt-farm`, `hunt-pocomoke` (slow) | the computer plays a whole evening |
| `flash` (windowed) | no dot on a deer is bright enough to set off the white flash |
| `built` | the finished game in the real Windows program |

**What they don't cover:** whether deer behave like deer, and a hunt from the shot to the tag. The two evenings often end without a shot. Before rebuilding how deer decide, write checks for that first.

To use any of the game's own test switches by hand (search `main.gd` for `test.has(`), go through `run`, which gives the game a pretend user folder. **Without that, `--saves` and `--days` would erase real saves.**

```
python tools/hl.py run --play=1 --stow
python tools/hl.py run --census=4                        how near deer come over four hunts (slow: a minute or more for each)
python tools/hl.py run --play=1 --allday --cfg-go=330    a whole day in the stand, reported every half hour (slow)
python tools/hl.py run --window --bench                  the speed of the graphics card. Leave the window alone
```

Add `--window` for anything that has to be drawn. `--stalk` and `--sim` are older than some of the gear and print script errors. A seed gives the same weather, not the same hunt.

### Pictures

`pictures` takes the usual set. `pictures farm deer` takes those two. For anything else:

```
python tools/hl.py pictures spots --map=farm --v="mine:40,40,0.8,-0.06,0.3"
python tools/hl.py pictures lineup --deer=20:4:b:up:0:0:60:side,31:3:d:graze:0:0:60:side
```

A view is `name:x,z,yaw,pitch,light`. Light is 0 in full day, 0.3 in good evening light, 1 at dusk and 1.6 in the dark. `tools/gd/clearspots.gd` finds places with an open view. The codes for deer are at the top of `tools/gd/lineup.gd` and `tools/hlpics.py`.

### How an update travels

`build` makes `update.pck`. `practice` cuts it into pieces, each named after its own fingerprint, with cuts at the edges of the bigger files, so a change to one thing leaves the other pieces alone. `version.json` lists them in order. A player's game fetches only the pieces it lacks, checks each one and the whole, keeps the old version, swaps in the new one and restarts. Updates install on the start screen and never during a hunt.

---

## 5. Design rules and decisions

These are Jeremy's. Don't undo one without asking.

### What the game is

- A realistic, immersive whitetail bowhunting game that asks for patience. Slow and hard is the point. Most other hunting games felt like arcades to him.
- First person. Real-feeling deer, wind, sound and sight. Headphones matter.
- Fixed maps, never random ones: a small farm, and Pocomoke woods on Maryland's Eastern Shore, about four times the size, with tall pines, holly, greenbrier, an old road, a pond, clearings and a swamp.
- One bow and one player for now.
- A hunt is roughly half an hour.
- Good, free materials from anywhere, always credited.

### What the game tells you

- **It never says why a deer spooked.** In normal play, and when talking with Jeremy about a hunt he's in the middle of, don't explain it unless he asks.
- Nothing may give a deer away: no glow, no outline, no marker, no sound cue. The heartbeat only starts once the player has clearly seen the deer, or it works like a radar.
- The paper map never shows where you are. Players mark their own cameras and sign.
- The clock is only on the compass.
- How to Play explains the controls and the basics without giving the hunting away.
- An easier mode with hints may come later, separate from the normal one.

### Hunter and gear

- The bow hangs on a hook until you take it down. Every tool takes time to pick up. With the bow in hand you can use the grunt tube, the rangefinder and the compass. Binoculars and wind powder need both hands.
- At full draw only the mert works. It's your own voice.
- No zoom when aiming. A peep sight, small pins that stay apart, with a bigger gap between the last two. About 280 feet per second, 60 yards at most.
- Cold, sweat, holding too long and buck fever all move the pin.
- Climbing empties your hands.
- Shift crouches and is slow and quiet. Ctrl is fast and loud. There's no separate crouch key.
- The climber makes walking a little louder.
- Brush turns arrows.
- The headlamp is red first. Pressed again right away it's white, and then off. White light gives you away.

### Deer

- Smart, not skittish. They rarely bolt from scent alone, and they mostly leave without blowing.
- They look up less than they look around.
- They remember. The same bucks are there next hunt and next season, and should be recognizable from year to year.
- In the rut bucks chase does, and those bucks barely notice you.
- Does don't answer grunts.
- Antlers look like Maryland deer: a bit uneven, often odd, sized right for the age. **Big racks are rare.** Online samples are mostly trophies, so check against the numbers in the `antlers` check.
- A spine hit drops him at once. A heart-shot deer doesn't go far. Gut and liver need time.
- Squirrels can be mistaken for deer by their sound, not by their rhythm, and there aren't many.

### Season, tags and score

- November 3 to 30. Morning and evening hunts on the same day, going out when you choose and leaving when you want. Time runs just under six times real speed.
- Limited tags, and you choose how many when you start a save. Scored like real antlers, in inches. Does count for less.
- An antlerless tag covers does, button bucks, and spikes under 3 inches. A deer over your limit takes its score off yours.
- Several saves. Speeding up time is chosen for each save and marks it for good, because of bragging rights.
- Every save has its own trails and sign. Trails shift a little each year and sign starts over.
- Four trail cameras, none hung at the start, and a name for each.
- Weather is given, not chosen. You dress for it.

### Look and sound

- Dark when it's too dark to shoot, tapering down to it, with no white haze on the horizon.
- Posted signs mark the edge of the property.
- Brush and leaves must not thrash in a high wind.
- Scrapes are dark pawed dirt beside a sapling. Rubs are easy to miss.
- Far-off sounds should sound far, not just quieter, but without heavy echo.
- The wind in the leaves is the one he called "wind c" (`snd/wind_leaf.wav`).
- Testing tools (speed up, skip, brightness, how deer are drawn) live in their own part of Settings and are off for new players.

---

## 6. What was tried and dropped, and why

| dropped | why |
|---|---|
| Starting in the stand, and choosing the weather | the walk in and dressing for the day are part of the hunt |
| Choosing how long to sit | pick when you go out and leave when you like |
| The clock in the pause menu | it's on the compass now |
| A separate crouch key | joined with slow walking on Shift |
| Breathing sounds, and most of the breath you can see | you hear your own, and visible breath made the wind powder pointless |
| A bigger view at full draw | not how a bow works |
| Heavy echo on far sounds | deer could be heard from too far, and it sounded wrong |
| The first two wind-in-leaves sounds | one rustled every second, the cleaned-up one was white noise |
| Deer that bolt at the first whiff | too jumpy. Real ones get nervous first |
| The first deer generator, its rebuild, and a deer from a downloaded model | none of them looked good enough after many rounds. The deer now in the game was sculpted and animated separately, and Jeremy likes how he moves |
| The engine's own level of detail for the deer | it could drop pieces of his skin at a distance. Each level is its own mesh now |
| 4x smoothing of edges (MSAA) | too slow for what it gave. It's 2x |
| A brightness slider for everyone | it let you see in the dark. It's a testing tool |
| A launcher and zip files for updates | replaced by the installer and the updater on the start screen |
| Turkeys you can see | put on the back burner. They can only be heard |

---

## 7. Lessons that cost time

- **The white flash.** One broken or far-too-bright dot, met by the game's glow, lights up a whole deer for a single frame. It has happened twice. The first time a sum in a deer shader had no answer and left a white halo. In 1.7, the sun caught his wet eye and a highlight came out a hundred times too bright. Real graphics cards do some of that math in half precision and computers without one don't, so it never showed in any test here. 1.7.1 fixed the wrong thing because the cause was guessed from a video. His screenshot of the exact frame settled it. Now `glint()` in `deer/light.gdshaderinc` limits every highlight on a deer, and `sun.gdshaderinc` does the same for the woods. The `flash` check looks for it, but only on deer. **If Jeremy still sees a flash, look at what has no limit: water, blood, and the gear's metal and cloth.** Any new shiny surface needs one, and the check has to be run on a real graphics card.
- **Get the exact frame.** Ask for a screenshot, or step through the video frame by frame, before naming a cause.
- **Antlers from online samples come out huge.** Count a few thousand bucks, don't look at five.
- **Test the packed game, not just the project.** Loading order and missing files only show there.
- **After changing a texture** run `setup` or `build` (both import) before taking pictures, or you'll see the old one.
- **A test that runs out of time isn't a failed test.** Whole evenings take minutes.
- **Godot packs the same picture slightly differently every time.** `build` evens that out. Without it every player would download tens of megabytes of nothing.
- **Look at pictures at full size,** in the woods, at the light a player would see. The deer looked fine on plain ground and wrong in the woods more than once.

---

## 8. Known problems, unfinished work, and what's next

The list belongs in [Issues](https://github.com/JeremyTheEsh/Hunting-Limited/issues) on GitHub, labelled `bug` or `enhancement`. The game's own "Report a bug" page puts reports there too. `gh issue list` shows it, and `gh issue create --label bug --title "..." --body "..."` adds to it. Ask Jeremy before opening, answering or closing one.

### Known problems

1. **The white flash, if it's still there.** Fixed as far as can be told without a real graphics card. Jeremy has to confirm it.
2. **Speed since 1.7 hasn't been measured on a real card:** Pocomoke with its new soft shade, and a deer close up with all his hair. Settings has "Test the graphics", which writes its numbers in `hunt_log.txt` beside the game (`%LOCALAPPDATA%\Programs\Hunting Limited` on a computer where it was installed), and `run --window --bench` does the same here. The target is a smooth game on an RTX 4070 laptop card, and a playable one on less.
3. **The installer holds version 1.1,** so a new player downloads 190 MB and then about 72 MB more. `installer` makes a new one with the current version inside, about 204 MB. It needs trying on a clean computer, a new release on GitHub, and a new link on the public page.
4. **The calendar looks a day early.** The season is meant to open on November 3, and the rut is counted that way, but the game shows November 2 on opening day. It's `date_of()` in `scripts/season.gd`. Found while writing this, and left alone. Ask Jeremy, since it changes the dates in people's saves and trophies.
5. **At full draw the headlamp and hanging a trail camera still work.** Jeremy's rule is that only the mert does. Also found while writing this and left alone.
6. **A rare crash, maybe.** One played hunt in dozens stopped with "corrupted double-linked list", without a window, on a Linux machine that was short of memory. The same hunt ran six more times without trouble. Keep an eye out.

### What's next, in order

1. Ask Jeremy whether the flash is gone. Run `test flash` and "Test the graphics" on his computer.
2. Jeremy hunts the new deer for a while and lists what they do that looks wrong.
3. **Rebuild how deer decide.** Agreed plan: keep the senses, which work, and rebuild the decisions on top of them, using his list and the small pieces of behavior the new body can already do (`act()` in `deer/README.md`: stare, dip, bob, weave, reach, glance away, pretend to feed, tilt, paw). This is the next big version.
4. A new installer with the current version inside.
5. Real trail camera photos from a friend are in issue #2. Use them to compare how deer stand, and how the game's own trail camera pictures look.
6. Sounds Jeremy has offered to record. The mert is done and in the game.

Items 1 to 3 are settled. The order of the rest is a suggestion.

### Ideas for later

Turkeys you can see. An easier mode with hints. Ground blinds. Food plots and water holes. Other weapons, and hunting with a friend, are off the table for now.

---

## 9. What isn't here

- **The raw downloads** that textures and sounds were made from, 2.7 GB of free photos, scans and recordings. `tools/makers/README.md` lists where each came from. You only need them to re-make something.
- **The tools that sculpted the deer.** He was made in a separate chat with Claude, "3D white-tailed deer model", and only the finished result came over (`deer/deer.tres`). His size, coat, antlers and movement can all be changed here. Changing his underlying shape would need those tools from that chat.
- **Recordings and pictures Jeremy sent for reference.** They're his. The finished sounds made from them are in the game.
- **Any hunter's saves or logs.**

---

## 10. What has and hasn't been tested on Windows

These tools were written on a Linux machine without a graphics card. They were tested there, and also with the real Windows versions of Godot, Python and Git running under Wine, a program that imitates Windows.

**Tested that way:**

- Downloading the project with Windows Git into an empty folder with a space in its name. Every file arrived exactly as it was.
- `setup`, `build` and all 18 checks.
- A whole pretend release, `practice`, `post` and `live`, against a pretend GitHub on the same machine.
- A build of 1.7.2 made with the Windows tools, and another made with the Linux tools, both came out byte for byte the same as the one players have.
- That nothing run by the tools ever wrote in the real user folder.
- `installer`: an installer with 1.7.2 inside was made on Linux, then installed, played, and removed again under Wine, and the season stayed. Making one with the Windows NSIS was only tried on small stand-in files.

**Not tested, because it needs a real Windows computer:**

- Anything drawn by a real graphics card: `pictures`, the `flash` check, speed. They ran here on slow software drawing only.
- Signing in to GitHub, and posting from Windows.
- Installing Git, Python, the GitHub CLI or NSIS.
- `play` with a copy of a real season.
- A new installer, made or run on real Windows. Players have used the 1.1 one.
- Windows Defender or SmartScreen getting in the way.

So the first real job on the new computer, once Jeremy says go: `setup`, `build` and `test`, then `pictures`, and fix whatever turns up before starting on the game.
