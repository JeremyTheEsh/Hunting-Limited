# Hunting Limited: source code

The full Godot project for Hunting Limited: scripts, shaders, models, textures, sounds, and the tools that build and test it.

To just play the game, go to the [main page](https://github.com/JeremyTheEsh/Hunting-Limited).

## Open it

1. Get [Godot 4.5.1](https://godotengine.org/download/archive/4.5.1-stable/) (the standard version, not .NET).
2. Download this branch: **Code**, then **Download ZIP**, and unzip it.
3. In Godot, choose **Import** and pick `project.godot`. The first time takes a few minutes while it prepares the pictures and sounds.
4. Press F5 to play.

## Work on it

[HANDOFF.md](HANDOFF.md) says how the game is put together, how to build, test and post a version, what was decided and why, and what's next. With Git and Python installed, this gets a computer ready:

```
git clone --branch source --single-branch https://github.com/JeremyTheEsh/Hunting-Limited.git
cd Hunting-Limited
python tools/hl.py setup
python tools/hl.py build
python tools/hl.py test
```

Bugs and ideas are in [Issues](https://github.com/JeremyTheEsh/Hunting-Limited/issues).

The free pictures, models and sounds used in the game are listed in `CREDITS.txt`, with the people who made them. Please keep that file with any copy.
