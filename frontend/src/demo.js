import { API_BASE } from './config.js';

// Talks to the demo-session endpoints (see the Rails DemosController).

async function send(method, path, body) {
  const res = await fetch(`${API_BASE}${path}`, {
    method,
    credentials: "same-origin",
    headers: body ? { "Content-Type": "application/json" } : {},
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json().catch(() => ({}));
  return { ok: res.ok, status: res.status, data };
}

export const getDemo = () => send("GET", "/demo");
export const startDemo = (mode, clans) => send("POST", "/demo", { mode, clans });
export const joinDemo = (token) => send("POST", "/demo/join", { token });
export const endDemo = () => send("DELETE", "/demo");
export const heartbeat = () => send("POST", "/demo/heartbeat");

// Fired as the page goes away. The server waits about a minute before ending the
// demo, so a reload (which also fires this) doesn't lose the game.
export function sendLeaving() {
  navigator.sendBeacon?.(`${API_BASE}/demo/leaving`);
}
