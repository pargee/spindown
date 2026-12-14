# Spindown

A clean, dark **life tracker for Magic: The Gathering** — built for the kitchen table and for playing across the room. Track life, commander damage, and poison for 2–8 players, with real-time online sessions so everyone's phone stays in sync.

SwiftUI, iOS 18+. Online multiplayer runs on [Supabase](https://supabase.com) (Realtime + Postgres) with Sign in with Apple and Google Sign-In.

## Features

- 2–8 players across 13 MTG formats (Commander, Standard, Two-Headed Giant, Brawl, Oathbreaker, Custom, and more)
- Life totals, commander damage grid (21 lethal), poison counters (10 lethal), Monarch & Initiative tracking
- **Online sessions** — host a lobby, share a 5-letter code, add proxy/placeholder seats, and sync live across devices (presence, seats, combat log & undo)
- Friends, game history you can revisit, 6 dark themes, and a winner screen

## Screenshots

<p align="center">
  <img src="docs/screenshots/01-login.png" width="240" alt="Spindown sign-in">
  &nbsp;&nbsp;
  <img src="docs/screenshots/03-lobby.png" width="240" alt="Session lobby">
  &nbsp;&nbsp;
  <img src="docs/screenshots/02-board.png" width="240" alt="Four-player Commander game board">
</p>

## Setup

Spindown needs your own backend — nothing is hardcoded to a shared server.

1. **Supabase:** create a new project and run [`supabase/schema.sql`](supabase/schema.sql) in the SQL Editor to create the tables, RPCs, and Row-Level Security policies.
   > **Note:** `schema.sql` starts with a reset block that drops existing Spindown tables/functions before creating them — run it on a fresh project or remove the drop block if migrating.
2. **Auth providers:**
   - **Google Sign-In:** create an iOS OAuth client ID and a Web OAuth client ID in Google Cloud, then enable the Google provider in **Supabase → Authentication → Providers** using your Web client ID.
   - **Sign in with Apple (optional):** enable the Apple provider in Supabase Auth and add the **Sign in with Apple** capability in Xcode under **Signing & Capabilities**.
3. **Secrets:** copy the template and fill in your values (this path is gitignored):
   ```bash
   cp Secrets.swift.example Spindown/Utils/Secrets.swift
   ```
   Also replace the two placeholder Google OAuth values in `Spindown/Resources/Info.plist` (`GIDClientID` and `CFBundleURLSchemes`) with your iOS client ID and reversed client ID.
4. **Build** (uses [XcodeGen](https://github.com/yonaskolb/XcodeGen) — `.xcodeproj` is generated, not committed):
   ```bash
   brew install xcodegen && xcodegen generate && open Spindown.xcodeproj
   ```
   Set your signing team (and a unique bundle identifier if installing to a physical device) in Xcode, then build. Requires iOS 18+.

## Trademark

*Magic: The Gathering* is a trademark of Wizards of the Coast LLC. Spindown is an **unofficial** fan-made life tracker, not affiliated with, endorsed by, or sponsored by Wizards of the Coast.

## Support

Like this project? [Toss me a tip over at Ko-fi](https://ko-fi.com/pargee) — any support is appreciated! ☕

## License

[AGPL-3.0](LICENSE) © 2026 Pargee. Free to use, modify, and self-host; derivative or hosted versions must also be open-sourced under the AGPL.
