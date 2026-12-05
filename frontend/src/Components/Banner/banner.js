import React from "react";
import { Link } from "react-router-dom";

// The logo bar. The logo is the link home; the home page shows your game, if any.
function Banner() {
  return (
    <div id="banner_container">
      <div id="banner_img_container">
        <Link id="banner_home" to="/home" aria-label="Tunnel Brawl home">
          <img id="banner_img" src="/logo.png" alt="Tunnel Brawl" />
        </Link>
      </div>
    </div>
  );
};

export default Banner;
