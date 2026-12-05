import React, { useContext, useEffect, useState } from "react";
import { GameContext, ColorContext } from './game.js';

const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);

// A notice that slides in each time this screen's clan reaches the "place" step,
// so nobody misses that the turn isn't over after moving.
export default function PlaceAlert() {

  const game = useContext(GameContext);
  const color = useContext(ColorContext);
  const placing = game.status === "in progress" && game.phase === "place" && game.turn === color;
  const key = `${game.round}-${game.turn}`;
  const [shownFor, setShownFor] = useState(null);
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    if (!placing || shownFor === key) return;
    setShownFor(key);
    setVisible(true);
    const timer = setTimeout(() => setVisible(false), 5000);
    return () => clearTimeout(timer);
  }, [placing, key]);

  useEffect(() => { if (!placing) setVisible(false); }, [placing]);

  if (!visible) return null;
  return (
    <div className={`place_alert turn--${game.turn}`} role="status" onClick={() => setVisible(false)}>
      <b>{cap(game.turn)} clan: place your reinforcements!</b>
      <span>Your turn isn't over yet. Move pieces from your glowing hand into the open squares of your tunnel mouth.</span>
    </div>
  );
};
