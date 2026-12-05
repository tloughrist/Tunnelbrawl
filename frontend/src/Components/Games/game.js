import React, { createContext, useContext, useEffect, useState, useRef } from "react";
import swal from 'sweetalert';
import GameControls from '../GameControls/gamecontrols.js';
import PlayingField from '../Board/playingfield.js';
import TurnBanner from './turnbanner.js';
import PlaceAlert from './placealert.js';
import { DemoContext } from '../../App.js';
import { convert } from '../Helpers/converters.js';

export const GameContext = createContext();
export const BoardContext = createContext();
export const ColorContext = createContext();
export const BoardIdContext = createContext();
export const ActivePieceContext = createContext();

// The clan this screen is playing right now. In hot-seat the visitor controls
// several clans, so it's whichever of theirs is on turn; otherwise their only clan.
function myColor(game, myUserIds) {
  const mine = game.players.filter(({ user_id }) => myUserIds.includes(user_id));
  return (mine.find(({ color }) => color === game.turn) || mine[0])?.color;
}

export default function Game({ gamePkg, setGamePkg }) {

  const { demo } = useContext(DemoContext);
  const myUserIds = (demo?.users || []).map(({ id }) => id);
  const hotSeat = myUserIds.length > 1;
  const setterBundle = { setGamePkg, setActivePiece };
  const [activePiece, _setActivePiece] = useState();
  const [announced, setAnnounced] = useState(null);
  const activeRef = useRef(activePiece);

  const game = gamePkg.game;
  const board = convert(gamePkg.board, setterBundle);
  const color = myColor(game, myUserIds);
  const isHost = myUserIds.includes(game.host_id);

  function setActivePiece(data) {
    _setActivePiece(data);
    activeRef.current = data;
  };

  useEffect(() => {
    if (game.status === "complete") {
      const winner = game.players.find((player) => player.status === "winner");
      const mine = game.players.filter(({ user_id }) => myUserIds.includes(user_id));
      if (winner && myUserIds.includes(winner.user_id)) swal("Victory!", `${winner.username} (${winner.color}) wins!`);
      else if (winner) swal("Game Over", `${winner.username} (${winner.color}) wins!`);
      else if (mine.length && mine.every(({ status }) => status === "loser")) swal("Game Over", "Your king has fallen.");
    }
  }, [game.status]);

  // Announce each new turn that this screen should play (every turn, in hot-seat).
  useEffect(() => {
    const turnKey = `${game.round}-${game.turn}`;
    if (game.status !== "in progress" || game.turn !== color || announced === turnKey) return;
    setAnnounced(turnKey);
    const who = hotSeat ? `${game.turn[0].toUpperCase()}${game.turn.slice(1)} clan, it's your move.` : "It's your move.";
    const firstRound = "Each turn has two steps: move a piece on the board, then place reinforcements from your hand into the open squares of your tunnel mouth. The banner above the board tells you which step you're on.";
    // Against the computer the turn comes straight back, so after the first
    // round the banner is enough; a popup every round would just get in the way.
    const vsComputer = game.players.some(({ bot }) => bot);
    if (vsComputer && game.round > 1) return;
    swal(who, game.round === 1 ? firstRound : "");
  }, [game.round, game.turn, game.status, color]);

  return (
    <GameContext.Provider value={game}>
      <BoardContext.Provider value={board}>
        <ColorContext.Provider value={color}>
          <BoardIdContext.Provider value={gamePkg.board.id}>
            <ActivePieceContext.Provider value={activeRef.current}>
              <div>
                <GameControls isHost={isHost} setGamePkg={setGamePkg} />
                <TurnBanner />
                <PlaceAlert />
                <PlayingField setterBundle={setterBundle} />
              </div>
            </ActivePieceContext.Provider>
          </BoardIdContext.Provider>
        </ColorContext.Provider>
      </BoardContext.Provider>
    </GameContext.Provider>
  );
};
