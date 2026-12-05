import React, { useContext } from 'react';
import swal from 'sweetalert';
import { BoardContext, BoardIdContext, ActivePieceContext, GameContext, ColorContext } from '../Games/game.js';
import movepiece from '../Fetching/movepiece.js';
import showmove from '../Fetching/showmove.js';
import clearhighlights from '../Fetching/clearhighlights.js';

export default function Piece({type, src, alt, setterBundle}) {

  const board = useContext(BoardContext);
  const boardId = useContext(BoardIdContext);
  const activePiece = useContext(ActivePieceContext);
  const game = useContext(GameContext);
  const color = useContext(ColorContext);
  const setActivePiece = setterBundle.setActivePiece;
  const setGamePkg = setterBundle.setGamePkg;

  async function handleClick(e) {
    if (game.turn === color) {
      const spaceId = parseInt(e.target.parentElement.parentElement.id);
      const spaceItself = board.find(({loc}) => loc === spaceId);
      await clear();
      if (spaceItself.contents.highlight === "highlight--move" || spaceItself.contents.highlight === "highlight--capture") {
        const res = await movepiece(boardId, activePiece, spaceId);
        if (res.ok) {
          setGamePkg(await res.json());
        } else if (res.status === 406) {
          swal("Illegal move");
        } else if (res.status === 429) {
          swal("Easy there!", "Too many moves at once; wait a moment and try again.");
        }
        return;
      } else if (spaceItself.contents.color === color) {
        setActivePiece(parseInt(e.target.parentElement.parentElement.id))
        const res = await showmove(boardId, spaceId);
        if (!res.ok) {
          return;
        }
        setGamePkg(await res.json());
      } else {
        return;
      }
    } else {
      swal("Sorry, it's not your turn.");
    }
  };

  async function clear() {
    const res = await clearhighlights(boardId)
    if (!res.ok) {
      return;
    }
    setGamePkg(await res.json());
  };

  return (
    <div className={"piece"}>
      {
        type === "empty" ?
          <div className={type} onClick={(e) => handleClick(e)} />
        : <img className={type} src={src} alt={alt} onClick={(e) => handleClick(e)} />
      }
    </div>
  );
};