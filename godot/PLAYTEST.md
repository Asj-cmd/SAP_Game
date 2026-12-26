# Cash Grab — playtest build

A friends playtest of the whole game: two families, two houses, bots filling
every empty seat. What is being tested is how it **feels** to raid a house and
chase someone through it. Sound levels and looks are fair to comment on too.

One person hosts, the others join. Fifteen minutes is plenty.

Playing on a Mac, or a non-US keyboard? See `../PLAYTEST.md` (what was checked, and a Mac checklist).

---

## 1. Get on the same network (5 minutes, once)

Home routers do not accept incoming connections, so the two machines cannot
reach each other directly across the internet. There are three free ways
round that; pick ONE: **Tailscale** (this section), **playit.gg** (section 1b:
only the host installs anything) or **ZeroTier** (section 1c: everyone
installs it, like Tailscale). **Tailscale** puts them on a
private network as though they were in the same room. It is free, it does not
need router settings changed, and it can be uninstalled afterwards.

1. Both of you: install it from **https://tailscale.com/download**
2. Sign in with the same method (Google, Microsoft, GitHub — whatever you both
   have). *You must both use the same account, or share the network from the
   Tailscale admin page.*
3. Open the Tailscale window. You should see the other machine listed.

> **Shared machine instead of one tailnet? It only works one way.** If one of
> you *shared their computer* with the other (Tailscale's "Share" button)
> rather than both signing in to the same tailnet, only the person it was
> shared TO can start a connection. So **the computer that was shared hosts**
> and the other one joins. For the other way round, share back, or both join
> the same tailnet.

That is the whole setup. Leave it running in the background.

> **Why not just play over the internet?** The proper answer is Steam, which
> relays the connection for you. That is coming; it is not here yet, and it
> should not be what stops us testing.

## 1b. Or: playit.gg (only the host sets anything up)

playit.gg gives the host's game a public address. The friends install nothing:
they type that address on the Join card.

**The host, once:**

1. Go to **https://playit.gg/download**, download playit for your computer
   ("Windows" or "macOS") and run it.
2. The playit window shows a link. Open it and follow it to make a free account
   and connect this computer to it.
3. On the playit website, open **Tunnels**. Choose your computer, and for the
   game pick **Custom UDP**. Set the port to **24545** (the port Cash Grab uses).
   Press **Create tunnel**.
4. The tunnel shows its public address, something like
   `abc-def.gl.at.ply.gg:41234`. Press **Copy address**.

**Every time you play:**

1. The host: keep playit running, start Cash Grab, Multiplayer > **Host** as usual.
2. The host: send the friends the **playit address** (not the lobby code).
3. The friends: Multiplayer > **Join**, type or paste the playit address, with
   the part after the `:`, and press **Join**.

## 1c. Or: ZeroTier (everyone installs it)

ZeroTier works like Tailscale: it puts every computer on one private network.

**Everyone, once:**

1. Download ZeroTier One from **https://www.zerotier.com/download/**
   ("MSI Installer (x86/x64)" on Windows, "MacOS PKG Installer" on a Mac) and
   install it. On Windows, say yes when it asks to install its driver.
2. **On a Mac, the first time:** the Mac asks for permission. Open **System
   Settings > Privacy & Security**, scroll down, and press **Allow** beside the
   ZeroTier message. Then quit ZeroTier and open it again.

**The host, once:**

3. Go to **https://central.zerotier.com**, make a free account (it asks for an
   organisation name: anything will do; press **Create Organization**).
4. Open **Networks** and click your network (for example `my-first-network`).
   Copy the **Network ID** at the top (16 letters and numbers) and send it to
   the friends.

**Everyone, once:**

5. Click the ZeroTier icon (next to the clock on Windows, in the menu bar on a
   Mac), choose **Join New Network...**, paste the Network ID and press **Join**.

**The host, once per friend:**

6. Back on the website, open **Member Devices**. Each friend's computer shows as
   "Not Authorized": press the three dots under **Actions** and choose
   **Authorize**. (Your own computer too.)

**Every time you play:** keep ZeroTier running. The host presses Multiplayer >
**Host**: the game picks the ZeroTier address by itself (Advanced shows it,
marked "(ZeroTier)"). Send the friends the lobby code; they join with it as with
Tailscale.

## 2. Get the build

If you have one already, skip to running it. To make one from the source:

```
node autobuild/build.mjs
```

It lands in `build/CashGrab.exe` - one file, about 118 MB, no installer. Send
the whole thing to whoever is playing.

## 3. Run the game

Unzip anywhere and run **CashGrab.exe**. No installer.

Windows may warn about an unrecognised publisher - the build is not signed.
*More info* -> *Run anyway*.

The game opens on a menu: **Play solo**, **Host** (and **Host on Steam** when
that add-on is installed), **Join**, **Settings**, **How to play**, **Credits**
and **Quit**.

### The host

Press **Host**. The address is filled in for you: if Tailscale is running
it picks your Tailscale address (`100.x.y.z`), otherwise your ZeroTier address,
otherwise your home-network address. To see or change it, press **Advanced**
next to Host: the address box and a note saying which address it is, and who
can reach it, open under it, with every address found (each marked Tailscale,
ZeroTier or home network) and a reminder that a playit.gg host gives friends the
playit address instead of the code.

A **lobby panel** shows a **code** like `05ZG-0001-W5FG`, already copied - paste
it to the other players in whatever chat you use. The panel also has the team
size, a "fill empty seats with bots" box, **Start** (press it when everyone is
in) and **Cancel**.

> Use the Tailscale address when the other player is in a different house. A
> home-network address (`192.168.x.x`) only works for someone on the same wifi.

### The other player

Paste the code into **Join a game** and press **Join** (or Enter). Codes are not
case-sensitive and the dashes do not matter. With playit.gg (section 1b), type
the host's playit address instead, port and all (`abc-def.gl.at.ply.gg:41234`);
an address with no port uses 24545.

You land in the host's lobby within a second and the match starts when the
host presses Start. If the host cannot be reached you
are put back on the menu after about ten seconds with the reason, and the code
is still in the box to try again.

### On your own

**Team size** (above Play solo) picks 2v2, 3v3 or 4v4 - 3v3 to start with. It
applies to Play solo and to Host; bots fill every seat nobody is sitting in.
(1v1 is there for testing.) Joining needs no choice: you play at the host's size.

**Play solo** starts a match with you and bots.

**Esc** opens the pause menu (Back to it, Rules, Settings, Back to the street);
the match keeps running while it is up, online or not. In the game a round is
called a **raid** and a match a **feud** (the in-game words are in
`godot/content/words.cfg`; `HOW_TO_PLAY.md` says how to change them). **F10** leaves any match at once. A
player's first round ever shows a controls line along the bottom. *Settings →
Hints* (off by default) shows it in every match, plus a short step-by-step guide
at the top. **F9** hides both for the rest of the match.

> The command-line flags still work (`CashGrab.exe -- --host`,
> `-- --join=CODE`, `-- --advertise=100.x.y.z`, `-- --team-size=4`) for anyone
> scripting a test.

**Dedicated host** (a machine that serves but does not play, e.g. a spare PC):

```
godot --headless --path godot -- --dedicated --team-size=3 [--advertise=100.x.y.z] [--dedicated-wait=15]
```

It prints `DEDICATED HOST code=...` once; friends use that code with Join. The
match starts 15 s after the first guest sits down (bots fill empty seats) and
restarts by itself 12 s after each result.

## 4. Playing

| | |
|---|---|
| Move | `W A S D` |
| Look | mouse - the camera sits behind you and you run where it points |
| Jump | `SPACE` |
| Crouch (hold) | `SHIFT` |
| Grab / drop cash | left mouse button |
| Throw cash | right mouse button or `Q` - a toss; it lands and anyone can pick it up (a Mac trackpad's two-finger click is a right click) |
| Seize an intruder, or free a team-mate | `E` (rebindable in Settings) |
| Other keyboard layouts | keys follow their **position**: on AZERTY you move with `Z Q S D` and throw with `A`, and Settings shows the letters on your keyboard |
| Another feud when the match (feud) is over | `Enter` (solo or host; a guest waits for the host) |
| Leave to the menu | `F10` |
| Pause menu (the match keeps running) | `Esc` |
| Save a screenshot | `F12` |
| Show / hide the debug HUD (bot state, camera, network) | `F1` - hidden by default |

Name your family in the lobby before the host presses Start: each family has a
name box, anyone on that family can type its surname (up to 16 letters; it shows
as "<Surname> Family", exactly as typed), and the host can type or clear either.
An empty box shows "Green Family" or "Orange Family". In a solo game the two
boxes are on the Single player card. See `HOW_TO_PLAY.md`.

Pick who you play with "Play as", under your family's name box in the lobby (or
on the main menu for a solo game): Dad, Mom, Daughter or Son (only the members a
family has at that team size), or Random, the default. Two players of one family
cannot pick the same member: the second is told who took it. Random never takes
a member somebody picked; it is drawn when the host presses Start, and bots play
whoever is left. If you drop out and come back you get the same member.

Type your own name once in "Your name" at the top of the main menu (up to 16
letters, digits, spaces, hyphens and apostrophes; empty = "Player"). It is saved
and used for Play solo, Host and Join. If two players type the same name the host
adds " 2" to the second. Names show in the lobby (under each family's name box),
the round start lineup, the match end and the results card.

The first raid of a feud starts with both families facing each other across the
fence at the main gate for 7 seconds: about 2 s of both families, then about 5 s
of your own family close. Every later round starts with your family lined up on
your own front lawn, facing you, for 3 seconds: your family's name above, and under each body who
plays it, for example "Sam (you)", "Alex", "Daughter (bot)". Nobody
can move until the countdown ends, then the camera goes back behind you.

The bar across the top is a tug of war: each family's colour fills from its own
end in proportion to its banked cash, with the family names, cash, round wins and
the clock. CARRYING CASH or a JAILED countdown shows for you, and a prompt appears
when you can free a team-mate. A big message in the middle counts down each round
and says who won it, and who won the match. The results panel at the end offers
a rematch. A bundle someone is carrying is drawn over their
head.

Steal cash from the other family's vault and get it back to yours. On your own
side of the fence you can seize an intruder, which sends them to your jail until a
team-mate reaches them - **except** in a safe room. There is no neutral ground:
the boundary fence between the two lots is the line. Cross it through the central
gate or the small back crossing. Each house also has an outside back staircase to
the upstairs landing.

`E` is one button for both: it asks for a seize and a release at the same time
and the rules pick. Seizing needs an intruder on ground you own; freeing needs a
held team-mate within reach; no position satisfies both.

**You cannot seize someone in either of your cash rooms (the study and the
bedroom, upstairs) for the first 5 seconds after they enter it** - that is the
safe room, and it is deliberate. Picking up cash does not end it; stepping out
and back in starts a fresh 5 seconds. Nor in your own jail. Anywhere else on
your own side is fair game. Both cash rooms have the same rules. The full text
is in the pause menu (Esc → Rules), read from `godot/content/rules.txt`.

**Crouching depends on the host's "Crouch rule"** (Settings → Match; the host's
choice is used for everyone). **Sneak**, the default: crouched, you are noticed by
bots and the spotted alarm only within 3 m and your steps are silent. **Low
catch**: a crouched player can only be seized by a crouched defender, and you
cannot crouch while carrying cash (so a carrier cannot crawl through the vent).
Details in `HOW_TO_PLAY.md`. Try both and tell us which is more fun.

**Bots fill every empty seat**, and a joining player takes one over from a bot
(the emptier team gets them first). At 3v3 that is up to six people per match.

## 5. What we want to know

Please say what you actually felt, not what you think is useful. "I don't know,
it was annoying" is a better report than a theory.

1. **The safe room.** You are protected for a few seconds after entering the
   cash room. Too long? Too short? Did you ever notice it at all?
2. **Speed.** Does a chase across the yard feel fast or laboured? Does a house
   feel big or cramped?
3. **Getting caught.** When you were seized, was it fair? Did it look like they
   caught you, or like the game decided they had?
4. **Crouch rule.** Which felt better, Sneak or Low catch? Did you crouch at all?
5. **Anything that felt wrong**, even if you cannot say why. Especially that.

Press `F12` when something looks wrong. Screenshots land in
`%APPDATA%\Godot\app_userdata\Cash Grab\`.

### The new test map: Suburban (grey) (2026-12-25, final layout PT28-3)

A second map, built to try out a new floor plan. It is plain grey boxes with coloured
floors **on purpose**. Please don't report how it looks. The old house is still there
and is still what you get if you change nothing.

**To play it:** start this copy of the game with `play-suburban.cmd` in the suburban
folder. Then pick **Map > Suburban (grey)** on the Single player card, or in the
lobby if you host. Guests see the map's name in the lobby and need no setting, but
everyone needs this version of the game.

**Which floor is which:**

| Colour | Room |
|---|---|
| Yellow | Study and bedroom (the cash) |
| Red | Jail, and the cellar steps outside it |
| Blue | Living room |
| Teal | Kitchen |
| Grey | Garage |
| Violet | Laundry |
| Orange | Playroom |
| Pink | Kids' room |

**The plan:**

- **You start on your own lawn,** in a row between your house and the main gate, looking
  at the other family's house.
- **Ways into a house:** the front door and the open garage on the street side, and the
  kitchen door at the back. The wall facing the other family only has painted-on windows.
- **Downstairs:** garage and living room at the front, laundry and kitchen behind them.
  A wide opening joins the living room and the kitchen.
- **Upstairs:** study and bedroom (the cash), playroom and kids' room.
- **Two staircases inside,** both L-shaped: one in the living room corner up to the
  playroom, one in the laundry corner up to the kids' room.
- **The jail is in the basement,** with two ways in: a doorway in the side of the laundry
  stairs, with steps down behind it, and the cellar steps along the back wall of the
  house. The deep end of those steps is covered, so go in from the open end, behind the
  laundry.
- **From outside, the only way upstairs is the study window,** over the garage.

What to look for:

1. **The start.** Do you know at once where you are and where to go?
2. **Getting stuck**, anywhere, above all on the stairs and at the cellar steps.
3. **The jail, both ways.** Can you find the doorway in the laundry? Can you find the open
   end of the cellar steps? Can you get a team-mate out by both?
4. **The garage climb:** jump on the bin, then the shed, then the garage roof, and
   go in at the study window. Bots never do this. Is it fun? Too easy?
5. **The camera** in the basement, on the stairs and under the cellar steps' cover. It gets
   close to your back where the basement stairs turn, and you see through yourself there.
   Is that annoying?

### The ending (checked 2026-12-16, PT17-7)

When a feud ends you get about 13 seconds of the two families (losers on the
kerb, winners in their yard), a family photo, then the newspaper front page and
the receipt. Space skips after 3 s; on the page Enter or Continue goes on, and
it goes on by itself after 3 s (30 s if you moved the mouse over it).
Please look at:

1. **The front page.** The photo caption names players as "Sam (you)" / "Alex" and bots
   as "Mom (bot)" (PT18-1: one naming rule everywhere). Does "Save picture" save something you would share? It goes
   to `Pictures/Cash Grab/`; Open folder shows it.
2. **The gags in motion**: the sobbing dad, the piggy-bank coin, the dad doing
   a money angel on the cash pile in gold chains and a gold watch, the son making
   it rain with single notes, the daughter in the gold tub, the photo's swagger
   poses and cash pyramid (PT18-4). Do they read? Are they funny?
3. **The sounds**: page whoosh, stamp, camera shutter, the winners' jingle
   (four choices: HOW_TO_PLAY.md, "Winners' stinger").
4. **The page's spin-in**: it is nearly full size half way through the spin.
   Fine, or too quick?
5. **The raid 1 lineup taunts** (PT18-5): every member now taunts the other family in
   turn (I'm watching you, slow clap, head shake, shoulder dust, finger wag, come here,
   flex, fake yawn), neighbours never doing the same one. Do they read from the wide
   shot as well as the close one? Too busy, or about right? The title screen's families
   taunt each other the same way.

### Still low-poly (2026-12-22, PT22-9)

After PT21-2 no Kenney furniture is left in either house (rugs included). The
blocky or plain pieces left, by place (both houses the same, mirrored). The house
has no bathroom and no living room: the mirrors hang over the front-hall console
and the bedroom chest, and the floor lamp stands in the back hall. Since PT21-2:
the hedges are a leafy swept mesh with a leafy crest (PT21-5, PT22-5, off the
list), the fence borders are Poly Haven shrubs (PT21-5, PT22-5), the shoes by
the front and back doors are real Sketchfab boots and slippers (PT22-1), the
back and kitchen side doors are half-glazed hinged pairs cut from the inside
door model (PT22-7), the kitchen table is Poly Haven's wooden table (PT22-8),
and sliding glass panels are left only on the study windows (frames elsewhere).

- **Kitchen:** the units, island included, are code-built boxes in the kitchen
  set's look (charcoal doors, white stone top, brushed steel bars, an oak top on
  the island's end; PT22-8) with the set's own basin and hob set in.
- **Every room:** the picture frames, the wall clock, the trophy shelf and the
  certificate (code-built boxes); the ceiling lights (flat discs). The rugs are
  drawn flat with CC0 fabric fields.
- **Cash rooms:** the vault rugs (family colours, drawn, kept on purpose).
- **Laundry (jail):** the pen's bars and the worktop over the washer and dryer
  (code-built; PT19-4). The basket on it is the imported Sketchfab one.
- **Bedroom / back hall:** the bed's plinth and the TV's foot (code-built
  charcoal boxes, PT19-4; the TV moved from the study to the back hall).
- **Yards:** House A's shed, House B's barbecue, outhouse and planter
  (code-built boxes filling their collision boxes, P3-8). House A's bin is the
  green wheelie bin (PT20-6).
- **Study balcony (PT21-4):** the stone slab, its three steel brackets, the
  slim steel railing and the brick kerb of the bed under it (code-built). The
  table set, bench, plant and lantern on and round it are Poly Haven models.
- **Street:** the street sign (Kenney); the fire hydrant and the lamp posts
  (code-built). Every parked car is the realistic car in its own paint (PT20-6).
- **Garden trees:** the belts are the low-poly realistic trees; the maple
  stands only at the lane ends and is thin (a sparse young tree even whole).
- **Ending, losers' kerb:** the sofa, the teddy bear, the open box, the
  dustbin and the lounge chair (Kenney); the noodle cups and the sign
  (primitives). **Winners' lawn:** the armchairs, the potted plants and the gold
  bathtub (Kenney); the pool (code-built).
- **Not placed:** the wall hose reel (7,016 triangles at best, over the 6,000
  limit; PT19-1).

## 6. If it goes wrong

| What you see | What it means |
|---|---|
| `that is not a session code` | Mistyped. `0` is a zero; there is no letter O in a code. |
| `could not reach the host` | The host has not pressed Host yet, the code is wrong, or the host used a home-network address and you are in a different house. Ask them to host with Tailscale running, and check both machines are listed in the Tailscale window. With a shared machine (not one tailnet), the one it was shared to can only JOIN: the shared machine hosts (section 1). A Mac host: macOS must allow Cash Grab incoming connections (System Settings > Network > Firewall > Options > + Cash Grab > Allow incoming connections), and Multiplayer > Advanced must show a `100.x` address. |
| `Couldn't find that address` | The typed address is wrong, or the internet is down. Copy the playit address again (section 1b) with **Copy address**, port included. |
| `could not reach the host`, using playit.gg | The host's playit window must be running, its tunnel must be **Custom UDP** to port **24545**, and the host must have pressed Host. Check you typed the part after the `:`. |
| `could not reach the host`, using ZeroTier | ZeroTier must be running on both computers, both must have joined the same Network ID, and the host must have pressed **Authorize** for both on the website (section 1c). On a Mac, the Privacy & Security **Allow** step and the restart. The host's Multiplayer > Advanced should show an address marked "(ZeroTier)". |
| `NETWORK the host left` | Host closed the game. The match ends — there is no host migration yet. |
| Frozen for a second, then fine | A dropped packet. Expected; it repairs itself. Tell us if it happens a lot. |
| You stop moving but others carry on | Tell us. That one matters. |
| Dropped out entirely | Just run the same join command again. You get **your own body back**, wherever it had got to - a bot covers the seat while you are away and hands it straight back. If you come back as a *new* player instead, that is a bug and we want to know. |

## Playing over Steam (needs GodotSteam; see BLOCKED.md)

The Steam buttons appear only when the add-on is installed. Not tested live.

1. Host: main menu, pick a team size, **Host on Steam**. The lobby panel has **Invite friends (Steam)** (opens the Steam overlay invite dialog) and the code, which also works pasted into Join.
2. Friend: accepts the invite in Steam. If the game is closed Steam starts it with `+connect_lobby <id>`; if it is running the invite joins at once (not mid-match).
3. Tailscale/LAN: unchanged, Host and Join with the code.

Known and not worth reporting: the blank faces (deliberate), bot behaviour, and
Steam buttons missing (they need the add-on).

## Two-instance cases (PT16-7)

`node autobuild/mp_cases.mjs` plays a headless host and a headless guest of the real game on one PC,
through the real ENet transport with 100 ms of lag each way (in game time) and 2 % loss on unreliable
packets, the way players do: Multiplayer > Host, Join with the printed code, seats and the bots switch
in the lobby, Start, play, results, Another feud, leaving. Each side's own body is driven by a private
bot brain whose commands go where the keys' would. Checked every tick: no bot ever drives a person's
seat; no free body stands still 20 s in play (bots holding a guard or ambush post excepted); each
person's body moves in every raid; the guest's confirmed world keeps arriving; the match reaches the
results on both ends. 2v2, clocks x4. Run 2026-12-14, after the fixes (all ok):

| Case | Result | Host ticks | Wall | What it does |
|---|---|---|---|---|
| `opposite_bots` | ok | 11,274 | 102 s | one family each, bots on, to the results (3 raids) |
| `same_bots` | ok | 15,536 | 137 s | the guest moves onto the host's family, bots fill the other, to the results |
| `opposite_nobots` | ok | 10,284 | 93 s | bots off: a 1v1 on two bodies, to the results |
| `same_nobots` | ok | 1,257 | 18 s | bots off, both on one family: Start refused on both ends, nothing starts |
| `reseat_after_fill` | ok | 3,054 | 34 s | the guest takes a bot's seat after the fill; the old seat gets a bot; 60 s of play |
| `rematch` | ok | 14,639 | 130 s | a whole feud, Another feud, 60 s of the next |
| `guest_rejoin` | ok | 4,127 | 42 s | the guest leaves mid-raid, a bot holds the seat after 8 s, a new guest process gets the same body back and the bot lets go |
| `host_leaves` | ok | 1,785 | 24 s | the host leaves mid-raid; the guest lands on the title with "The host left." |
| `typed_address` | ok (2026-12-23) | 1,508 | 24 s | PT23-1: the guest types `127.0.0.1:24545` on the Join card and presses Join; it sits in the host's lobby |

Repeat one: `node autobuild/mp_cases.mjs --case=same_bots` (`--verbose` prints every step;
`--team-size=3`, `--speed=`, `--latency=`, `--loss=` change the setup). All nine take about 10 minutes;
they share UDP port 24545, so never run them beside `verify.mjs` or `net_smoke`.

## Performance on the dev machine

Measured windowed on a **GeForce GT 730M** laptop (Compatibility renderer, 1600x900, 4v4, bots running),
`node autobuild/render_stats.mjs --args="--team-size=4 --quality=<preset>"`, 120 timed frames per view.
FPS = 1000 / median frame ms. The p95 frame (24-32 ms) is the occasional bot tick, not the render.

| Preset | View | Frame ms | GPU ms | FPS | Draws |
|---|---|---|---|---|---|
| high | approach_from_south | 9.2 | 6.2 | 109 | 420 |
| high | room_b_gf_kitchen | 10.8 | 8.3 | 93 | 332 |
| high | cam_railing_backed | 10.9 | 7.8 | 92 | 366 |
| medium | approach_from_south | 8.4 | 5.5 | 119 | 420 |
| medium | room_b_gf_kitchen | 10.2 | 7.8 | 98 | 332 |
| medium | cam_railing_backed | 10.4 | 7.2 | 96 | 366 |
| low | approach_from_south | 7.1 | 4.5 | 141 | 222 |
| low | room_b_gf_kitchen | 8.8 | 6.4 | 114 | 179 |
| low | cam_railing_backed | 8.6 | 5.9 | 116 | 191 |

High is the default and is already above 90 FPS here, so a friend on an ordinary laptop should stay on
**High**; on a weak or integrated GPU pick **Low** (no sun shadow, 75% render scale, about 25% less GPU
time and half the draw calls). Settings: *Graphics quality*, *Max FPS*, *Fullscreen*, *VSync* in the
settings panel; `--quality=low|medium|high` overrides the saved choice.
