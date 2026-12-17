# How to play, and things you can change without coding

This page collects the settings you can change by editing a plain text file. The full playtest
guide (two people over the internet) is `godot/PLAYTEST.md`.

## Where you can be caught

The game shows these rules in the pause menu (Esc → **Rules**). It reads them from one file,
`godot/content/rules.txt`: edit that file to change what the game shows (a line starting `# ` is a
heading, a blank line starts a new paragraph; rebuild the exe after). The text below is the same.

You can only be caught on the other family's side of the fence: in their house or their yard, up to
the boundary fence. Your own house and yard are safe. Nobody can catch you there.

To catch you, a member of the other family has to be on their own side too, within arm's reach, with
no wall between you. You go straight to their jail. A team-mate frees you by reaching you there and
pressing E (the same key catches), or you walk out when your time is up.

Nobody can be caught inside a jail. A team-mate who gets into the other family's jail to free you is
safe while they are in it, but not on the way there.

If the host picked the "Low catch" crouch rule, a crouched player can only be caught by someone who is
crouched too. It protects you from the moment you press crouch, and the screen shows
**CROUCHED · SAFE FROM STANDERS** while it does.

**Cash rooms.** Each house has two cash rooms upstairs: the study and the bedroom. Both cash rooms have
the same rules, in both houses. Cash counts for a family while it lies in either of that family's cash
rooms.

When you walk into the other family's cash room, nobody can catch you for 5 seconds. Picking up cash
does not end it. After 5 seconds you can be caught in there like anywhere else on their side. Step out
of the room and back in, and you get a fresh 5 seconds. Being caught ends it.

## Starting a game

The title screen has **Single player**, **Practice**, **Multiplayer** and **Settings** (How to play,
Credits and Quit are the small links under them).

- **Single player:** your name, both family names, the member you play (click one of the four
  cards, or "Random"), the team size, then **Start feud**.
- **Practice:** a 2-minute raid, you and one bot against two Easy bots, with the steps on screen
  (move, cross into their yard, grab, carry it home, catch) and the clock in front of them, whatever
  Settings says about Hints and Bots. When the raid ends it says **PRACTICE DONE** and goes back to
  the title (no results). F9 hides the steps; Esc > Back to the street leaves early. The step words
  are in `godot/content/words.cfg` (the `guide_` lines, with `_pad` versions for a gamepad).
- **Multiplayer:** your name and the team size, then **Host** or **Join**. Host opens the lobby: the
  join code at the top (press **Copy** and paste it to your friends), the two families side by side
  with a card per member. Click a card to play that member: in your own family any member nobody
  picked (you swap with a Random player), in the other family only an empty or bot seat. "Random"
  gives your pick back. The host has **Fill empty seats with bots**, **Lock teams** and **Start
  feud**, and can move, swap or kick players by clicking their cards (below). Join asks for the
  code (filled in from the clipboard when one is there) and puts you in the same lobby, where you
  pick your member the same way.

### Playing online with a friend

Walked through with two windows on one PC (PT10-7). The game talks over UDP port **24545** on the
host's computer.

**Which network.** The join code contains the host's address, and the game picks the best one it
finds (Multiplayer > **Advanced** shows it and lets you change it):
- **Tailscale** (an address starting 100.x): friends on your tailnet can join from their own homes.
  This is the way to play with someone in another house: both install Tailscale (free) and join the
  same tailnet.
  **Machine sharing is one-way.** If, instead of joining one tailnet, one of you *shares their
  computer* with the other (Tailscale's "Share" button), only the person who RECEIVED the share can
  reach the other one. So the computer that was shared must be the **host**: the person it was
  shared to joins. If the other person wants to host, they must share their computer back too, or
  you both join the same tailnet (simplest: one of you invites the other to theirs).
- **Home network** (192.168.x / 10.x): only computers in the same house.
- **127.0.0.1**: only a second window on the same computer.

The first time you host, Windows may ask whether Cash Grab may use the network: allow it (private
networks are enough for Tailscale and home networks). Without that, the friend's Join waits forever.

**The host:**
1. Title > **Multiplayer**. Type your name, pick the team size (3v3 is the usual one).
2. Press **Host**. The lobby opens with the join code at the top. Press **Copy** and send the code to
   your friend (chat, message, read it out: it is made to survive being read aloud).
3. Type your family's name in your family's column; you may also name the other family. Click a
   member card to play that member (or leave it on Random).
4. Turn on **Fill empty seats with bots** if there are fewer people than seats. With it off, only
   seated players get a body (a 4v4 with two people is one against one in a big house), and
   **Start feud** is refused while a family has nobody: "Each family needs at least one player: move
   someone or turn on bots." (your friend sees the same line). A friend who joins after the feud has
   started with bots off has no body to take and is told so; start a new feud for them.
5. Arrange the teams if you like (PT11-7). Each friend's name is on their card as soon as they
   connect. Click a friend's card (it gets a mustard edge), then:
   - click an empty or bot card, in either family, to **move** them there;
   - click another player's card (your own too) to **swap** the two;
   - click the same card again to let go;
   - or press **Kick <name>** under the cards to remove them from the lobby. They go back to the
     Join screen with "The host removed you from the lobby", and can't come back into this lobby.
     Leaving the lobby and hosting again starts a fresh one.
   **Lock teams** stops every seat changing: nobody can click a card, and whoever is on Random
   keeps the member they are on now (Start draws nobody). A friend who joins while the teams are
   locked still gets an open seat. Untick it to unlock.
6. When everyone is in, press **Start feud**.

**The friend:**
1. Title > **Multiplayer** > **Join**. If the code is already on your clipboard (you copied it from
   the chat), the box fills itself; otherwise paste or type it. Press **Join**.
2. You land in the same lobby, in the family with fewer people (bots do not count). Type your
   family's name, click a member card. The lobby says "Waiting for the host to start" until the
   host presses Start feud, and "Teams locked by the host" while the host has locked them.
3. If something goes wrong you stay on the Join screen with the code still typed and one line
   saying what: "That code doesn't look right" (a mistyped code; nothing was tried),
   "Couldn't reach the host" (no answer within 10 s: wrong code, the host left the lobby, or the
   network: on Tailscale the host's computer must be shared with you, or you must be on the same
   tailnet; see "Which network" above), or "The host removed you from the lobby".

**In the feud.** Raid 1 opens with the lineup (both families at the fence, then your own); raids 2
and 3 count down in the live view under "RAID 2" / "RAID 3". After the last raid comes the end
sequence and the results bill. On the bill the host has **Another feud** (Enter), which starts a
fresh feud for everyone with the same seats; the friend sees "Waiting for the host" and follows
automatically. **Back to the street** (or F10) returns to the title screen. If the host leaves
(in the lobby or in a match), the feud ends: every friend is taken back to the title screen, which
says "The host left." If a friend drops out mid-match, their member stands still and everyone sees
"<name> dropped. A bot takes over in 8 s"; after 8 seconds a bot plays that member ("A bot took
<name>'s place", and the lobby shows it as a bot) until they join again with the same code ("<name>
is back"). **Ping:** in the lobby each friend's card shows their ping ("42 ms", green under 80,
yellow under 150, red above; bots say BOT). In a multiplayer raid a small dot in the clock's corner
has the same colour (yours to the host; the host sees its slowest friend's), the ms shows while Tab
is held, and "Slow connection (240 ms)" or "Losing packets" appears when it stays bad for 2 s. Everyone needs the **same version** of the game: a friend on another version is told
"Different version: you have X, the host has Y" when they try to join.

### Mac players

The Mac version is `CashGrab-mac.zip`. It runs on Intel and Apple Silicon Macs (macOS 11 or newer on
Intel, macOS 13 or newer on Apple Silicon). Mac and Windows players play together in the same feud:
the host's game decides everything, whichever computer it is on.

1. Download `CashGrab-mac.zip` and double-click it to unzip it. You get **Cash Grab** (the app).
2. Drag **Cash Grab** into your **Applications** folder.
3. The first time only: **right-click** (or Control-click) **Cash Grab** and choose **Open**, then
   press **Open** again in the warning. (The game is not from the App Store and has no Apple
   developer signature, so a plain double-click the first time only shows a warning with no Open
   button.)
4. If macOS still says it can't be opened: open **System Settings > Privacy & Security**, scroll down
   to the line about "Cash Grab", and press **Open Anyway**. Then open the game again.
5. From then on it opens with a normal double-click.

**Hosting from a Mac.**
1. The first time you host, macOS may ask whether Cash Grab may accept incoming network
   connections: press **Allow**, or friends can't join.
2. If you pressed Deny, or the question never showed and friends can't get in: open **System
   Settings > Network > Firewall > Options**, press **+**, add **Cash Grab** from Applications, and set
   it to **Allow incoming connections**. (If the Firewall is off, nothing needs doing here.)
3. Playing with someone in another house: before you press Host, open **Multiplayer > Advanced**. The
   address there must start with **100.** (your Tailscale address). If it starts with 192.168 or 10.,
   Tailscale is not running on the Mac: start it, then quit and reopen Cash Grab (or type the
   100.x address from the Tailscale menu into that box).
4. If you got Tailscale by someone *sharing their computer with you*, you can join them but they
   can't join you (sharing is one-way, see "Which network"): let them host, or share your Mac back.

To play with someone in another house you both need **Tailscale** (see "Which network" above).
Tailscale for Mac comes from the **Mac App Store** or from **tailscale.com/download**.

**If the game is slow on a Mac:** Settings → **Show FPS** shows the frame rate in the top-right
corner. Try a lower **Graphics quality**, then lower **3D resolution** (the 3D gets softer, the text
stays sharp). **Renderer (next start)** switches between OpenGL and ANGLE: pick one, quit and reopen
the game, and keep whichever is faster.

**Lighting** (Settings, right column): **Rich** (the default) darkens the rooms' corners and the
seams along floors and ceilings, puts a soft shadow under furniture and a patch of sunlight inside
the doors that face the sun; **Standard** is the plainer, evenly lit look. It changes at once, and
costs very little, so pick whichever you like the look of.

On a **trackpad**, a two-finger click is a right click, so it throws; or press **Q** to throw (it is
under your left hand next to W). The title screen shows the game's version (under the How to play / Credits / Quit links, "v0.1.0"):
everyone in a feud should have the same one. What to try on a Mac the first time is in
`PLAYTEST.md` at the top of the project ("Mac checklist").

### If something goes wrong: send the log

The game writes a log of every run: what happened, any errors, and at the top a few lines about the
computer (game version, operating system, graphics card). It never holds your name, and the game
never sends it anywhere by itself.

1. Open **Settings** (from the title screen, or Esc in a match). In the left column, on the
   **Error log** row:
   - **Copy log** puts the end of this run's log on the clipboard (the button says "Copied").
     Paste it into a message to whoever runs the playtest.
   - **Open log folder** opens the folder with the log files, so you can attach them instead.
2. The folder, if you'd rather find it yourself:
   - Windows: `%APPDATA%\Godot\app_userdata\Cash Grab\logs` (paste it into the Explorer address bar)
   - Mac: `~/Library/Application Support/Godot/app_userdata/Cash Grab/logs` (in Finder: Go > Go to
     Folder, paste it)
3. Send **`godot.log`**: that is the run you have open now, or the last one if the game is closed. If
   the problem was in an earlier run (for example the game crashed and you started it again), also
   send the older `godot2026-...log` files; the name says when that run started. The game keeps
   the last five.

## Controls

| | Keyboard and mouse | Gamepad (Xbox names) |
|---|---|---|
| Move | `W A S D` | left stick |
| Look | mouse | right stick |
| Jump | `Space` | A |
| Crouch (hold) | `Shift` | L3 (press the left stick, hold) |
| Grab / drop cash | left mouse button | X |
| Throw cash | `Q`, or right mouse button (two-finger click on a Mac trackpad) | RB |
| Seize an intruder, or free a team-mate | `E` | B |
| Big map (hold) | `Tab` | Back / View (hold) |
| Emote | hold `T`: move the mouse to a slot and let go, or press `1`-`4` | d-pad: up clap, right shrug, down point, left money rub |
| Pause menu | `Esc` | Start / Menu |

**Emotes.** Four deadpan gestures: a slow clap, a shrug, a point and a money rub. Everyone sees
them. One every 2 seconds at most; moving, jumping or being seized stops one; not while carrying
cash; fine in jail. Bots sometimes do one in the pen after they are busted. They change nothing
in the game.

**Gamepad.** Plug one in at any time; the game says "Controller connected". It plays alongside the
keyboard and mouse (whichever you touch moves you), and the help on screen switches to the pad's
buttons once you use it. In the menus the d-pad or left stick moves between buttons, A presses, B
closes a drop-down list. The pad's buttons are fixed. Settings → "Stick sensitivity" sets how fast
the right stick turns the view.

**Keys follow their position, not the letter on them.** The game reads where a key is on the
keyboard, so on a French (AZERTY) keyboard you move with `Z Q S D` and throw with `A`, on a German
(QWERTZ) keyboard the keys are where they are on QWERTY, and so on: your hand stays in the same place.
Settings → Keys shows the letters printed on *your* keyboard, and you can rebind any of them there:
click one, then press the new key or click a mouse button (left, right, middle or a side button);
Esc cancels. Grab / drop and both throws can go on any key or mouse button. A key another action
already uses is refused ("Already used by ..."), and so are Esc, Enter, F1-F12 and the mouse wheel.
The "Pad" column shows each action's gamepad button.

**Window size.** The screens are laid out for 1600x900. A smaller window (a 1366x768 laptop) shrinks
them to fit, so the smallest notes are about 12 px tall there; any bigger window or fullscreen keeps
them full size. On a Mac Retina screen everything is drawn at the screen's own scale, so text is as
big as on any other Mac app.

## Your name

Type it once in the **Your name** box on the Single player or Multiplayer card. It is saved (in the
game's `settings.cfg`, section `[player]`) and used for Single player, Host and Join. At most 16 characters:
letters (accents are fine), digits, spaces, hyphens and apostrophes; anything else is removed as you
type. An empty box means "Player". If two players in one game type the same name, the host adds
" 2" (then " 3") to the later one. The name shows in the lobby, the round start lineup
("Sam (you)"; a bot says its role, "Mom (bot)"), the event lines, the match end, the results card and
the newspaper. Names show with each word capitalised ("aj" shows "Aj").

## Crouch rule

Settings → Match → **Crouch rule** decides what crouching (hold Shift) does. There are two versions so
both can be tried:

- **Sneak** (the default). While you are crouched the other family's bots notice you only within 3 m,
  and so does the "spotted" alarm when you carry their cash (standing, it is 6 m). Your footsteps are
  silent. Crouching still makes you slower, and anyone can still catch you if they reach you.
- **Low catch**. A crouched player can only be caught by a defender who is crouched too. A crouched
  defender can catch anyone. You cannot crouch while you carry cash: you may pick cash up while
  crouched, but you stand up as soon as there is room above you. That also means **a player carrying
  cash cannot crawl through a low gap** (under a counter, through the vent). That is the rule
  working, not a bug: everyone not carrying can still crawl there.
  Crouching protects you from the moment you press it: a standing defender who reaches you on that
  same moment cannot catch you. While you are crouched and protected, the bottom of the screen shows
  **CROUCHED · SAFE FROM STANDERS** with a small shield. Under Sneak it shows a plain **CROUCHED**.

The pause menu's Rules page (Esc → **Rules**) names the rule the current game plays. The words for the
rule, the Settings note, the Rules page line and the screen mark are in `godot/content/words.cfg`
(`rule_sneak`, `rule_low_catch`, `rule_active`, `stance_protected`, `stance_crouched`).

The rule is set by whoever starts the game: your own setting in a solo game, the host's setting in an
online game (the host's choice is sent to every player; a guest's own setting is ignored). A change
counts from the next game you start from the main menu (not a "Play again" rematch). It is saved in `settings.cfg`, section `[match]`,
`crouch_rule = "sneak"` or `"low_catch"`.

## Who is where: the family strip, edge arrows and the map

There is no map in the corner any more. Instead:

- **The family strip.** Under each end of the cash bar there is one small icon per member of that
  family, in seat order: dad a square, mom a diamond, son a triangle, daughter a circle, in the
  family's colour. A small banknote over an icon means that member is **carrying cash**. A faded
  icon with a number under it means that member is **in jail**, with the seconds left. Your own icon
  has a cream outline.
- **Edge arrows.** A small, faint arrow at the edge of the screen appears only when something needs
  you: it points at a **teammate in jail** (in your family's colour), or at an **opponent carrying
  your family's cash away** (in their colour). It shows only while that person is off screen or
  behind you; it goes away when you can see them.
- **In jail.** Click (controller: RB) to watch a free teammate instead of the cell walls; each click
  moves on to the next one and then back to you. The screen says "Watching <who>". When you are freed
  the camera is back on you at once. "Help is coming: <who>" shows while a free teammate (a player
  or a bot) is within about 15 m of you and getting closer.
- **Hold Tab** for the map, big, in the middle of the screen: both lots seen from above with north
  up, the fence and its gate, each house in its family's colour with the family name on its lawn, a
  safe icon for each vault and a barred square for each jail. Small green dots are cash lying loose;
  a vault whose room holds cash shows a green slot. It shows only the floor you are on ("Ground" or
  "Upstairs"); anyone on the other floor is drawn faded and smaller. Your own pointer has a dark ring
  round it. Tab can be changed in Settings ("Big map (hold)") like the other keys. The team-tell
  option "minimap" now means "teammates only" on this map: with it on, the map hides the other
  family.

## Changing the family names

The players name their own families. The name is shown in the score bar, the round and match
messages, the results panel and the debug HUD.

- **Online:** the lobby has one name box per family. Anyone seated on a family can type its surname
  (for example `Smith`); the game shows it as "Smith Family" (a name that already ends in "Family"
  is left as it is). The host can type **both** families' names (so a family of bots can be named
  too) and has a **Clear** button on both boxes. Every player sees the change within a second, and
  someone who joins or reconnects gets the current names. Names can be changed until the host presses
  Start, and they stay for every rematch until you go back to the street and set up a new game.
- **Solo:** "Single player" opens its setup card, which has the same two boxes.
- Names are shown with the **first letter of each word in capitals** (`patel` shows as "Patel
  Family", `van der berg` as "Van Der Berg Family"); the rest is kept as typed (`McKumar` stays
  `McKumar`). The name box itself keeps what you typed. The big headlines are all caps. A family
  name counts as plural: "PATEL FAMILY WIN THE FEUD".
- **Rules for a name:** at most 16 characters; letters (accents are fine), spaces, hyphens and
  apostrophes only. Anything else (digits, symbols, emoji) is removed as you type, spaces at the
  ends are trimmed and double spaces become one.
- Typed names are not saved: they are empty each time the game starts, and a new hosted or joined
  game starts with empty boxes.

**Defaults.** A box left empty shows a default name: "Green Family" for the first family (the one in
House A, in green) and "Orange Family" for the second (House B, rust orange). The defaults are in
one small text file, `godot/content/family_names.cfg`:

1. Open it in Notepad (or any text editor).
2. Edit the text after `team_a_name=` (first family) or `team_b_name=` (second family). No quotes
   are needed. Leave the left part of each line exactly as it is; lines that start with `#` are notes.
3. Save the file and start the game again (rebuild the exe with `node autobuild/build.mjs` for the
   exe to have it).

If a line is empty, or the file is missing, the game uses "Green Family" and "Orange Family". The
defaults are read on each PC from its own file; the typed names are the same on every PC (the
host's copy wins).

## Changing the match end captions

When a feud is won, the game shows about ten seconds before the results (press **Space** to skip it,
once it has run 3 seconds; other keys do nothing): first the losing family on the kerb outside their
own house with their belongings (boxes, a sofa, a TV, a bin fire, noodle cups) under a SOLD board: the
dad sobs into a noodle cup between slurps, the mom tries to sell the sofa to a car that pulls up, the
daughter toasts one noodle on the bin fire and (4v4) the son rides the SOLD board down the road. Then
the winning family by the pool in their back yard, cash raining onto the lawn: the dad dives onto a
pile of cash and swims in it, the mom jogs laps round the pool flinging bundles, the daughter sprays
cash from a cannon and (4v4) the son skims bundles across the water. The board's word is
`end_sold` in `godot/content/words.cfg`. The captions come from one text file,
`godot/content/end_captions.cfg`:

- Four groups: `[close_win]`, `[easy_win]`, `[close_loss]` and `[big_loss]`, one caption per line.
  One line from the win group and one from the loss group are picked at random each feud (every
  player sees the same two). Only one caption is on screen at a time, in the same place: the loss
  line over the losers' kerb scene, then the win line over the winners' pool scene, the same for
  winners and losers.
- `[margins]` says what counts as close: `close_bundles_at_most = 4` means a feud whose winners
  banked 4 or fewer bundles more than the losers in total (the TOTAL lines on the receipt) is close,
  and more is easy (for the winners) or big (for the losers). If the winners banked fewer in total,
  it is close too. `close_at_most = 1` (raids won, 2-1 close, 2-0 easy) is only used if no raid was
  counted.
- `{family}` is replaced by the family's name (the typed name, or the default above), for example
  `The {family} renamed the dog 'Dividend'.` shows `The Green Family renamed the dog 'Dividend'.`
  A line does not need it (`Dad leaves the price tags on everything now.`). The older `{name}` still
  works the same way. Each group ships with 15 lines. The players come from all over the world, so
  keep lines free of local slang, real people, brands and swearing, and under about 90 characters
  (two lines on screen).
- The winners see the loss caption over the losers' shot, then their own. The losers see the
  winners' caption at the top and their own under it.
- Edit it in Notepad, save, and start the game again (rebuild the exe with `node autobuild/build.mjs`
  for the exe to have it). A group left empty, or a missing file, uses the game's built-in lines.
  Lines starting with `#` are comments. The sign's words are `end_for_sale` in `words.cfg`.

## The lineup

Before the first raid of a feud, both families line up on either side of the main gate for seven
seconds: about 2 s of a wide shot of both families, then about 5 s on your own family. Each member
shows who plays them ("Sam (you)", "Mom (bot)"). Later raids show only your
family, for three seconds.

The timings are in the mode files `godot/content/modes/house_2v2.tres` (and `house_3v3`,
`house_4v4`): `first_pre_round_seconds` is the whole first countdown (7.0) and
`lineup_wide_seconds` the wide shot (2.0); your family fills the rest.

The member titles of earlier builds ("Owns a label maker. Uses it.") are no longer shown. Their
file, `godot/content/lineup_titles.cfg`, is kept in case they come back.

## Changing the game's words

The words you read while playing come from one text file, `godot/content/words.cfg`. Out of the
box a round is a **raid** and a match is a **feud**: the countdown says "RAID 1", the HUD says
"FIRST TO 7 BUNDLES", cash you bring home is "stashed", a caught player "got busted" and a freed one
"busted out", and the results card offers "Another feud" and "Back to the street". The pause menu
says "Back to it" and "Back to the street".

- Each line is `key = text`. Change only the text after the `=`; no quotes are needed, and `'` and
  `=` are fine inside it.
- Lines starting with `#` or `;` are notes. Blank lines are ignored, and so are spaces at the ends of
  a line and around the `=`.
- `%s` is where a name goes and `%d` where a number goes. Keep them, in the same order. A line with
  the wrong number of them uses the standard words instead. Write `%%` for a plain percent sign.
- Delete a line, or leave its text empty, and the game uses its standard word for it ("ROUND 1",
  "Play again", ...). A missing file means all standard words. If a key is there twice, the last one
  counts.
- Save, and start the game again (rebuild the exe with `node autobuild/build.mjs` for the exe to have
  it).

The Settings screen keeps its standard words. The family names come
from the lobby boxes (see above), not from this file, and the rules page from
`godot/content/rules.txt`.

## The results bill

When a feud ends, the results screen prints **one bill** in the middle of the screen. Every number
on it appears once, and the totals add up:

- The shop header **CASH GRAB** with a small line of the date, the time and a receipt number
  ("06 Dec 2026 · 18:42 · No. 482113"; the date and time are each player's own computer clock, so
  they are the only thing that can differ between machines).
- One line per raid played: "Raid 1 · Patel Family   5 – 3", the winning family and both families'
  scores at the end of that raid (left family first, as in the table below). A drawn raid reads
  "Draw" and gets its own line; it is then played again.
- A small table with the two family names as column heads and three rows: **Busts made** (how often
  its players busted a player of the other family: the other family's times busted), **Rescues**
  (teammates its players freed; a freed teammate is credited to the nearest teammate standing in that
  jail when the door opened, and a sentence that simply runs out credits nobody) and **Time in jail**
  (its players' time behind bars during the raids, added up, m:ss).
- **TOTAL BUNDLES** per family: its raid scores above, added up.
- The red **WINNER** stamp with the winning family's name ("DRAWN" if the feud ends level).
- **MVP**: the player of either family with the most points, where a bust and a rescue are worth 2
  and a bundle moved into your own cash room is worth 1, with what they did ("2 busts · 1 rescue").
  A tie goes to the first player in seat order; "nobody scored" if nobody did any of these. A bust is
  credited to the nearest player of the other family who was in reach. The points are in the `[mvp]`
  section at the end of `godot/content/awards.cfg`.
- One **record**, the most notable of: the fastest getaway (a bundle picked up and stashed in your
  own cash room, in seconds), the longest stay in jail (one player), or the most bundles dropped by
  being busted while carrying (one player, at least 2). It is left out if none happened.
- A sign-off joke and the barcode.

The receipt number, the record's tie-break and the sign-off are drawn from the match's seed, so they
change every match and every machine prints the same. The sign-offs are in
`godot/content/receipt_lines.cfg`, one per line under `[lines]`, where `{winner}` and `{loser}` are
the families' names (in a drawn feud the first family is `{winner}`).

It prints in order: the paper slides up, each raid line and table row appears with its numbers
counting up, the TOTAL counts up with a small till bell, then the stamp thumps down and the MVP,
record and sign-off fade in. The bill is printed in charcoal ink; only a family's name is in its
colour. The **Another feud** / **Back to the street** buttons appear under the paper once the stamp
has landed.

Press **Space** to skip straight to the finished screen (buttons shown). The buttons only take Space
once it has finished printing, so a skip can never press **Another feud** by accident; Enter works as
before. Apart from the date and time, every machine prints the same. The words are in
`words.cfg` under the `receipt_`, `bill_`, `record_`, `stamp_` and `mvp_` keys.

The game also counts metres walked. The PT6-10 awards (`godot/content/awards.cfg`) still exist but
are not shown on the bill now; the file is kept in case they come back. For the record, it works
like this:

- One `[section]` per award, tried top to bottom: the order is the priority, and nobody gets two.
- `name` is printed in capitals; `line` is a dry description (no longer printed on the receipt).
- `stat` is one of `stolen`, `stashed`, `caught`, `rescues`, `metres`, `busts`.
- `rule` is `most` (the leader, at least `min`, default 1), `least`, `zero` (optionally also needing
  `and_min` of `and_stat`), or `fallback` (everyone left over).
- Ties go to the first player in seat order. A broken or missing file uses the built-in set (the
  same as the shipped file). The comments at the top of the file say the same.
- Save, restart the game (rebuild the exe with `node autobuild/build.mjs`).

## Changing the jail sound

The sound a player hears when they are caught and sent to jail is **one file**:
`godot/content/sfx/jailed.ogg`. To use your own recording:

1. Save your sound as **OGG Vorbis** (`.ogg`). Mono or stereo, 44.1 kHz or 48 kHz. Keep it short,
   under about 2 seconds, with no silence at the start (it should start the moment the player is caught).
   Audacity can do this: *File → Export → Export as OGG*.
2. Name it exactly `jailed.ogg` and put it in `godot/content/sfx/`, replacing the file that is there.
3. Rebuild the game: `node autobuild/build.mjs` (it re-imports the sound first, then makes
   `build/CashGrab.exe`). Running the project from Godot picks it up without a rebuild.

If the file is missing the game simply plays no jail sound. Its volume follows the Effects slider.

## Cash sounds

The cash sounds are plain OGG Vorbis files in `godot/art/audio/sfx/`. Replace a file under the
same name to change a sound (keep each short, under about half a second, with no silence at the
start), then rebuild with `node autobuild/build.mjs`:

- `grab_1.ogg`, `grab_2.ogg`: picking up a bundle (a paper flutter; one of the two at random);
- `cash_1.ogg`, `cash_2.ogg`: a bundle banked at home (a soft paper thud);
- `drop.ogg`: a carrier lets go of a bundle;
- `bundle_land.ogg`: a thrown or dropped bundle hits the ground.

The sounds they replaced are kept in `godot/art/audio/sfx/retired/` (not in the exe). Their volume
follows the Effects slider.

## Changing the menu music

Music plays only around a match: in the main menu, the lobby and the results panel. It fades
out over about a second when a match starts and fades back in when the results appear; nothing
plays under the match itself. The jingles at the end of a match are separate files in
`godot/art/audio/music/`: everyone hears `jingle_lose.ogg` (a sad trombone) as the losers' shots
start, `jingle_winners.ogg` (a cocky G-funk stinger, about 4.4 s) as the winners' shots start, and
`front_page.ogg` (a camera shutter and a printing-press thunk) as the newspaper front page appears.
A match without the end sequence plays the winners' stinger to the winners and the trombone to the
losers.

**Winners' stinger: please listen and pick (REVIEW).** Four choices are in
`godot/art/audio/music/candidates/`:
- `jingle_winners_gfunk_a.ogg` (**ships now**, same sound as `jingle_winners.ogg`): all
  synthesised, our own tune. One slow swung bar at 92 BPM in G minor (heavy kick and snare, a
  gliding sub bass, three electric-piano stabs, a high whistle-like lead sliding up into it),
  then one hard hit with the whistle dropping a fifth as it fades.
- `jingle_winners_gfunk_b.ogg`: one bar of "Piano hip hop tune" by Rami99 (CC0, OpenGameArt),
  90 BPM, A minor, dark piano and drums, ending on our hit.
- `jingle_winners_gfunk_c.ogg`: one bar of "Lofi Hip Hop Loop" by omfgdude (CC0, OpenGameArt),
  slowed to 92 BPM (three semitones lower, F# minor), with our whistle line over it, ending on
  our hit.
- `jingle_winners_kazoo.ogg`: the previous kazoo-and-brass "ta-da" (PT15-16).

All four are at the same loudness. There are also older alternates of the other sounds there
(`jingle_lose_b.ogg`, `jingle_lose_c.ogg`, `jingle_winners_b.ogg`, `jingle_winners_c.ogg` (kazoo
variants), `front_page_b.ogg`, `front_page_c.ogg`). To use one, copy it into
`godot/art/audio/music/` over the shipped file, renamed to the shipped name (for example
`jingle_winners_gfunk_b.ogg` becomes `jingle_winners.ogg`), and rebuild. Nothing in `candidates/`
ships in the exe. All of them are made by `node autobuild/make_jingles.mjs` (which overwrites the
shipped files too; `--only=jingle_winners,jingle_winners_gfunk_a,jingle_winners_gfunk_b,jingle_winners_gfunk_c`
remakes only the winners' stinger and its candidates).
The music is **one file**: `godot/content/music/menu.ogg`. To use another track:

1. Save it as **OGG Vorbis** (`.ogg`), 44.1 kHz or 48 kHz. It plays from start to end and then
   starts again, so a track that is written to loop sounds best.
2. Name it exactly `menu.ogg` and put it in `godot/content/music/`, replacing the file that is there.
   Two other tracks are ready in `godot/content/music/candidates/`: copy one over `menu.ogg`
   (`deliberate_concealment.ogg`, `sneaking_around.ogg`; the old jazz loop is there too as
   `jazz_improvisation_loop.ogg`). Nothing in `candidates/` ships in the exe.
3. The shipped track has two seconds of silence at its end, so the game jumps back to the start at
   104.4 s. For a different track, set `MUSIC_LOOP_END` in `godot/game/audio/game_audio.gd` to `0.0`
   (play the whole file), or to the second where its sound ends.
4. Rebuild the game: `node autobuild/build.mjs`. Running the project from Godot picks it up
   without a rebuild.

If the file is missing the menu is silent. Its volume follows the Music slider.

### Background ambience

In a match you hear a very quiet background: outdoors a light wind and now and then a far-off bird,
dog or passing car; indoors a quiet room tone with the outdoors muffled. It follows the **Effects**
slider and turns off with **Settings > Background ambience**. The files are in
`godot/content/ambience/` (`wind.ogg`, `room_tone.ogg`, `birds_1..3.ogg`, `dog_bark.ogg`,
`car_pass.ogg`). To try an alternate, copy one from `godot/content/ambience/candidates/` over the
shipped file of the same kind (for example `wind_gusty.ogg` over `wind.ogg`), keeping the shipped
name. Nothing in `candidates/` ships in the exe. The levels are set in
`godot/game/audio/ambience.gd` (`WIND_DB`, `ROOM_DB`, `ONE_SHOT_DB`).
