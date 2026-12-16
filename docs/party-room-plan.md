# Party Room plan

One room for all the games where everyone plays on their own phone. Friends
create or join a room with a code; inside, the host picks a game from a
grid, and after each game everyone comes back to the room to pick the next
one. Public rooms (strangers) are a later phase, not in this plan.

The hub has two tabs: **Party Room** (every phone, in a room) and **One
Phone** (pass one phone around, no room).

## How it works inside

```
Today:  Phone ── connection ── Game host (Bomb, Impostor...)
Party:  Phone ── connection ── PARTY HOST ── hands the players to ──► Game host
                                    ▲                                   │
                                    └──────── back after Game Over ◄────┘
```

The party host owns the connection, the code and the player list. When a
game starts it hands the players to that game's existing host, as if they
had just joined; the game rules and engines don't change. It works the
same nearby and online, and the relay needs no change: it only forwards
messages by room code and never checks which game they're for.

The relay does check one thing: a guest's room label (`game` in the join
address) must match the one the host opened the room with. A Party Room is
opened as `party` and every guest joins as `party`, whichever game is being
played inside it, so this still needs no relay change.

Branches: `party-room` from `ui-redesign`; each phase on a side branch,
merged into `party-room` after testing. Everything reaches master as one
update (build 6).

## Phases

- [x] **1. The look** (no room logic). Tabs Party Room and One Phone; the
  Party Room front card, Create Room, the code box and Join (both say
  "coming soon"), Practice Word Battle with bots, and the game grid. The
  grid's tiles open each game's start screen as before.
- [x] **2. The room.** Create Room asks Friends nearby or Friends online
  and the room size (2-8). `lib/services/party/`: party host and client,
  messages marked `'game': 'party'` with their own version 1 (a phone
  that comes for one game, such as an older app, is told to update). Join with only the code, nearby and online. Party lobby:
  big code, Copy and Share, faces with Host and Ready badges, empty seats,
  Leave. Tests: join, full, wrong code, leave, drop and rejoin, host leaves.
- [x] **3. Pick a game.** The host taps Pick a game: the grid, then that
  game's settings only. Games that need more players are greyed out
  ("Needs 3 players"). Guests see "Riya is picking a game...", then the
  game and its settings. Ready and Start. Built: settings travel as each
  game's own JSON (`PartyGames` in `lib/services/rules/party_games.dart`),
  so phase 4 hands them straight to the game; Start shows "comes next"
  until then.
- [x] **4. Playing the games**, one at a time: Pass the Bomb, Most Likely
  To..., The Impostor, Guess the Drawing, then Word Battle. Start moves
  everyone into the game; Game Over gets Back to room. Built: each game
  travels inside the room's own connection as a channel
  (`lib/services/party/party_channel.dart`); every game's App service
  implements `PartyGame` (`hostInParty`, `joinInParty`), and starts by
  itself once every phone has joined (or after 15 seconds with those who
  did), skipping its own lobby.
- [x] **5. Edge cases and polish.** Joining mid-game waits in the lobby;
  drops and rejoins; the host leaving closes the room; too few players
  after a game; the relay's 2-hour room limit; music; large text and small
  phones. Built: friends are told why the room ended ("Sam closed the
  room.", a lost connection, or the 2-hour limit); an online room carries
  `closesAt` and the lobby warns in its last 15 minutes; a game the room
  is too small for says to wait or pick another. Joining mid-game, drops,
  the host leaving and music already worked from phase 4 and are tested.
  The game grid on the Party Room tab stays until phase 6.
- [x] **6. Clean-up and release.** Remove each game's own Create and Join
  and the per-game Join Room screen; docs, How to Play, store screenshots
  and listing; version 1.0.0+6 and the App Bundle. Done so far: the Party
  Room tab's game grid, the party games' start, Create, Join and lobby
  screens are gone (a game's lobby phase goes to the Party Room); Word
  Battle's Create screen is Practice only; each game's party settings
  link to its How to Play, whose words now say to meet in a Party Room.
  The store listing has a Party Room paragraph, the store screenshots add
  the Party Room and Pick a Game (7 in all), and the version is 1.0.0+6.
  Uploading the bundle to Play is left to the developer.

## Decisions

| Question | Decision |
| --- | --- |
| Room code | 6 characters, as today |
| Practice with bots | A link in the Party Room tab (Word Battle with bots) |
| Bots in party rooms | Only Word Battle, with "Fill empty seats with bots" |
| Scores | Each game has its own results; no party total for now |
| Old per-game Create and Join | Removed in phase 6, with the Party Room tab's game grid |
| One Phone tab | Truth or Dare and Dumb Charades now; more later |
