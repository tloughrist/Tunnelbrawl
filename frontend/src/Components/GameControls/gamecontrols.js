import React, { useContext, useState } from "react";
import swal from 'sweetalert';
import { DemoContext } from '../../App.js';
import { GameContext } from '../Games/game.js';
import initialize from '../Fetching/initializegame.js';

// Buttons above the board: invite link and Start (host, before play), Restart
// (host, during play), and Leave demo (everyone).
export default function GameControls({ isHost, setGamePkg }) {

  const { demo, leaveDemo } = useContext(DemoContext);
  const game = useContext(GameContext);
  const [copied, setCopied] = useState(false);
  const inviteUrl = demo?.invite_token ? `${window.location.origin}/join/${demo.invite_token}` : null;

  async function handleStart() {
    const pkg = await initialize(game.id);
    if (pkg) setGamePkg(pkg);
  }

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(inviteUrl);
      setCopied(true);
    } catch {
      swal("Copy this link", inviteUrl);
    }
  }

  function handleLeave() {
    swal({
      title: "Leave the demo?",
      text: "This ends the game for everyone in it and deletes it.",
      buttons: ["Stay", "Leave"],
    }).then((leave) => { if (leave) leaveDemo(); });
  }

  return (
    <div className="game_controls">
      {isHost && game.status === "pending" && inviteUrl &&
        <div className="invite">
          <p>Send this link to up to three friends. Start when everyone's in ({game.players.length} of 4 so far).</p>
          <input readOnly value={inviteUrl} onFocus={(e) => e.target.select()} aria-label="Invite link" />
          <button onClick={handleCopy}>{copied ? "Copied!" : "Copy link"}</button>
        </div>
      }
      {isHost && game.status === "pending" &&
        <button onClick={handleStart} disabled={game.players.length < 2}>Start Game</button>
      }
      {isHost && game.status === "in progress" &&
        <button onClick={handleStart}>Restart Game</button>
      }
      {!isHost && game.status === "pending" &&
        <p>Waiting for {game.host} to start the game…</p>
      }
      <button onClick={handleLeave}>Leave demo</button>
    </div>
  );
};
