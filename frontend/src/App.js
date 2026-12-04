import './App.css';
import React, { createContext, useState, useEffect, useCallback } from "react";
import { Route, Routes, Navigate, useNavigate } from "react-router-dom";
import swal from 'sweetalert';
import Banner from "./Components/Banner/banner.js";
import Games from "./Components/Games/games.js";
import Home from "./Components/Home/home.js";
import Join from "./Components/Games/join.js";
import { getDemo, endDemo, heartbeat, sendLeaving } from "./demo.js";

// The visitor's demo session: { id, users: [{id, username}], game_id, invite_token, expires_at }
// or null when there is none. undefined while it's still loading.
const DemoContext = createContext();
export { DemoContext };

const HEARTBEAT_MS = 2 * 60 * 1000;

function App() {

  const [demo, setDemo] = useState(undefined);
  const navigate = useNavigate();

  const refreshDemo = useCallback(async () => {
    const { ok, data } = await getDemo();
    setDemo(ok ? data : null);
    return ok ? data : null;
  }, []);

  const leaveDemo = useCallback(async () => {
    await endDemo();
    setDemo(null);
    navigate("/home");
  }, [navigate]);

  // The server ended the demo (idle, too old, or the game was cancelled).
  const demoEnded = useCallback((message, title = "Demo ended") => {
    setDemo(null);
    navigate("/home");
    swal(title, message || "Your demo has ended. Start a new one any time.");
  }, [navigate]);

  // Find out which demo this browser is in. Not on an invite link: the join
  // request answers that itself, and racing it would only cause confusion.
  useEffect(() => {
    if (window.location.pathname.startsWith("/join/")) return;
    refreshDemo();
  }, [refreshDemo]);

  // Keep the demo alive while the page is open and visible; tell the server when
  // the page goes away (closing the tab or navigating elsewhere ends the demo).
  useEffect(() => {
    if (!demo) return;
    const beat = async () => {
      if (document.visibilityState !== "visible") return;
      const { status } = await heartbeat();
      if (status === 401) demoEnded();
    };
    const interval = setInterval(beat, HEARTBEAT_MS);
    const onShow = (e) => { if (e.persisted) beat(); };   // restored from the back/forward cache
    window.addEventListener("pagehide", sendLeaving);
    window.addEventListener("pageshow", onShow);
    document.addEventListener("visibilitychange", beat);
    return () => {
      clearInterval(interval);
      window.removeEventListener("pagehide", sendLeaving);
      window.removeEventListener("pageshow", onShow);
      document.removeEventListener("visibilitychange", beat);
    };
  }, [demo, demoEnded]);

  const context = { demo, setDemo, refreshDemo, leaveDemo, demoEnded };

  return (
    <DemoContext.Provider value={context}>
      <div className="App">
        <Banner />
        <div id="content_panel">
          <Routes>
            <Route path="/games" element={<Games />} />
            <Route path="/join/:token" element={<Join />} />
            <Route path="/home" element={<Home />} />
            <Route path="/" element={<Navigate to="/home" />} />
            <Route path="*" element={<Navigate to="/home" />} />
          </Routes>
        </div>
      </div>
    </DemoContext.Provider>
  );
};

export default App;
