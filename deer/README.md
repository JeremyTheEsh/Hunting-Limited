# Whitetail deer for Godot 4.5

He has been in the game since version 1.7. Everything under "Changes in the game" is done and is kept here only to explain why those lines
look the way they do. The old deer is gone.

Everything in this folder goes in `res://deer/`. There are no class names, no autoloads and no project settings to change.
The game's `scripts/deer_kit.gd` is the one place that names `body.gd`, `kin.gd` and `horns.gd`.

The game decides where he goes and what he does. Every movement you see is made in here.

## Changes in the game

Tried on a copy of version 1.6 with `deer_kit.gd` added. Your lines may already have moved, so match them by their words.

### buck.gd, in `_move()`: his legs set the pace

A real deer can't change speed or turn on the spot in one frame. So ask his body how fast he really goes and where he really points, then move him by that.

```gdscript
	# in place of the line that starts  speed = move_toward(speed, ws, ...
	var legs := body.has_method("drive")
	if not legs: speed = move_toward(speed, ws, dt * (18.0 if state == DOWN else 8.0 if state == CHASE else 14.0 if state == FLEE or (state == HIT and want_speed > 5) else (5.0 if state == HIT else 1.6)))

	# in place of  if speed < 0.02: return
	if speed < 0.02 and (not legs or ws < 0.02): return

	# in place of  yaw = rotate_toward(yaw, atan2(-d.x, -d.y), dt * (6.0 if speed > 3 else 1.7))
	if legs: var r: Vector2 = body.drive(dt, speed, yaw, ws, atan2(-d.x, -d.y), 6.0 if speed > 3 else 1.7); speed = r.x; yaw = r.y
	else: yaw = rotate_toward(yaw, atan2(-d.x, -d.y), dt * (6.0 if speed > 3 else 1.7))
```

Without this change he still works and his feet still don't slide, but he starts and turns as abruptly as the old deer did.

### Types

`body` is a plain `Node3D` now, so lines that let Godot guess a type need it written out:

| file | line |
|---|---|
| buck.gd | `var nose: Vector3 = body.nose()` and `var e: Vector3 = body.eyes()` |
| main.gd | `var c: Dictionary = d.body.strike(a.p, q)` |
| main.gd, twice | `var d: Vector3 = body.heart() - _eye()` |
| main.gd | `var aim: Vector3 = body.heart() + Vector3(0, 0.04, 0)` and `var to: Vector3 = aim - eye` |
| cams.gd, pages.gd | `var b: Node3D = g.Kit.new_body()` |

## What the game tells him

`setup(land, {look, age, doe, young, button}, rut, day)` once, then every frame
`pose(dt, pos, yaw, speed, head, look_to, duck, flag, dead)`. He faces -Z.

| `head` | what he does |
|---|---|
| `up` | stands or walks with his head up |
| `peer` | the careful look: head up tall, dips, bobs, leans to one side, tries the air, glances behind, lifts a foot. Never twice the same. Use it in ALERT and CURIOUS, and when a mert or grunt stops him |
| `walk` | relaxed walking, head lower |
| `nibble` | browses twigs. `nib` 0 to 1 says how high |
| `graze` | feeds off the ground, with small tugs |
| `down` | nose to the ground, sniffing about |
| `trail` | tails a doe: neck stretched low, nose working. Above about 1.4 m/s the head comes up and out, and at 8.4 m/s he chases with his nose out |

| speed | gait |
|---|---|
| to about 2.2 m/s | walk |
| about 2.2 to 4.7 m/s | trot |
| above 4.7 m/s | bounds, with the tail up if `flag` is true and clamped down if not |

- `lie` = 1 beds him down and 0 gets him up. It may jump; he takes his own time. If he runs from his bed he gets up while already moving.
- `busy()` is true while he folds his legs or gets up. Hold his speed at 0 then, unless he is fleeing.
- `duck` is how far he drops at the shot, in metres. Up to 0.34 he drops just that far. Past that his legs run out: told 0.46, a big buck drops about 0.40, a doe 0.36 and a fawn 0.32. His feet stay where they are.
- `jolt` = 1 is the hit kick. `dead` from 0 to 1 lets him fall.
- `stamp()` stamps a front foot. Call it with the stomp sound.
- `act(piece)`, while the word is `peer`, asks for one piece of the look right now: `tall` (stock still, staring), `dip`, `bob`, `weave` (side to side), `reach` (neck out, trying the air), `away` (a quick look behind), `feign` (makes as if to feed), `tilt`, `paw` (one foot up). With slow steps, `stamp()` and turning to leave, the AI can build an investigation out of these.
- `dress(near, hairy)` as before. Hairs are only drawn close up, and fewer of them the farther off he is.

## What he tells the game

- `look`: the head's real angle from the body in radians, left is +, in every word including `peer`.
- `nose()`, `eyes()`, `heart()`: places in the world. They work while he is hidden.
- `strike(a, b)`: `{}` for a miss, else `{pos, where, organs}`, plus `bone` when the shoulder is in the way. Same names as before.
- `hoof(pos, hard)` signal at every footfall. `hind` says whether it was a hind foot.
- `phase`, `rng`, `sc`, `tall`, `kind`, `hurt`, `nib` are kept, and so are the static `in_woods`, `sky_light`, `sun_reach` and `shade_tex`.
- `skel`, `id` and `rest` give the bones as a plain Skeleton3D for tests. Nothing is drawn with it.

## The same buck every year

A buck is one whole number, `look.deer`, from 1 to 99999. Everything about him comes from it: body, coat, marks, and how his rack grows from year to year. After a trip through JSON he comes back the same.

Old saves hold the old `look`. The first time one is used, `Kin.now()` finds the new buck closest to it in points and score and notes him in the same dictionary under `new`, so it is saved with him. It would pick the same one again anyway. Over 40 old bucks the points matched and the score was 2.2 inches off on average, 12.1 at worst.

`measured()` returns every field it did. `name_of()`, `words()`, `marks()` and `tell()` are there too.

## Checked

- Planted feet: 14 speeds from 0.4 to 10.5 m/s on the flat, on hills and in turns, for a buck, a doe and a fawn. On average a foot moves less than a millimetre while it is down. The same at 30, 60, 144 and 240 frames a second.
- The game playing itself for several hunts, chases and shots, watched every frame.
- The game's own `--rules`, `--fourcams`, `--saves` and `--days`.
- `--census=4` with each deer: in both cases deer came within 40 yards on 3 of 4 evening sits and none spooked. The new one makes this test slow, because it works in big time steps and he splits those up.
- `--sim` stops in gear.gd in that copy with either deer, so it was not used.

## Not checked

- Speed on a real graphics card. This was built on a machine without one. Moving one deer takes 0.11 to 0.15 ms of processor time a frame on that slow machine, where the old deer took 0.04.
