# Downstack maintainer handoff

## Goal

Maintain the original Downstack falling-block game as a playable GitHub Pages site and a compatible Windows game. Keep its controls, art, rules, Sprint personal bests and multiplayer behavior consistent across releases. The browser edition should open from an ordinary project URL, save locally and let friends start a room with a short code. This kit is the 0.9.2.1-fix2 community build.

## If you are opening this in ChatGPT

Give your assistant the **whole Pages kit or access to the extracted repository**, together with this file. The file identifies the project but contains no game assets. A first message you can paste is:

> Read AGENTS.md, SETUP.md and IMPROVEMENTS.txt from my Downstack repository. Help me get the supplied build live on my own GitHub Pages site. Check that docs/index.html, index.wasm, index.pck and .nojekyll are present. Walk me through any GitHub settings I need to change. After it is live, help me verify a Sprint save after reload and a browser room between two separate networks. Keep using this Godot project for future fixes.

If you already deployed it, include the public URL, both browsers/versions and the last action that worked. For a rendering issue, include a screenshot, browser window dimensions, browser zoom and operating-system display scaling. For room issues, record whether creation, lookup, connection, admission, countdown or board updates failed.

## Source map

| Location | Responsibility |
| --- | --- |
| `game/project.godot`, `game/main.tscn` | Shared Godot 4.7.2 project and entry scene. |
| `game/scripts/board.gd` | Fixed-tick board, collisions, rotation, drops, garbage, Sprint completion and snapshots. |
| `game/scripts/board_view.gd` | Playfield drawing, embedded viewport scaling, previews, ghost and garbage meter. |
| `game/scripts/main.gd` | Home, lobby, match and settings flow. Also handles adaptive layout, local records and browser import/export. |
| `game/scripts/input_settings.gd` | Per-device profiles, binding normalization and platform-specific preferences path. |
| `game/scripts/session.gd` | Game protocol 9, room admission, roster, ownership, RPCs and board updates. |
| `game/scripts/browser_peer.gd`, `game/web/rooms.js` | Bridge from Godot multiplayer to browser WebRTC data channels. Host acts as server. |
| `game/web/rtc-config.js`, `game/web/saves.js` | Broker/ICE configuration and import parsing. Vendored PeerJS 1.5.5 and license are in the same directory. |
| `game/scripts/eos_peer.gd` | Windows EOS transport. Direct-IP/LAN uses ENet. |
| `game/export_presets.cfg`, `tools/build_web.py` | Web preset and repeatable export. The builder copies browser adapters and licenses alongside the Godot files. |
| `docs/` | Ready-to-publish site. The repository uses **main → /docs**. Keep filenames and relative paths intact. |
| `game/tests/`, `tools/check_game.py`, `tools/check_browser_rooms.py` | Game regressions, isolated desktop test runner and two-browser room test. |

## What to preserve

- Render the shared 10 × 20 visible field. Use the viewport's final transform and the board's canvas transform when converting an edge to output pixels. The embedded-window popup transform can omit canvas scaling. Adjacent ghost edges must remain visible on a partially filled row.
- Keep one simulation for the browser and desktop. Preview animations and rendering operate independently of the board's 120 Hz simulation. A slow network or browser resize must never advance piece clocks.
- Keep `game/web` as the source for browser scripts. A full web export overwrites their copies in `docs`. Keep `index.html`, `index.js`, `index.pck` and `index.wasm` from the same export. The single-threaded compatibility build runs without custom cross-origin-isolation headers.
- Desktop uses `user://preferences.cfg`. Web uses the per-game file `user://downstack-preferences.cfg` in Godot's IndexedDB-backed filesystem. Preserve the ConfigFile sections so Windows and browser save exports can move between builds. A faster imported Sprint time wins together with its associated piece count. Test using disposable saves.
- Browser rooms use ten characters and the `downstack-web-v1-` discovery prefix. Desktop EOS uses its own `DS8-` codes. Same-room browser-to-Windows-executable cross-play would need a common native/web transport and a separate interoperability test. Desktop users can play with browser users today by opening the site.
- The default has external PeerJS signaling and STUN. `iceEndpoint` accepts an HTTPS endpoint returning short-lived TURN credentials. Configuration in public files is visible to players. Keep signing secrets and native EOS configuration outside the public Pages source. Preserve the upstream MIT and bundled runtime licenses.

## Build and run

For first publication, follow **SETUP.md**. To run the prebuilt site locally from the repository root:

```powershell
py -3 -m http.server 8000 --bind 127.0.0.1 --directory docs
```

Open `http://127.0.0.1:8000/`. For source changes, open `game/project.godot` with the standard Godot **4.7.2** editor. Install matching export templates. On Windows, set the path to the console executable and run:

```powershell
$godot = "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
py -3 tools/check_game.py --godot $godot
py -3 tools/build_web.py --godot $godot
```

The gameplay runner creates a disposable save directory per suite on Windows and Linux. On Linux substitute `python3` and the editor executable. The web build also works independently of the test runner.

## Reproduce a browser-room check

Install Python, Node.js and a current Chromium browser for this optional maintainer check. Use a virtual environment for Playwright if desired. The following example uses Windows and an installed Chrome.

1. In a terminal at the repository root, run `py -3 -m pip install playwright`.
2. In that terminal, run `npx --yes --package peer@1.0.2 peerjs --host 127.0.0.1 --port 9000 --path /rooms` and leave it running.
3. In a second terminal in the same folder, run:

   ```powershell
   py -3 tools/check_browser_rooms.py --browser "C:\Program Files\Google\Chrome\Application\chrome.exe"
   ```

4. Look for two **ROOM CHECK PASS** lines. The test opens isolated browser clients, uses the game's host/join menu actions, adds both players, starts the match and checks that both receive the remote board. It supplies the local broker configuration only inside its test pages. Stop the broker with **Ctrl+C** afterward.
5. Repeat a manual match from the published HTTPS URL with players on separate networks. Record the connection type and whether either side needed TURN. Test a new room after disconnecting. Keep the public-origin and separate-network results distinct from the loopback test.

## Release checks and remaining work

The packaged build passed the game regression suites, a two-browser match through a local PeerServer, browser save import/export/reload, a packaged Windows LAN match and an EOS bridge availability check. The browser renderer was checked at eight sizes including portrait, ultrawide and 4K. See **IMPROVEMENTS.txt** for exact coverage. After publishing, verify your real broker and separate-network path. Physical Safari/iPhone, hardware gamepads and live native EOS matches on different PCs remain field tests.

This kit is based on the original repository at commit `10ea7a8709a82203cca4a82ea25372c0d7aa8d60`. It includes the complete browser game source and ready web export. For work on the native C++ bridge, start with the pinned upstream checkout and its `native/eos`, `tools` and `EOS_SETUP.md`. The separate Windows ZIP includes `developer/Downstack-fix1.patch`, which contains the earlier bridge-source changes. Apply that patch to the pinned checkout first, then overlay this kit's shared scripts, project and web files as appropriate. The packaged Windows build uses the original supplied native DLLs. Changing bridge source requires the licensed SDK and a native rebuild.

[Pinned original Downstack source](https://github.com/Tspin420/down-stack-/tree/10ea7a8709a82203cca4a82ea25372c0d7aa8d60)
