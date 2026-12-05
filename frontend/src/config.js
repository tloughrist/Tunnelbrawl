// The API lives on the same origin under /api (proxied to Rails), so cookies stay
// first-party and no CORS is needed.
export const API_BASE = import.meta.env.VITE_API_URL || "/api";
