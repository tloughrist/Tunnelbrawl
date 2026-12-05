import React, { useContext } from "react";
import Hand from './hand.js';
import Board from './board.js';
import Status from './status.js';
import { GameContext, ColorContext } from '../Games/game.js';

export default function PlayingField() {

  const game = useContext(GameContext);
  const color = useContext(ColorContext);
  // Make the hand glow while this screen's clan has reinforcements to place.
  const placing = game.status === "in progress" && game.phase === "place" && game.turn === color;

  return (
      <div id="playing_field">
        <div className={placing ? "hand_div hand--placing" : "hand_div"}>
          <Hand />
        </div>
        <div className="board_div">
          <Board />
        </div>
        <div className="status_div">
          <Status />
        </div>
      </div>
  );
};