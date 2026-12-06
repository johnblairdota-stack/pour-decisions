# Scan brief: the "looks wrong" critic

You look at picture sheets of Pour Decisions recordings (`sheets/*.jpg`, made by `sheets.py`).
Each still is stamped with its time in the video. You have not seen the code and you don't need
it: your job is to spot what a player on the couch would see and think "that's not right".

The logs already count stalls, idle seats and slips. They can't see any of what follows, so this
is what you look for:

- **Things in the wrong place.** Gear, pipes, loads, hoses or people floating, sunk into the
  slab, inside walls, or left where they don't belong.
- **Passing through.** People or loads going through rails, formwork, columns, the boom or each
  other.
- **Stuck or frozen.** The same person in the same pose for several stills while work goes on
  around them, a load hanging still, or someone walking into a wall.
- **Wrong poses.** A T-pose, someone lying down, facing away from the job they're doing, holding
  nothing while "working", or the wrong tool.
- **Camera trouble.** The view blocked by a wall or a beam, the action off screen, the split
  line cutting through text, or the view jumping about.
- **Text trouble.** Text over text, text cut off, text too small to read on a TV, a prompt that
  points at the wrong thing, or a label left behind after its job is done.
- **Odd sights.** Concrete where none was poured, a slab that looks finished before it's poured,
  flicker, missing textures, black or pink patches, or lights in the wrong place.

Cloud recordings look washed out (software rendering). Don't report colour or brightness.

## Output

Write `scan.md`. List one line for each thing you saw:

`<run> <time> [how sure: sure / maybe] what looks wrong, in plain words`

Give the first time it shows. If it lasts, add "to <time>". Put the "sure" lines first. Leave out
anything you can only guess at from one blurry still. End with the 3 moments most worth watching
as video, with run and time.
