import React, { useContext } from "react";
import { useNavigate } from "react-router-dom";
import { DemoContext } from '../../App.js';

const STATUS = {
  "pending": "Waiting for players to join",
  "in progress": "In progress",
};

// "Your game" card at the top of the home page. Only rendered when this
// browser's demo has a game (a demo has at most one).
export default function ActiveGame() {

  const { demo, leaveDemo } = useContext(DemoContext);
  const navigate = useNavigate();
  const game = demo?.game;
  if (!game || !STATUS[game.status]) return null;

  const cap = (s) => s.charAt(0).toUpperCase() + s.slice(1);

  return (
    <div className="text_block active_game">
      <h2>Your game</h2>
      <p className="game_summary">
        <strong>{game.title}</strong> · {STATUS[game.status]}
        {game.status === "in progress" && <> · Round {game.round}, {cap(game.turn)} clan to play</>}
        {game.status === "pending" && <> · {game.players} of 4 clans so far</>}
      </p>
      <p className="game_summary">
        You play{" "}
        {game.colors.map((c, i) => (
          <span key={c}>{i > 0 && ", "}<span className={`clan_dot clan_dot--${c}`} aria-hidden="true" />{cap(c)}</span>
        ))}
      </p>
      <div className="demo_buttons">
        <button onClick={() => navigate("/games")}>Return to game</button>
        <button onClick={leaveDemo}>Leave demo</button>
      </div>
    </div>
  );
};
