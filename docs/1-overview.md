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

## New in v0.4: max level by the end of your first New Game+, and a sound when it's ready
- **Faster leveling on New Game+.** Each level needs more EXP than the last, and New Game+ sends you back to the early, low-paying opponents. Without help you'd level very slowly. Now a New Game+ file earns extra EXP from every match, sized from how far your two characters still have to go. The goal is both reaching the maximum level (99) around the end of that first New Game+ story. You'll likely get there a little before the end. If both characters are already at the top, nothing changes.
- **How much extra:** it depends on your file. If you earned little EXP the first time, the boost is bigger (up to 16 times normal). Example: a Lv39 player with a Lv5 partner gets 8.5 times the normal EXP.
- **Handing out EXP takes a little longer.** After a match you share the EXP between your two players as usual. Bigger rewards mean more to hand out, so hold A to speed it up (a few seconds per match).
- **Sound when arming:** on the main menu, with a Mario Tour file highlighted:
  - the second SELECT tap plays one beep: New Game+ is ready
  - the third tap plays two beeps: New Game+ with the smarter opponents
  - a fourth tap plays the "back" sound: cancelled

## Changed in v0.5: a gentler, predictable EXP boost
v0.4 worked out a boost from your save, and for a typical file it came out far too generous (8.5 times normal EXP). v0.5 replaces it with a simple rule: each New Game+ cycle adds a quarter. Cycle 1 earns 1.25 times normal EXP, cycle 2 earns 1.5 times, cycle 3 earns 1.75 times, up to 4 times. The game already pays more EXP at higher levels and pays each match's first-win bonus again in a new story, so New Game+ levels you up faster than the first run did even before this boost.

## New in v0.6: finished stories only, and the Transfer Pak extras
- **New Game+ needs a finished story.** A file has to have won the Island Open (in singles or doubles). If it hasn't, the second SELECT tap plays the "back" sound instead of the beep, and pressing A just loads your file as usual. After a New Game+ you need to win the Island Open again before the next one.
- **Transfer Pak extras unlocked.** On the Nintendo 64, Mario Tennis could send four characters (Yoshi, Wario, Waluigi, Bowser) and an extra court to the Game Boy game through the Transfer Pak accessory. Almost nobody can do that now, so the patch unlocks them the first time you reach the main menu, like the Nintendo Switch Online version does.

## Changed in v0.7: two difficulty choices
- **SELECT twice:** your first New Game+ makes every story opponent halfway between their normal self and the toughest possible opponent, in skills and in how sharply the computer plays. From New Game++ (your second restart) on, every opponent is at the maximum.
- **SELECT three times:** every opponent is at the maximum from your first New Game+.
- The old "skills only, normal computer play" choice is gone.

## Changed in v0.8: keep the opponents' personalities
- **SELECT four times:** the computer plays as smartly as in the original game. Opponents get stronger, but the good server is still a good server and the slow one is still comparatively slow.
- **SELECT five times:** the computer plays as in the original game, with every skill at the maximum.

## New in v0.9: the game tells you which mode you're in
You no longer have to count SELECT taps. With a Mario Tour file highlighted, the orange text box gets a second line that changes with every tap:
- `NG+1? STEPPED  AI+`: opponents get stronger in two steps, and the computer plays smarter
- `NG+1? MAXED    AI+`: everything at the maximum right away, and the computer plays smarter
- `NG+1? SHAPE  OG AI`: opponents get stronger but keep their strong and weak points; original computer play
- `NG+1? MAXED  OG AI`: every skill at the maximum; original computer play
- `NG+ CANCELLED`: sixth tap, nothing will happen

The number is which New Game+ it is. The question mark means "this is what A will start". Once it has started, the same line stays without the question mark every time you highlight that file, and on the Play Alone / Play Doubles screen after it. Files that aren't New Game+ look the same as before.
