// node worker/test.mjs   Who hears what when a socket dies. Runs the real Room on fake sockets.
import assert from "node:assert";
import { readFileSync } from "node:fs";

const src = readFileSync(new URL("src/index.js", import.meta.url), "utf8")
  .replace(/^import .*cloudflare:workers.*$/m, "class DurableObject { constructor(ctx) { this.ctx = ctx; } }");
globalThis.WebSocketRequestResponsePair = class {};
const { Room } = await import("data:text/javascript," + encodeURIComponent(src));

const sock = (id) => ({ id, readyState: WebSocket.OPEN, got: [], send(m) { this.got.push(JSON.parse(m).t); }, close(c) { this.got.push(c); }, deserializeAttachment: () => ({ id }) });
function room(...ids) {
  const all = ids.map(sock);
  return [new Room({ setWebSocketAutoResponse() {}, getWebSockets: () => all }), ...all];
}
function dies(r, ws, code) {
  ws.readyState = WebSocket.CLOSED;
  r.webSocketClose(ws, code);
}

{ const [r, host, a, b] = room(0, 1, 2); dies(r, host, 1000); assert.deepEqual([a.got, b.got], [[4001], [4001]], "the host walks off: everyone is told"); }
{ const [r, host, a] = room(0, 1); dies(r, host, 1006); assert.deepEqual(a.got, [], "the host's network breaks: the room waits"); }
{ const [r, old, host, a] = room(0, 0, 1); dies(r, old, 1006); assert.deepEqual([host.got, a.got], [[], []], "the old socket of a host who is back changes nothing"); }
{ const [r, host, a, b] = room(0, 1, 2); dies(r, a, 1006); assert.deepEqual([host.got, b.got], [["leave"], []], "a guest goes: only the host is told"); }
{ const [r, host, old, a] = room(0, 1, 1); dies(r, old, 1006); assert.deepEqual([host.got, a.got], [[], []], "the old socket of a guest who is back changes nothing"); }
console.log("worker ok");
