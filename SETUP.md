# Put Downstack on GitHub Pages

The ZIP already contains a playable build. You can publish it with a GitHub account and GitHub Desktop. Godot, Python and Node.js are optional developer tools.

## 1. Create a repository

1. Download **Downstack_Pages_Kit.zip** and extract it. Open the folder that contains `AGENTS.md`, `game`, `tools` and `docs`. Open `docs` and confirm that `index.html`, `index.pck` and `index.wasm` are together.
2. Sign in to GitHub in your browser. Use **+ → New repository**. Choose your own account as the owner. A name such as **downstack-play** works well.
3. Select **Public** for a free-account Pages site. Turn on **Add a README file** so the first branch exists. Select **Create repository**. These instructions use a fresh repository so the original Windows project and its release settings are preserved.
4. Install GitHub Desktop, sign in, and choose **File → Clone repository**. On the **GitHub.com** tab, select the repository you just created. Pick a local folder and click **Clone**. In the top bar, confirm **Current branch** says **main**. If your account created a differently named default branch, use its actual name throughout this guide.

[Get GitHub Desktop](https://desktop.github.com/download/) · [GitHub Pages availability](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages)

## 2. Copy and push the game

1. In GitHub Desktop, choose **Repository → Show in Explorer** on Windows or **Show in Finder** on macOS.
2. Copy the **contents** of the extracted kit directly into that repository folder. Include the hidden `.gitignore` and `docs/.nojekyll` files. On Windows, turn on **View → Show → Hidden items** if needed. On macOS, press **Command–Shift–period**.
3. At the repository's top level you should now see `docs/index.html`, `game/project.godot`, `tools/build_web.py`, `AGENTS.md`, `SETUP.md` and `IMPROVEMENTS.txt`. If the path is `Downstack_Pages_Kit/docs/index.html` inside the repository, move the kit contents up one level.
4. In Desktop, open **Changes**. Look for **docs/index.wasm** and **docs/index.pck** in the file list. Enter **Add playable Downstack web build** in the Summary box, choose **Commit to main**, then **Push origin**. On GitHub.com open the repository's **Code → docs** folder and confirm both files arrived.

The WebAssembly runtime is about 38 MiB. GitHub's browser uploader has a 25 MiB file limit. GitHub Desktop can push this file using normal Git. Keep the separate Windows download out of the Pages repository. [GitHub file limits](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github)

## 3. Turn on Pages

1. Open the **repository** on GitHub.com. In its top navigation click **Settings**, then **Pages** in the left sidebar. On a narrow window, **Settings** can be in the repository's overflow menu. You need repository administration access.
2. Under **Build and deployment**, set these values.

   | Setting | Value |
   | --- | --- |
   | Source | **Deploy from a branch** |
   | Branch | **main** (or your actual default branch) |
   | Folder | **/docs** |
   | Custom domain | Leave empty for the default GitHub address |

3. Click **Save** beside the branch and folder. Keep **Enforce HTTPS** enabled when available.
4. Open the repository's **Actions** tab. Wait for the **pages build and deployment** run for your commit to finish successfully. Return to **Settings → Pages → Visit site**. A project called `downstack-play` under the account `example-player` would open at `https://example-player.github.io/downstack-play/`. The public URL ends at the repository name. GitHub already serves the contents of `docs` there.

[GitHub's publishing-source instructions](https://docs.github.com/en/pages/getting-started-with-github-pages/configuring-a-publishing-source-for-your-github-pages-site)

## 4. Test as a player

1. Open the HTTPS site in a browser with WebGL 2 and WebAssembly. Allow the first download to finish. Click inside the game to give it keyboard focus and enable audio.
2. Choose **40-line sprint**, select a keyboard or connected controller, choose **Use this player**, then **Start 40-line sprint**. Resize the window during play. Check the grid, ghost piece, hold and next queue. Keyboard and controller are the supported gameplay inputs.
3. To bring an existing Windows record over, close the Windows game first. Press **Win+R**, enter `%APPDATA%\Godot\app_userdata\Downstack` and press Enter. In the web game's **Settings → Import save**, select `preferences.cfg` from that folder. Return home, check the Sprint best and reload the page. The faster of two records wins. The imported settings take effect in the browser.
4. Use **Settings → Export save** to back up the record and controls before switching browser, device or domain. Site data stays in the browser profile. Private browsing or clearing site data can erase it.
5. For an online match, both players open the same site's current build. Host chooses **Network play → Online → Create room** and shares the 10-character room code privately. Guest chooses **Network play → Online**, enters the code, then clicks **Join room**. On each screen select a device and choose **Join as player**. Once both names appear, the host chooses **Start match**. Check that moves and locked pieces appear on the other screen. Keep the host tab open through the match.

The browser build uses WebRTC rooms between browsers. The Windows executable uses separate EOS room codes or direct LAN/IP. A player on a Windows PC can open the Pages URL to play with any other browser player.

## 5. When something goes wrong

| Symptom | What to check |
| --- | --- |
| 404 at the site address or a README appears | Open **Visit site** from Settings. Confirm the selected branch and **/docs** folder. On that branch, check the exact lowercase path `docs/index.html`. Check the deployment result for your pushed commit. |
| Loading stalls or the browser reports a WebAssembly error | In Developer Tools → Network, reload and check that `index.wasm`, `index.js` and `index.pck` all return 200 at the repository URL. The WASM file should be about 38 MiB. If it is tiny, check for an accidental Git LFS pointer. Restore all exported files from the same build, push again, wait for deployment, then hard-reload. Enable graphics acceleration if WebGL 2 is unavailable. |
| No room code appears | Check that the broker is reachable from the host browser. Network filters can block WebSockets. Reopen **Network play** and create a fresh room after connectivity returns. |
| Room not found | Check the host still has the lobby open, the code belongs to a browser room, and both players use the same site and broker configuration. |
| Room lookup succeeds but connection times out | Try two browsers on the same network, then try two separate networks. A restrictive network may require the TURN relay described below. |
| Record disappears | Open the same site in the same browser profile. Check that the browser allows site storage. Import a previously exported backup. |

## Optional multiplayer infrastructure

The shipped default uses PeerJS Cloud to look up rooms and a public STUN service to discover connection candidates. GitHub Pages serves the game files. The host runs the match. The signaling broker is an external dependency, and its availability affects room creation and joining. TURN relays game traffic when a direct WebRTC path fails.

- **Own the room service.** Run PeerServer on a separate service that supports long-lived WebSockets. Follow its HTTPS deployment guide, enable WebSocket upgrades at your reverse proxy, and expose the same path for its HTTP and WebSocket requests. For a local broker test, run `npx --yes --package peer@1.0.2 peerjs --host 127.0.0.1 --port 9000 --path /rooms`. The local address is for testing on your PC. A published site needs a publicly reachable HTTPS/WSS endpoint.
- **Point the game at it.** In `game/web/rtc-config.js`, replace `broker: null` with `broker: { host: "rooms.example.org", port: 443, path: "/rooms", secure: true }`, substituting your real hostname and route. Copy the edited file to `docs/rtc-config.js`, commit both and push. A broker-only change needs no Godot rebuild.
- **Enable TURN for restrictive networks.** Use a managed TURN provider or a TURN server you control. Set up a small HTTPS endpoint on a separate backend. It should mint short-lived credentials, return a JSON object shaped like the example below, allow your Pages origin via CORS and send `Cache-Control: no-store`. Keep the provider's account token or TURN signing secret on that backend. Set `iceEndpoint` in both copies of `rtc-config.js` to your endpoint URL. Its response supplies the complete ICE server list. Replace the sample URLs with real endpoints your provider supports.

```json
{
  "iceServers": [
    { "urls": "stun:stun.example.org:3478" },
    {
      "urls": ["turn:turn.example.org:3478?transport=udp", "turns:turn.example.org:443?transport=tcp"],
      "username": "short-lived-username",
      "credential": "short-lived-credential"
    }
  ]
}
```

After publishing, test from two separate connections, such as home broadband and a phone hotspot. For a relay test, inspect the selected candidate pair in the browser's WebRTC diagnostics and confirm a **relay** candidate was used. An ordinary same-Wi-Fi match cannot verify that path.

[PeerServer setup](https://peerjs.com/server/getting-started) · [WebRTC TURN guide](https://webrtc.org/getting-started/turn-server)

## Update the site later

For gameplay changes, edit the source under `game`. Install the standard Godot **4.7.2** editor, its matching export templates (**Editor → Manage Export Templates**) and Python 3. From the folder containing `AGENTS.md`, run the following in PowerShell. Substitute the actual editor executable path.

```powershell
py -3 tools/build_web.py --godot "C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe"
py -3 -m http.server 8000 --bind 127.0.0.1 --directory docs
```

Open `http://127.0.0.1:8000/` to test the local build. On macOS/Linux use `python3` and your Godot executable. Stop the local server with **Ctrl+C**. Commit both the changed source and the regenerated `docs` files, then push to the publishing branch. Pages deploys the new commit automatically. The first publication can use the prebuilt `docs` folder as supplied.

[Godot web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html)
