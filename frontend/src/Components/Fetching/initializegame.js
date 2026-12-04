import { API_BASE } from '../../config.js';
import swal from 'sweetalert';

// Start (or restart) the game. Host only.
export default async function initialize(gameId) {
  const res = await fetch(`${API_BASE}/games/initialize/${gameId}`, {
    method: "PUT",
    credentials: "same-origin",
  });
  if (res.ok) {
    return await res.json();
  }
  const body = await res.json().catch(() => ({}));
  swal(body.errors || body.error || "Something went wrong starting the game.");
  return null;
};
