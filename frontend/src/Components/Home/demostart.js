import React, { useContext, useState } from "react";
import { useNavigate } from "react-router-dom";
import swal from 'sweetalert';
import { DemoContext } from '../../App.js';
import { startDemo } from '../../demo.js';

// "Try the demo" panel: the only way into the game. No accounts.
export default function DemoStart() {

  const { demo, setDemo, leaveDemo } = useContext(DemoContext);
  const [busy, setBusy] = useState(false);
  const navigate = useNavigate();

  async function start(mode, clans) {
    setBusy(true);
    const { ok, data } = await startDemo(mode, clans);
    setBusy(false);
    if (!ok) {
      swal("Couldn't start the demo", data.error || "Please try again in a few minutes.");
      return;
    }
    setDemo(data);
    navigate("/games");
  }

  if (demo?.game_id) {
    return (
      <div className="text_block demo_start">
        <h2>Your demo is running</h2>
        <div className="demo_buttons">
          <button onClick={() => navigate("/games")}>Back to your game</button>
          <button onClick={leaveDemo}>Leave demo</button>
        </div>
      </div>
    );
  }

  return (
    <div className="text_block demo_start">
      <h2>Try the demo</h2>
      <p>No account needed. Pick a game:</p>
      <div className="demo_option">
        <h3>Hot-seat</h3>
        <p>Command every clan yourself, taking turns on one screen.</p>
        <div className="demo_buttons">
          {[2, 3, 4].map((clans) => (
            <button key={clans} disabled={busy} onClick={() => start("hotseat", clans)}>{clans} clans</button>
          ))}
        </div>
      </div>
      <div className="demo_option">
        <h3>Brawl with a friend</h3>
        <p>Get a link to send to up to three friends, then start the game once they've joined. Moves appear live on every screen.</p>
        <div className="demo_buttons">
          <button disabled={busy} onClick={() => start("invite")}>Create an invite link</button>
        </div>
      </div>
      <p className="demo_note">Demos end when you leave the page or after 20 idle minutes (2 hours at most), and everything about them is deleted.</p>
    </div>
  );
};
