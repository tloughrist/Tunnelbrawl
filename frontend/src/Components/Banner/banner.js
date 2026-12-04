import React, { useContext } from "react";
import NavMenu from "./navmenu.js";
import { DemoContext } from '../../App';

function Banner() {

  const { demo } = useContext(DemoContext);
  const links = [{ to: "/home", label: "Home" }];
  if (demo?.game_id) links.push({ to: "/games", label: "Your Game" });

  return (
    <div id="banner_container">
      <div id="banner_img_container">
        <img id="banner_img" src="/logo.png" alt="TunnelBrawl" />
      </div>
      <div id="banner_navbar">
        <NavMenu links={links} />
      </div>
    </div>
  );
};

export default Banner;
