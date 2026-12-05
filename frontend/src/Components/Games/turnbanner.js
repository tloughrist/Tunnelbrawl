import React, { useContext } from "react";
import { GameContext, BoardContext, ColorContext } from './game.js';
import { campSpaces } from '../Helpers/checkers.js';

const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);

// Always says whose turn it is and what to do next: each turn is a move on the
// board, then placing reinforcements into the open squares of the tunnel mouth.
export default function TurnBanner() {

  const game = useContext(GameContext);
  const board = useContext(BoardContext);
  const color = useContext(ColorContext);

  if (game.status === "pending") return null;
  if (game.status === "complete") return <div className="turn_banner">Game over.</div>;

  const player = game.players.find((p) => p.color === game.turn);
  const who = `${cap(game.turn)} clan${player ? ` (${player.username})` : ""}`;
  const mine = game.turn === color;

  if (!mine && player?.bot) {
    const step = game.phase === "place" ? "placing reinforcements" : "making its move";
    return <div className={`turn_banner turn--${game.turn}`}>{cap(game.turn)} clan (computer) is {step}…</div>;
  }

  if (!mine) {
    return <div className={`turn_banner turn--${game.turn}`}>Waiting for {who} to play…</div>;
  }

  if (game.phase === "place") {
    const open = board.filter(({ loc, contents }) => campSpaces(game.turn).includes(loc) && contents.type === "empty").length;
    return (
      <div className={`turn_banner turn--${game.turn}`}>
        <b>{who}: place reinforcements.</b> Click one of the glowing pieces in your hand, then an open
        square in your tunnel mouth. {open > 0 ? `${open} open square${open === 1 ? "" : "s"} left; ` : ""}
        your turn ends when the tunnel mouth is full.
      </div>
    );
  }

  return (
    <div className={`turn_banner turn--${game.turn}`}>
      <b>{who}: make your move.</b> Click one of your pieces on the board, then a highlighted square.
    </div>
  );
};
