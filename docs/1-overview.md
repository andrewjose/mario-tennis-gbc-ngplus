# New Game+ for Mario Tennis (GBC): plain-language overview

## What it does
Mario Tennis on the Game Boy Color has a story mode, Mario Tour. You play a student at a tennis academy, win matches, gain levels and raise your stats. Once you beat it, there's no way to play the story again with the character you built. The only option is to start over at level 1.

This tool makes a "New Game+" copy of your save. You keep your character and your doubles partner at their current level and stats, and the story starts over from the beginning.

## What you'll notice
- The file menu shows your character's real level and a play time of 00:00.
- You wake up in your dorm room on the first day of practice.
- Your stats screen shows the stats you earned. Early opponents will be very easy, because this version doesn't make them harder yet.
- Your other save files, and anything you unlocked outside the story, stay the same.

## Using it
1. Back up your save file.
2. Run the tool on it and pick the story file (1, 2 or 3) to convert.
3. Load the new save in your emulator.

## New in v0.2: New Game+ inside the game, and tougher opponents
You no longer need a computer tool. Patch the game, then on the main menu:
1. Point at your Mario Tour file.
2. Tap SELECT twice, then press A.

The story starts over with your character exactly as you built them.

On a New Game+ file, the story opponents are tougher: each of their skills goes up by 3 points, but never past the game's maximum. Early matches stop being a walkover, and late-game opponents end up close to maxed out. Exhibition matches aren't affected.

The reset happens as soon as the file loads, and the game saves it straight away. If you might want your old progress back, copy your save file first.

## New in v0.3: it keeps getting harder, and you choose whether the AI does too
- **Each New Game+ cycle makes story opponents stronger:** 3 more points in every skill per cycle, up to the game's maximum. After three cycles, every opponent's skills are maxed.
- **Two ways to start New Game+:**
  - Tap SELECT twice before pressing A: only the opponents' skills go up.
  - Tap SELECT three times: they also play smarter, reacting faster and going for shots more often. Each cycle brings them closer to the toughest opponent in the story; from the fifth cycle on they all play like that opponent.
- **Changing your mind:** the converter can turn the smarter AI on or off for a file without restarting the story.
- **EXP:** experience per match stays the same as in a normal game.
