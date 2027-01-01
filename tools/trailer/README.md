# The trailer

Real play, recorded from a throwaway copy of the game, cut to its own music.

```
python record.py --game ../.. title card wreck cannon overboard whale dark deep worm bosun starfish2 clam countess undertow gazer lantern isopod sleeper
python record.py hall hall2 man man2 kings kings3 atlas atlas3 tide tide3
python cut.py
```

Needs Python with Pillow and numpy, ffmpeg on the path, and Godot 4.8. Set `GODOT` to its console program if `godot` isn't on the path.
Frames go to `TRAILER_WORK`, about 5 GB, by default in the temp folder.

- `director.gd` is the player: staged takes, or the game's own test bot with its aim slowed to a human pace.
- `takes.json` sets up each take with the game's dev flags. `worn=0.67` starts a boss fight with that much of its health left. `take:7` records it with seed 7.
- `cut.json` is the edit: which frames, in what order, the words on screen, the music, the GIF and the stills.
- `sheet.py` lays frames of a take side by side, for picking them.

A change to the game can change how a take plays out, so check the frame numbers in `cut.json` after recording again.
