import React, { useState, useEffect, useContext, useRef } from "react";
import { useNavigate } from "react-router-dom";
import { createConsumer } from "@rails/actioncable";
import Game from './game.js';
import { DemoContext } from '../../App.js';
import { API_BASE } from '../../config.js';

// The game page: subscribes to the demo's game over Action Cable and renders it.
export default function Games() {

  const { demo, refreshDemo, demoEnded } = useContext(DemoContext);
  const [gamePkg, setGamePkg] = useState(null);
  const navigate = useNavigate();
  const cableRef = useRef(null);
  const statusRef = useRef(null);
  const gameId = demo?.game_id;

  useEffect(() => {
    if (demo === null || (demo && !gameId)) navigate("/home");
  }, [demo, gameId, navigate]);

  useEffect(() => {
    if (!gameId) return;
    cableRef.current ||= createConsumer(`${API_BASE}/cable`);
    const sub = cableRef.current.subscriptions.create(
      { channel: 'GameChannel', id: gameId },
      {
        received: (data) => {
          if (data.game?.status === "cancelled") {
            demoEnded("A player left, so the game was ended. Start a new one any time.", "Game over");
            refreshDemo();
            return;
          }
          // The game just left "pending" (started): the invite link is gone now.
          if (statusRef.current === "pending" && data.game?.status !== "pending") refreshDemo();
          statusRef.current = data.game?.status;
          setGamePkg(data);
        },
        rejected: () => demoEnded(),
      }
    );
    return () => sub.unsubscribe();
  }, [gameId, refreshDemo, demoEnded]);

  useEffect(() => () => cableRef.current?.disconnect(), []);

  // If the board hasn't arrived after a while, say so rather than spin forever.
  const [slow, setSlow] = useState(false);
  useEffect(() => {
    if (gamePkg) return;
    const timer = setTimeout(() => setSlow(true), 8000);
    return () => clearTimeout(timer);
  }, [gamePkg]);

  if (!gamePkg) {
    return (
      <div className="text_block">
        {slow
          ? <p>The board isn't loading. <button onClick={() => window.location.reload()}>Try again</button> or <a href="/home">start over</a>.</p>
          : <p>Loading the board…</p>}
      </div>
    );
  }

  return <Game gamePkg={gamePkg} setGamePkg={setGamePkg} />;
};
