import React, { useContext, useEffect, useRef } from "react";
import { useNavigate, useParams } from "react-router-dom";
import swal from 'sweetalert';
import { DemoContext } from '../../App.js';
import { joinDemo } from '../../demo.js';

// Landing page for an invite link: /join/<token>
export default function Join() {

  const { token } = useParams();
  const { setDemo } = useContext(DemoContext);
  const navigate = useNavigate();
  const tried = useRef(false);

  useEffect(() => {
    if (tried.current) return;   // React StrictMode runs effects twice in development
    tried.current = true;
    (async () => {
      const { ok, data } = await joinDemo(token);
      if (ok) {
        setDemo(data);
        navigate("/games", { replace: true });
      } else {
        navigate("/home", { replace: true });
        swal("Couldn't join", data.error || "That invite has expired or the game is full.");
      }
    })();
  }, [token, setDemo, navigate]);

  return <div className="text_block"><p>Joining the brawl…</p></div>;
};
