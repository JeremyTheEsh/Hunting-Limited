# Hunting Limited: source code

The full Godot project for Hunting Limited: scripts, shaders, models, textures and sounds.

This is the source for version 1.7.1. To just play the game, go to the [main page](https://github.com/JeremyTheEsh/Hunting-Limited).

## Open it

1. Get [Godot 4.5.1](https://godotengine.org/download/archive/4.5.1-stable/) (the standard version, not .NET).
2. Download this branch: **Code**, then **Download ZIP**, and unzip it.
3. In Godot, choose **Import** and pick `project.godot`. The first time takes a few minutes while it prepares the pictures and sounds.
4. Press F5 to play.

## Where things are

- `scripts/main.gd`: the hunt itself and the hunter
- `scripts/buck.gd`: how deer see, hear, smell and decide
- `deer`: the deer himself: body, coat, antlers, family traits and every movement (see the README in there)
- `scripts/deer_kit.gd`: the one place the game picks which deer to use
- `scripts/kin.gd`, `horns.gd`: the old antlers, kept only so bucks in older saves can be matched to new ones
- `scripts/season.gd`: seasons, saves, tags and scoring
- `scripts/scenery.gd`, `land.gd`: the woods and the ground
- `scripts/bow.gd`, `gear.gd`, `cams.gd`: the bow, the gear and the trail cameras
- `shaders`: how the ground, bark, leaves, hair and antlers are drawn

The free pictures, models and sounds used in the game are listed in `CREDITS.txt`, with the people who made them. Please keep that file with any copy.
