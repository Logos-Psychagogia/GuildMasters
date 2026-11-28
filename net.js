// Online play glue for the web build. Godot calls window.gmnet through JavaScriptBridge.
// Messages go through free public MQTT brokers over secure WebSockets, which work on any network,
// unlike direct peer-to-peer links that many home routers and mobile networks block.
// Each side subscribes and publishes on every broker it reaches, so the two players meet as long as
// one broker works for both; the receiver drops the copies and puts messages back in order.
// Add ?local to the URL to link two tabs of the same browser instead (testing, no internet needed).
window.gmnet = (() => {
  const BROKERS = ["wss://broker.hivemq.com:8884/mqtt", "wss://broker.emqx.io:8084/mqtt"];
  const ROOT = "guildmasters/v1/";
  const CHUNK = 16000;   // public brokers cap message size; big states go in pieces
  const LOCAL = new URLSearchParams(location.search).has("local");
  const SID = Math.random().toString(36).slice(2, 10);   // this page load, so a reloaded sender starts over
  let clients = [], up = [], onMsg = null, onStatus = null, room = "", inbox = "", outbox = "", seq = 0, channel = null;
  let parts = {};     // seq -> chunks of a message not complete yet
  let ready = {};     // seq -> complete message waiting for the ones before it
  let from = "", next = 0, gapTimer = null;

  const newCode = () => {
    const a = "ABCDEFGHJKLMNPQRSTUVWXYZ";
    let s = "";
    for (let i = 0; i < 5; i++) s += a[Math.floor(Math.random() * a.length)];
    return s;
  };

  function receive(raw) {
    let m;
    try { m = JSON.parse(raw); } catch (e) { return; }
    if (typeof m.d !== "string" || typeof m.sid !== "string" || !Number.isInteger(m.seq) ||
        !(m.n >= 1 && m.n <= 4000) || !(m.i >= 0 && m.i < m.n)) return;
    if (m.sid !== from) { from = m.sid; next = m.seq; parts = {}; ready = {}; }   // first message, or the other page reloaded
    if (m.seq < next || ready[m.seq] !== undefined) return;                  // a copy from the other broker
    const p = parts[m.seq] || (parts[m.seq] = { n: m.n, got: 0, d: [] });
    if (p.d[m.i] === undefined) { p.d[m.i] = m.d; p.got++; }
    if (p.got < p.n) return;
    delete parts[m.seq];
    ready[m.seq] = p.d.join("");
    flush();
  }

  // Hand over messages in order. A gap left for 3 s (lost on every broker) is skipped.
  function flush() {
    while (ready[next] !== undefined) { const d = ready[next]; delete ready[next]; next++; onMsg(d); }
    clearTimeout(gapTimer);
    const waiting = Object.keys(ready).map(Number);
    if (waiting.length) gapTimer = setTimeout(() => { next = Math.min(...waiting); flush(); }, 3000);
  }

  function start(code, me) {
    room = code;
    inbox = ROOT + code + (me === "h" ? "/to-host" : "/to-guest");
    outbox = ROOT + code + (me === "h" ? "/to-guest" : "/to-host");
    if (LOCAL) {
      channel = new BroadcastChannel("gm-" + code);
      channel.onmessage = (e) => { if (e.data.to === inbox) receive(e.data.d); };
      setTimeout(() => { if (me === "h") onStatus("code:" + code); onStatus("connected"); }, 0);
      return;
    }
    clients.forEach((c) => c.end(true));
    clients = []; up = [];
    let told = false;
    BROKERS.forEach((url, k) => {
      const c = mqtt.connect(url, { reconnectPeriod: 3000, connectTimeout: 8000, clean: true });
      clients.push(c); up.push(false);
      c.on("connect", () => {
        c.subscribe(inbox, { qos: 1 });
        const was = up.some(Boolean);
        up[k] = true;
        if (me === "h" && !told) { told = true; onStatus("code:" + code); }
        if (!was) onStatus("connected");
      });
      c.on("close", () => { if (up[k]) { up[k] = false; if (!up.some(Boolean)) onStatus("closed"); } });
      c.on("message", (_t, buf) => receive(buf.toString()));
      c.on("error", () => {});
    });
    setTimeout(() => { if (!up.some(Boolean)) onStatus("error:Can't reach the online room service. Check your internet connection and reload the page."); }, 15000);
  }

  return {
    host(msgCb, statusCb) { onMsg = msgCb; onStatus = statusCb; start(newCode(), "h"); },
    join(code, msgCb, statusCb) { onMsg = msgCb; onStatus = statusCb; start(String(code).trim().toUpperCase(), "g"); },
    send(s) {
      const n = Math.max(1, Math.ceil(s.length / CHUNK));
      const at = seq++;
      for (let i = 0; i < n; i++) {
        const msg = JSON.stringify({ sid: SID, seq: at, i, n, d: s.slice(i * CHUNK, (i + 1) * CHUNK) });
        if (LOCAL) { channel.postMessage({ to: outbox, d: msg }); continue; }
        clients.forEach((c, k) => { if (up[k]) c.publish(outbox, msg, { qos: 1 }); });
      }
    },
    get room() { return room; },
    // Invite links: <page>?room=CODE pre-fills the code on the friend's screen.
    invite(code) { return location.origin + location.pathname + "?room=" + code + (LOCAL ? "&local" : ""); },
    get urlRoom() { return (new URLSearchParams(location.search).get("room") || "").toUpperCase(); },
    copy(text) {
      if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(text).catch(() => prompt("Copy this:", text)); return; }
      prompt("Copy this:", text);
    },
  };
})();
