(() => {
  "use strict";
  const alphabet = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  const prefix = "downstack-web-v1-";
  const makeCode = () => Array.from(crypto.getRandomValues(new Uint8Array(10)), n => alphabet[n % 32]).join("");

  function openRoom(hosting, entered) {
    const code = hosting ? makeCode() : entered.trim().toUpperCase().replace(/[ -]/g, "");
    const events = [], links = new Map(), pending = new Set();
    let peer, closed = false, failed = false, assigned = 2, joined = false;
    const controller = new AbortController();
    const push = event => { if (!closed && !failed) events.push(event); };
    function fail(message) {
      if (closed || failed) return;
      failed = true;
      events.length = 0;
      events.push({kind:"error",message});
    }
    const timer = setTimeout(() => fail("Room connection timed out. Check the code and broker. A restrictive network may need a TURN relay."),45000);
    function ready(id) {
      joined = true;
      clearTimeout(timer);
      push({kind:"ready",id,code});
    }
    function attach(conn, remoteId) {
      if (closed || pending.size + links.size >= 12 || wire.refuse) { conn.close(); return; }
      pending.add(conn);
      let announced = false;
      const limit = setTimeout(() => { if (!announced) conn.close(); },30000);
      conn.on("open", () => {
        if (closed || failed) {conn.close(); return;}
        if (hosting) {
          const welcome = new Uint8Array(5);
          new DataView(welcome.buffer).setUint32(1,remoteId);
          conn.send(welcome.buffer);
          announced = true;
          clearTimeout(limit);
          pending.delete(conn);
          links.set(remoteId,conn);
          push({kind:"join",id:remoteId});
        }
      });
      conn.on("data", raw => {
        if (closed || failed || !(raw instanceof ArrayBuffer) || raw.byteLength < 1 || raw.byteLength > 65539) return;
        const bytes = new Uint8Array(raw);
        if (!hosting && !announced && bytes[0] === 0 && bytes.length === 5) {
          const id = new DataView(raw).getUint32(1);
          if (id < 2 || id > 2147483647) {conn.close();return;}
          announced = true;
          clearTimeout(limit);
          pending.delete(conn);
          links.set(1,conn);
          ready(id);
          return;
        }
        if (!announced || bytes[0] !== 1 || bytes.length <= 3 || bytes[1] > 2 || bytes[2] > 31) return;
        if (events.length >= 512) {
          if (bytes[1] === 2) conn.close();
          return;
        }
        push({kind:"packet",id:remoteId,mode:bytes[1],channel:bytes[2],bytes:bytes.subarray(3)});
      });
      function lost() {
        clearTimeout(limit);
        pending.delete(conn);
        if (links.get(remoteId) === conn) {
          links.delete(remoteId);
          if (hosting) push({kind:"leave",id:remoteId});
        }
        if (!hosting) fail("The browser host disconnected or the WebRTC connection could not open.");
      }
      conn.on("close",lost);
      conn.on("error",() => {lost();conn.close();});
    }
    const wire = {
      refuse:false,
      nextEvent:() => events.shift() || null,
      sendPacket(target, mode, channel, encoded) {
        if (closed || failed || !joined || (target > 0 && !links.has(target))) return false;
        const text = atob(encoded), bytes = new Uint8Array(3 + text.length);
        bytes.set([1,mode,channel]);
        for (let i=0;i<text.length;i++) bytes[i+3]=text.charCodeAt(i);
        for (const [id,conn] of links) {
          if ((target > 0 && id !== target) || (target < 0 && id === -target)) continue;
          const queued = conn.dataChannel?.bufferedAmount || 0;
          if (mode !== 2 && queued > 65536) continue;
          if (queued > 1048576) {conn.close();return false;}
          try {conn.send(bytes.buffer);} catch {conn.close();return false;}
        }
        return true;
      },
      dropPeer(id) {links.get(id)?.close();},
      close() {
        if (closed) return;
        closed = true;
        clearTimeout(timer);
        controller.abort();
        for (const conn of [...pending,...links.values()]) conn.close();
        peer?.destroy();
        links.clear();pending.clear();events.length = 0;
      }
    };
    async function start() {
      if (!/^[A-HJ-NP-Z2-9]{10}$/.test(code)) throw Error("Enter the 10-character code from a browser host.");
      const settings = window.DOWNSTACK_RTC;
      let iceServers = settings.iceServers;
      if (settings.iceEndpoint) {
        const response = await fetch(settings.iceEndpoint,{cache:"no-store",signal:controller.signal});
        if (!response.ok) throw Error("The relay credential service is unavailable.");
        iceServers = (await response.json()).iceServers;
        if (!Array.isArray(iceServers)) throw Error("The relay service returned invalid settings.");
      }
      if (closed || failed) return;
      const options = {...(settings.broker || {}),config:{iceServers},debug:0};
      peer = hosting ? new Peer(prefix+code,options) : new Peer(options);
      peer.on("open",() => {
        if (joined || closed || failed) return;
        if (hosting) ready(1);
        else {
          push({kind:"status",message:"Room lookup complete. Connecting to host..."});
          attach(peer.connect(prefix+code,{serialization:"raw",reliable:true,label:"downstack-v1"}),1);
        }
      });
      peer.on("connection", conn => {
        if (!hosting || conn.label !== "downstack-v1" || wire.refuse) {conn.close();return;}
        attach(conn,assigned++);
      });
      peer.on("error", e => {
        if (e.type === "peer-unavailable") fail("Room not found. Check the browser room code and that the host is still online.");
        else if (!joined || e.type !== "network") fail("Browser room service: "+e.type+". Check the connection and try again.");
      });
      peer.on("disconnected",() => {
        if (closed || failed || !joined) return;
        push({kind:"status",message:"Room discovery disconnected. Reconnecting..."});
        if (!peer.destroyed) {try {peer.reconnect();} catch {fail("Room discovery could not reconnect.");}}
      });
    }
    start().catch(e => fail(e.message || "Browser room could not start."));
    return wire;
  }
  window.DownstackNet = {openRoom};
})();
