// YB Padel rooms: pairs players by code, passes WebRTC signalling, and relays game packets when P2P fails.
// One Durable Object per room, hibernating, so an idle room costs nothing on the Free plan.
import { DurableObject } from "cloudflare:workers";

const MAX_PEERS = 8;
const MAX_MSG = 4096;

async function sameKey(a, b) {
  const h = (s) => crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
  const [x, y] = await Promise.all([h(a), h(b)]);
  return crypto.subtle.timingSafeEqual(x, y);
}

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    if (url.pathname === "/") return new Response("YB Padel: fruit only.\n");
    const m = url.pathname.match(/^\/room\/([A-Z0-9]{4})$/);
    if (!m) return new Response("not found", { status: 404 });
    // fail closed: no secret configured means nobody gets in
    if (!env.GROUP_KEY || !(await sameKey(req.headers.get("x-yb-key") || "", env.GROUP_KEY)))
      return new Response("wrong group key", { status: 401 });
    if (req.headers.get("Upgrade") !== "websocket") return new Response("websocket only", { status: 426 });
    return env.ROOMS.get(env.ROOMS.idFromName(m[1])).fetch(req);
  },
};

export class Room extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  peers() {
    return this.ctx.getWebSockets().filter((w) => w.readyState === WebSocket.OPEN).map((ws) => ({ ws, ...ws.deserializeAttachment() }));
  }

  // Accept first, then refuse with a close code, so the game can read the reason.
  refuse(server, code, why) {
    server.accept();
    server.close(code, why);
  }

  async fetch(req) {
    const [client, server] = Object.values(new WebSocketPair());
    const res = new Response(null, { status: 101, webSocket: client });
    const hostKey = req.headers.get("x-yb-host");
    const all = this.peers();
    const host = all.find((p) => p.id === 0);
    let id = 0;
    if (hostKey) {
      if (host && host.key !== hostKey) return this.refuse(server, 4009, "room taken"), res;
      if (host) host.ws.close(4000, "replaced");
    } else {
      if (!host) return this.refuse(server, 4004, "no such room"), res;
      const used = new Set(all.map((p) => p.id));
      for (id = 1; used.has(id); id++);
      if (id >= MAX_PEERS) return this.refuse(server, 4008, "room full"), res;
    }
    this.ctx.acceptWebSocket(server);
    server.serializeAttachment({ id, key: hostKey });
    server.send(JSON.stringify({ t: "hi", id, peers: all.filter((p) => p.id !== id).map((p) => p.id) }));
    if (id !== 0) host.ws.send(JSON.stringify({ t: "join", id }));
    return res;
  }

  // Text = signalling {to, ...}; binary = relayed game packet, first byte is the destination (255 = everyone).
  webSocketMessage(ws, msg) {
    const { id: from } = ws.deserializeAttachment();
    if (typeof msg === "string") {
      if (msg.length > 20000) return;
      let d;
      try { d = JSON.parse(msg); } catch { return; }
      if (typeof d !== "object" || d === null) return;
      d.from = from;
      const p = this.peers().find((q) => q.id === d.to);
      if (p && (from === 0 || p.id === 0)) p.ws.send(JSON.stringify(d));
      return;
    }
    if (msg.byteLength < 2 || msg.byteLength > MAX_MSG) return;
    const b = new Uint8Array(msg);
    const to = b[0];
    b[0] = from;
    for (const p of this.peers()) {
      if (p.id === from || (from !== 0 && p.id !== 0)) continue; // clients only ever talk to the host
      if (to === 255 || to === p.id) p.ws.send(b);
    }
  }

  webSocketClose(ws, code) {
    const a = ws.deserializeAttachment();
    try { ws.close(code === 1005 || code === 1006 ? 1000 : code); } catch {}
    const rest = this.peers().filter((p) => p.ws !== ws);
    if (rest.some((p) => p.id === a.id)) return; // they already reconnected; this is only the old socket dying
    if (a.id === 0 && code === 1006) return; // the host's network broke: keep the room, the game gives up by itself if they stay away
    for (const p of rest) {
      if (a.id === 0) p.ws.close(4001, "host left");
      else if (p.id === 0) p.ws.send(JSON.stringify({ t: "leave", id: a.id }));
    }
  }

  webSocketError(ws) {
    this.webSocketClose(ws, 1006);
  }
}
