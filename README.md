# Cash Grab

A third-person 3D party game for Steam. Two families raid each other's houses to
steal cash, jail the intruders they catch on their own ground, and rescue jailed
teammates. 2v2, 3v3 or 4v4, best of 3 rounds; bots fill empty seats.

## Play it

- **Build the game:** `node autobuild/build.mjs` makes `build/CashGrab.exe` (one file,
  about 118 MB, Windows, unsigned). Needs Godot 4.7 and its export templates.
- **Play with friends** over Tailscale or the same wifi: see `godot/PLAYTEST.md`
  (Host, copy the code, the friend pastes it into Join). Steam invites work once
  the GodotSteam add-on is installed (see `BLOCKED.md`).
- **On your own:** *Play solo* on the main menu.

### Controls (rebindable in Settings)

| | |
|---|---|
| Move | `W A S D`, mouse to look |
| Jump / crouch (hold) | `Space` / `Shift` |
| Grab or drop cash / throw | left mouse / right mouse |
| Seize an intruder, free a teammate | `E` |
| Pause menu | `Esc` |
| Leave to the menu | `F10` |
| Debug HUD | `F1` |

Steal cash from the other family's house and bring it home. On your own side of the
fence you can seize intruders; they go to jail until a teammate frees them.

## For developers

```bash
export GODOT_BIN=/path/to/godot-4.7-console      # Windows: the *_console.exe
node autobuild/verify.mjs --quick                # tests + level symmetry
node autobuild/verify.mjs                        # the full gate (bot match, tick budget, network)
```

The game is the Godot project in `godot/` (Godot 4.7, Compatibility renderer, typed
GDScript, host-authoritative). Start with `godot/CLAUDE.md`, then
`godot/ARCHITECTURE.md` and `godot/PROJECT_MEMORY.md`. The autonomous build runs from
`PLAN.md`, `DECISIONS.md`, `PROGRESS.md` and `autobuild/README.md`. Asset licences are
in `ASSETS.md` and `CREDITS.md`; a Steam store-page checklist is `STORE_CHECKLIST.md`.

### Making a release

GitHub builds the game for you (`.github/workflows/release.yml`, on a Windows machine).
It runs the tests (`verify.mjs --quick`), then builds `CashGrab.exe` and
`CashGrab-mac.zip`. It never runs on ordinary pushes.

**A release friends can download:**

1. Pick the new version, for example `0.2.0`, and put it in `godot/project.godot`
   (`config/version="0.2.0"`). Commit and push. (Players must all have the same
   version to play together, so every release needs a new number.)
2. Tag that commit and push the tag:
   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```
   The tag must be `v` plus exactly the version in `project.godot`, or the run stops.
3. Open the repository on GitHub > **Actions** > **Release** and wait for the run
   (about 20-30 minutes). When it is green, **Releases** (right side of the repository's
   front page) has **Cash Grab v0.2.0** with `CashGrab.exe` and `CashGrab-mac.zip`.
   Send friends that page's link.

**A test build without a release:** GitHub > **Actions** > **Release** > **Run workflow**
> pick the branch > **Run workflow**. When it is green, open the run and download the
zip under **Artifacts** (kept 14 days). No tag or release is made.

If a run fails, open it and click the red step to read why. The first run may need a
repository setting; see `BLOCKED.md`.

---

## Legacy client/server (Three.js + Colyseus)

The earlier browser version lives in `client/` and `server/`. It is kept for
reference and not developed. `npm run install:all && npm run play` serves it on
http://localhost:2567; the rest of this section is its original guide.

A multiplayer top-down browser game. Two families compete to steal cash
bundles from each other's master bedroom, jail the intruders they catch at home,
and rescue jailed teammates.

- **Modes:** the host picks **2v2, 3v3, or 4v4** when creating the room.
- **Cash to win:** the host picks how many bundles start in each team's bedroom
  (3, 4, or 5) — the target to win a round is derived from that: **3 bundles →
  first to 5**, **4 bundles → first to 7**, **5 bundles → first to 9**. A team's
  score is the number of bundles currently in its master bedroom: its own that
  haven't been stolen **plus** everything it has banked. First team to reach the
  target wins the round immediately; if the timer runs out first, the team with
  more bundles in its bedroom wins (a tie replays the round). Best of 3 rounds.
- **Backyards:** each house has a private backyard along its outer edge, with
  second doors into the master bedroom and basement (plus one from the living
  room) — extra routes to chase and escape. The backyard is home turf: owners
  can jail intruders caught there, same as inside the house.
- **Basements are one-way for the enemy:** you can't enter your own basement
  (so you can't camp the rescue entrances) — but you can walk into the enemy's
  basement, through their living room or backyard, to free a captured teammate.

Built with **Three.js** (client, 3rd-person 3D) + **Colyseus** (server) + **TypeScript** + **Vite**.
See `cash-grab-prd.md` for the full spec.

---

## Beginner's Guide: Getting Started (Step-by-Step)

### What You Need

1. **Node.js** — This is free software that lets your computer run the game server. 
   - Download from https://nodejs.org/ (get the "LTS" version, the green button)
   - Install it like any other program
   - When done, you'll have `npm` (a tool to download game code libraries)

2. **The game code** — You already have this folder!

3. **A terminal** — This is how you give your computer instructions. It looks scary but it's just text.
   - **Windows:** Press `Win + R`, type `cmd`, press Enter
   - **Mac:** Open Spotlight (Cmd + Space), type `terminal`, press Enter
   - **Linux:** Open your applications and search for "Terminal"

### What You'll See

When you open the terminal, you'll see a blank screen with a blinking cursor. This is normal! You type commands here and press Enter.

### Actually Running the Game

**Step 1: Get into the game folder**

Copy this text, paste it in the terminal, and press Enter:
```
cd path/to/SAP_Game
```
(Replace `path/to/SAP_Game` with wherever you saved this folder. Example: On Windows it might be `C:\Users\YourName\Desktop\SAP_Game`)

The terminal should show you're now in the right place (it'll say "SAP_Game" or similar).

**Step 2: Download all the game libraries** (one-time, takes ~2 minutes)

Copy, paste, and press Enter:
```
npm run install:all
```

You'll see a bunch of text downloading. Let it finish — don't close the terminal.

**Step 3: Start the game server**

Copy, paste, and press Enter:
```
npm run play
```

The terminal will print:
```
Cash Grab server running on port 2567
```

**Congratulations!** The game is now running on your computer.

### Playing the Game

1. **Open your browser** (Chrome, Firefox, Safari, Edge — any will work)
2. **Go to:** `http://localhost:2567`
3. **Type your name**, pick the **mode** (2v2, 3v3, or 4v4) and **bundles per team**, then click "Create Room"
4. **You'll get a 4-letter code** (like `AEKF`) — write it down!
5. **Open a new browser tab** for each other player and do the same thing, but click "Join" and paste the code
6. **You're the host** (whoever created the room) — you can move players between teams,
   add AI bots to fill any empty slots, and press **Start Game** whenever you're ready.
   Nothing starts automatically

### Getting Friends to Play

#### **If they're on the same WiFi (home/office):**

1. Find your computer's IP address (this is like a phone number for your computer on WiFi):
   - **Windows:** In the terminal, type `ipconfig` and press Enter. Look for a number like `192.168.1.23`
   - **Mac:** In the terminal, type `ipconfig getifaddr en0` and press Enter
   - **Linux:** In the terminal, type `hostname -I` and press Enter

2. Tell your friends: "Open `http://[your-number]:2567` in their browser" (example: `http://192.168.1.23:2567`)

3. They type their name, enter your room code, and click "Join"

#### **If they're far away (different WiFi):**

You need to create a tunnel (think of it like a secret door to your computer through the internet):

1. **Download Cloudflare Tunnel** (it's free): https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/
2. **Open a second terminal window** (don't close your game one!)
3. Copy and paste this, then press Enter:
   ```
   cloudflared tunnel --url http://localhost:2567
   ```
4. You'll see a long URL like: `https://random-words.trycloudflare.com`
5. **Copy that URL and send it to your friends** — they paste it in their browser, type their name, enter your room code, and click "Join"

### Troubleshooting

- **"Can't find npm"** → You didn't install Node.js. Go download it and restart your terminal.
- **"Port 2567 already in use"** → Close any other copies of the game, wait 10 seconds, try again.
- **Friends can't connect** → Make sure the URL is correct and your computer isn't in sleep mode.

---

## Play with your friends (the easy way)

The game server can also serve the game page, so **everyone uses one single link** —
no separate client to run.

### 1. One-time setup

```bash
npm run install:all
```

(Installs both the client and server. Requires Node.js 18+.)

### 2. Start the game

```bash
npm run play
```

This builds the game and starts the server. When it's ready you'll see:

```
Cash Grab server running on port 2567
```

Now open **http://localhost:2567** in your browser, type your name, and click
**Create Room**. You'll get a 4-letter **room code** (e.g. `AEKF`).

### 3. Get your friends in

Pick whichever matches where your friends are:

**A) Same WiFi / same house (easiest)**
1. Find your computer's local IP address:
   - **macOS:** `ipconfig getifaddr en0`
   - **Windows:** `ipconfig` → look for "IPv4 Address"
   - **Linux:** `hostname -I`
   - It looks like `192.168.1.23`.
2. Tell your friends to open **`http://<your-ip>:2567`** (e.g. `http://192.168.1.23:2567`).
3. They type their name, enter your **room code**, and click **Join**.

**B) Friends somewhere else (over the internet)**

Your friends can't reach your `localhost`/home IP, so expose the one port with a
free tunnel. Using [cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/downloads/)
(no account needed):

```bash
# in a second terminal, while `npm run play` is running
cloudflared tunnel --url http://localhost:2567
```

It prints a public HTTPS URL like `https://random-words.trycloudflare.com`.
Share **that URL** with your friends — they open it, enter your **room code**, and
join. (Any tunnel works: ngrok `ngrok http 2567`, VS Code port forwarding, etc.)

The room's host controls the lobby: move players between teams, fill any empty
slots with AI bots, and press **Start Game** when ready — nothing starts on its own.
The first half to join default to Team B / orange, the rest to Team A / blue.

> Want to test alone first? Open **http://localhost:2567** in 4 browser tabs and
> create/join with the room code — each tab is a player.

---

## Controls

- **Mouse** — look around (FPS-style). Click the game once to lock the mouse;
  **ESC** frees it again.
- **W / ↑** — walk the direction the camera faces; **A / D** — strafe
  left/right; **S / ↓** — walk backward. The 3rd-person camera stays behind
  your character at whatever heading your mouse set; the minimap is the map
  reference.
- **SPACE** — context action: pick up cash, **lock** an enemy caught in your house,
  rescue a jailed teammate, or steal an already-scored bundle. A prompt appears
  above your character whenever SPACE will do something.
- Carried cash **banks automatically** the moment you step back into your own home.

## How to read the game

- The **minimap** (top) shows the whole house and where everyone is — your dot has
  a white ring.
- There's **no score counter** by design: to see the score, look at the cash
  stacked in each master bedroom (also shown in the world). Whoever has more
  bundles in their bedroom is winning.
- Carrying cash slows you down, so watch for defenders.

---

## For developers

Run the client and server separately with hot-reload:

```bash
npm run dev:server   # Colyseus on ws://localhost:2567
npm run dev:client   # Vite on http://localhost:5173  (open this one)
```

In dev mode the client automatically talks to the server on port 2567. Friends on
your LAN can also open `http://<your-ip>:5173` during development.

Advanced server override (point the client at a specific server):
- add `?server=host:port` to the URL, or
- build the client with `VITE_SERVER_URL=host:port`.

```
cash-grab/
├── client/    # Three.js 3D frontend (scene, characters, camera, HUD, lobby, network)
├── server/    # Colyseus game server (room logic, schema, zones)
└── package.json  # convenience scripts: install:all, play, dev:server, dev:client
```

## Status

Phase 1 MVP. Stick-figure players, colored-zone world, no sound/art yet (by
design for this phase). All mechanics — pickup, carry, auto-deposit, lock/jail,
rescue, auto-release, steal-back, first-to-target win, timer fallback, round
reset, best-of-3 — are implemented and verified with a scripted multi-client
logic test and browser tests. Selectable **2v2 / 3v3 / 4v4** modes and a
host-chosen bundles-per-team count, which derives the cash-to-win target.
Known-closed loopholes: score can't drift or be drained
for free (a caught thief returns the point to the team that earned it), jailed
players can't rescue, a bundle carried by someone who disconnects returns to
play, and neither team can camp inside its own basement.
