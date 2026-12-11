"""Exercise two complete browser game clients through a running PeerServer."""
import argparse
import asyncio
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import json
from pathlib import Path
import threading

from playwright.async_api import async_playwright

SITE = Path(__file__).resolve().parents[1] / "docs"


async def run(args, url):
    async with async_playwright() as playwright:
        flags = [
            "--allow-loopback-in-peer-connection", "--disable-features=WebRtcHideLocalIpsWithMdns",
            "--use-fake-device-for-media-stream", "--enable-unsafe-swiftshader", "--use-angle=swiftshader",
            "--disable-background-timer-throttling", "--disable-renderer-backgrounding",
            "--disable-backgrounding-occluded-windows",
        ]
        browser = await playwright.chromium.launch(executable_path=args.browser, args=flags)

        async def client(role, code=""):
            context = await browser.new_context(viewport={"width": 1024, "height": 768})
            # The two loopback peers in this automated test use a synthetic device.
            await context.grant_permissions(["local-network-access", "microphone"])
            flags = ["--", "--room-check=" + role]
            if code:
                flags.append("--room-check-code=" + code)
            html = (SITE / "index.html").read_text("utf8")
            needle = "const engine = new Engine(GODOT_CONFIG);"
            if needle not in html:
                raise RuntimeError("The Godot web shell changed. Update the test argument injection.")
            html = html.replace(needle, "GODOT_CONFIG.args=" + json.dumps(flags) + ";" + needle)
            await context.route(url, lambda route: route.fulfill(body=html, content_type="text/html"))
            config = {"broker": {"host": "127.0.0.1", "port": args.port, "path": args.path,
                                 "secure": False}, "iceServers": [], "iceEndpoint": ""}
            await context.route("**/rtc-config.js", lambda route: route.fulfill(
                body="window.DOWNSTACK_RTC=" + json.dumps(config), content_type="application/javascript"))
            source = (SITE / "rooms.js").read_text("utf8")
            source += """
const originalOpenRoom = DownstackNet.openRoom;
DownstackNet.openRoom = (...args) => {
  const room = originalOpenRoom(...args), next = room.nextEvent;
  room.nextEvent = () => {
    const event = next();
    if (event?.kind === 'ready') window.testRoomCode = event.code;
    return event;
  };
  return room;
};"""
            await context.route("**/rooms.js", lambda route: route.fulfill(
                body=source, content_type="application/javascript"))
            page = await context.new_page()
            result = asyncio.get_running_loop().create_future()

            def report(message):
                line = message.text
                if "ROOM CHECK" in line:
                    print(role, line, flush=True)
                if "ROOM CHECK PASS:" in line and not result.done():
                    result.set_result(True)
                elif "ROOM CHECK FAIL:" in line and not result.done():
                    result.set_exception(RuntimeError(role + " " + line))

            page.on("console", report)
            await page.goto(url)
            return page, result

        try:
            host, host_result = await client("host")
            await host.wait_for_function("window.testRoomCode", timeout=60000)
            _, guest_result = await client("guest", await host.evaluate("window.testRoomCode"))
            await asyncio.wait_for(asyncio.gather(host_result, guest_result), timeout=130)
        finally:
            await browser.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--browser", help="Path to a Chromium or Chrome executable")
    parser.add_argument("--port", type=int, default=9000, help="Loopback PeerServer port")
    parser.add_argument("--path", default="/rooms", help="PeerServer path")
    args = parser.parse_args()
    handler = partial(SimpleHTTPRequestHandler, directory=str(SITE))
    with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        try:
            asyncio.run(run(args, "http://127.0.0.1:" + str(server.server_port) + "/"))
        finally:
            server.shutdown()
