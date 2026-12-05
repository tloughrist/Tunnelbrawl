<p align="center">
  <img src="frontend/public/logo.png" alt="Tunnel Brawl" width="420" />
</p>

<h1 align="center">Tunnel Brawl</h1>

<p align="center"><a href="https://github.com/tloughrist/Tunnelbrawl/actions/workflows/ci.yml"><img src="https://github.com/tloughrist/Tunnelbrawl/actions/workflows/ci.yml/badge.svg?branch=main" alt="CI status" /></a></p>

<p align="center">
  A real-time, 2–4 player chess variant fought deep in the mines.<br/>
  Rival clans of dwarves brawl for contested tunnels — every move syncs live over WebSockets.
</p>

> **Status: work in progress.** A 2023 project, rebuilt in 2026 to run as a self-hosted public demo. **[Play the live demo at tunnelbrawl.timloughrist.com](https://tunnelbrawl.timloughrist.com)**. No account needed.

![A four-clan game of Tunnel Brawl](docs/screenshot.png)

---

## Try it

The demo needs no account. On the home page, pick:

- **Hot-seat**: command 2, 3 or 4 clans yourself, taking turns on one screen.
- **Brawl with a friend**: get an invite link for up to three friends; start once they've joined, and every move appears live on all screens.

A demo ends when you leave the page (after a short grace period, so a reload is safe), after 20 idle minutes, or after 2 hours at most, and everything it created is deleted.

Prefer video? [Watch a walkthrough of the original 2023 version](https://youtu.be/3sZGFw-KpPc), or [run it locally](#running-locally).

## About

Deep underground, rival clans of dwarves expand their tunnels in search of gems and precious metals. When their tunnels collide, the whole clan mobilizes — and an all-out melee ensues: a **Tunnel Brawl**.

The game was originally designed by **Mark Alan Osterhaus** and published as *Bosworth* in the U.S. and *Waterloo* in Europe. This online adaptation cleaves as close to the original rules as possible and is played **synchronously** — two to four players share one board and see each other's moves in real time.

Each player commands a clan of eight pawns, two rooks, two knights, two bishops, a queen, and a king. You start with four pawns at your tunnel mouth and reinforcements in reserve. **The game ends when only one king remains.**

## Tech stack

| Layer | Technology |
|------|------------|
| Frontend | React 18 + React Router, built with **Vite**; `@rails/actioncable` client |
| Backend | **Ruby on Rails 8** (Ruby 3.4), API-only |
| Real-time | Action Cable over WebSockets, backed by **Solid Cable** (PostgreSQL — no Redis) |
| Background jobs | **Solid Queue** (PostgreSQL), run in-process with Puma |
| Database | PostgreSQL 17 |
| Access | Throwaway **demo sessions** in an encrypted, `HttpOnly`, `SameSite=Lax` cookie (no accounts or passwords) |
| Deploy (production) | Self-hosted: Docker Compose (Rails API + Postgres) behind **Caddy** (TLS, SPA, `/api` reverse proxy) |

### Architecture

```
                    Caddy (one origin: tunnelbrawl.timloughrist.com)
React SPA  ──/api (REST, cookie session)──►  Rails 8 API  ──►  PostgreSQL
    ▲                                            │
    └──────── /api/cable (Action Cable) ─────────┘   (live board updates via Solid Cable)
```

The SPA and the API share one origin, so the session cookie stays first-party and no CORS is needed. In development, Vite's dev server proxies `/api` to Rails the same way.

This is a monorepo:

```
tunnelbrawl/
├── backend/    # Rails 8 API — game engine, demo sessions, Action Cable channel, Solid Queue jobs
├── frontend/   # Vite + React SPA — board UI, real-time client
└── infra/      # the earlier AWS CDK deployment (ECS/CloudFront); no longer used
```

## Demo mode and security

The public demo is designed to be safe to leave open on the internet:

- **No accounts.** A visitor gets a `DemoSession` that owns 1–4 generated players (one per clan they control). Names and game titles are generated, so there is no free-text input to abuse.
- **Everything is temporary.** Leaving the page sends a beacon; if the visitor doesn't return within a minute, the session ends. A Solid Queue job also ends sessions idle for 20 minutes or older than 2 hours. Ending a session deletes its players and game, and tells anyone else in that game.
- **Hard limits in the database**, not just in Rails: at most 15 demo sessions at once, 4 players per session, 1 game per host and 4 players per game, enforced by `CHECK` constraints and unique "slot" indexes. Rails rate limits cover demo creation, beacons and board writes.
- **Authorization on every action.** Moves and highlights require that it's one of your clans' turn; only the host can start a game; the WebSocket only accepts a live demo session and only streams a game to its own players.
- **Isolated deployment.** The containers run as non-root with read-only filesystems, and the host firewall blocks them from opening any connection to the home network or the internet.

## Running locally

### Prerequisites
- **Ruby 3.4.x** (a `.ruby-version` is pinned; [rbenv](https://github.com/rbenv/rbenv) recommended)
- **PostgreSQL** 14+
- **Node 20+** (see `frontend/.nvmrc`)

### Backend (`backend/`)
```bash
cd backend
bundle install
bin/rails db:create db:migrate
bin/rails server -p 3000
```
Point Rails at your database with the standard `DATABASE_URL`, or `PGHOST`/`PGPORT` (the dev config defaults to port **5433** — override `PGPORT=5432` if your Postgres uses the default). Solid Queue runs inside Puma when `SOLID_QUEUE_IN_PUMA=true` (used in production). Run the tests with `bin/rails test`.

### Frontend (`frontend/`)
```bash
cd frontend
npm install
npm run dev          # serves on http://localhost:4000
```
The SPA calls the API at `/api`, which Vite proxies to `http://localhost:3000` (see `vite.config.js`).

Then open **http://localhost:4000** and start a demo. To try multiplayer locally, create an invite link and open it in a private window.

## How to play

- **Start a demo** from the home page: hot-seat, or an invite link for friends. An invite game starts when its host clicks **Start Game**.
- Each turn has two steps: **move** a piece on the board, then **place** reinforcements from your hand into the open squares of your tunnel mouth. The banner above the board always shows whose turn it is and which step you're on.
- **Leave demo** ends your demo (and the game, for everyone in it) at any time.

<details>
<summary><strong>Full rules — setup, pieces, and special rules</strong></summary>

### Setup

**Two players** — Red and Blue start opposite each other at the eastern and western tunnel mouths. North and south are blocked.

**Three players** — Red (west), Green (north), and Blue (east). The southern tunnel mouth is blocked.

**Four players** — Red, Green, Blue, and Yellow, with Yellow occupying the southern tunnel mouth.

### Moving and capturing

**Pawns** — the backbone of the clan (eight per clan, four start at your tunnel mouth). Move forward or sideways, but never backward (toward your tunnel mouth). One square at a time, except the first move, which may be up to two squares (and can't jump a piece). Capture diagonally — including diagonally *behind* — replacing the enemy piece. No en passant and no promotion.

**Rooks** — the bruisers. Move any number of squares forward, backward, or sideways (not diagonally); can't jump pieces. Capture by moving onto an enemy piece. No castling.

**Knights** — high-mobility. Move in an "L" (two steps then one perpendicular), ignoring pieces in between; can't land on a friendly piece. Capture by landing on an enemy piece.

**Bishops** — slip through the stone. Move diagonally any number of squares, forward or backward; can't jump pieces. Capture by moving onto an enemy piece.

**Queens** — the warrior-queen. Move any number of squares in any direction; can't jump pieces. Capture by moving onto an enemy piece.

**Kings** — slow but mighty. Move one square in any direction. Capture by moving onto an enemy piece, and may even capture one of their *own* pieces (e.g. to escape check). **If a king is captured, that clan's pieces are removed from the board and that player is out.**

### Special rules

**Tunnel collapse** — if a player has no reserves left, their tunnel mouth collapses: empty squares are blocked with rubble, and occupied squares are blocked as soon as they empty. The same happens if a player's king is captured.

**Queen defection** — when you capture a king, the losing clan's queen defects to *your* clan (even if she'd already been captured). A new queen appears in an open square of your tunnel mouth — as soon as one is available if it's currently full or collapsed.

**Locking** — if a player has no legal move, they forfeit the move phase of their turn. If their tunnel mouth is completely occupied, they forfeit the placement phase.

</details>

## Modernization notes

This project began in early 2023 as a Flatiron School capstone (originally two repos: a Rails 7 / Ruby 3.0 API and a Create React App frontend). It has since been brought up to date:

- **Rails 7.0 → 8.0** and **Ruby 3.0 → 3.4**.
- **Dropped Redis and Sidekiq** in favor of Rails 8's Postgres-backed **Solid Cable** (Action Cable) and **Solid Queue** (Active Job) — one fewer service to run.
- **Create React App → Vite**, with the API host centralized into an environment variable.
- **Consolidated two repos into one monorepo.**
- A pass over the game engine and API hardened move validation (server-side turn enforcement), closed mass-assignment holes, added real-time broadcasts on join/leave, and fixed a batch of latent gameplay bugs.
- **Demo mode (December 2026):** accounts, the public lobby and profiles were replaced by throwaway demo sessions (hot-seat and invite links), the WebSocket gained authentication, a board-attribute injection in the move-highlighting endpoint was closed, and the app moved from AWS to a self-hosted, same-origin deployment. The UI gained a turn banner, a placement alert and a responsive layout for phones.

## Roadmap

- A computer opponent ("Play the dwarves"): a rules-based bot built on the game engine's legal-move generator.
- Optional in-character commentary from a self-hosted LLM, kept outside the game logic so the rules engine stays authoritative.
- Spectating a game in progress.

## Credits

- Original game design: **Mark Alan Osterhaus** (*Bosworth* / *Waterloo*).
- Artwork by **Kat Morrow**.
- With thanks to the instructors at the [Flatiron School](https://flatironschool.com/) and to everyone who's played board games with me over the years.

## Contact

Questions or suggestions? Email **tim.loughrist@gmail.com**. Forks and experiments welcome.
