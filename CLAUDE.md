# PlayPals

A Flutter party-game app, "Play together. Anywhere." It opens on a game hub
with two tabs (Party Room and One Phone) holding 7 games, all playable: Word Battle ("Think fast.
Find unique words."), Guess the Drawing, The Impostor, Most Likely To...,
Truth or Dare, Pass the Bomb and Dumb Charades. Eight more ideas wait off
the hub in `GameCatalog.later`.
`docs/games.md` tracks every game's status; keep it up to date. The audience is ages 7-16, and it should also
be fun for adults. The full Word Battle briefs are in `docs/spec.md`.

The project folder and Dart package keep the old name
(`thinkcraft_word_battle`). The Android application id is
`com.thinkcraft.playpals`, changed before the Play Store; it can never
change once published.

## Working rules

- Work one phase at a time, and stop for approval at the end of each phase.
- Keep game rules free of Flutter imports: nothing in `lib/services/rules/`
  or `lib/models/` may import `package:flutter`.
- Run `flutter analyze` and `flutter test` before finishing, and fix every
  problem.
- Inspect existing files before overwriting them.
- Explain important Dart and Flutter concepts while building.
- Don't add unnecessary features, paid services, accounts or login.
- Don't push, publish or incur costs without permission.

## Stack

Flutter 3.47, Dart 3.13, Material 3, Riverpod 3 without code generation,
GoRouter 18 and flutter_svg. Fonts are bundled, not downloaded at runtime.

Online play (Phase 5): a small relay server in `server/`, ASP.NET Core on
.NET 10 (the current LTS) with plain WebSockets and no database. The game
still runs on the host's phone, as in nearby rooms; the relay only passes
messages between phones, grouped by room code, so the games' rules aren't
written twice. A server that owns the rules is only worth it if the app
goes public. The protocol and limits are in `server/README.md`; run
`dotnet test` in `server/`. The .NET 10 SDK on this PC is in
`%LOCALAPPDATA%\Microsoft\dotnet10` (the `dotnet` on PATH is .NET 8).

## Folder structure

```text
lib/
  main.dart
  app/                app.dart, router.dart
  core/
    theme/            colours, typography, spacing, theme
    widgets/          shared components such as GameButton and GameCard
    constants/        app text, asset paths and limits
  features/
    hub/              game hub and `GameCatalog`, the list of games
    home/  lobby/  gameplay/  validation/  results/  settings/
    drawing/          Guess the Drawing's screens and drawing canvas
    impostor/         The Impostor's screens
    most_likely/      Most Likely To...'s screens
    truth_or_dare/    Truth or Dare's screens (one phone)
    pass_the_bomb/    Pass the Bomb's screens
    dumb_charades/    Dumb Charades' screens (one phone)
  models/             plain immutable data classes
  services/
    rules/            pure Dart rules and scoring
    nearby/           Wi-Fi and hotspot rooms: host, guest, finding rooms
    drawing/          Guess the Drawing: engine, host, guest, messages
    impostor/         The Impostor: engine, host, guest, messages
    most_likely/      Most Likely To...: engine, host, guest, messages
    pass_the_bomb/    Pass the Bomb: engine, host, guest, messages
    online/           online rooms through the relay (RelayServer, RelayGuestLink)
assets/
  fonts/  images/
server/               the online relay (ASP.NET Core), with its tests
```

Screens must depend on a `GameService` interface from Phase 2, so
multiplayer logic never goes inside widgets. `AppGameService` is the one the
app uses, and hands each room to the right place:

- Practice rooms, and nearby rooms this phone hosts, run in
  `LocalGameService`, which holds the rules, timers and bots. It handles
  several real players: the `...For(playerId)` methods act for guests, and
  `roomFor(playerId)` gives each player their own ballot and votes.
- A hosted nearby room also runs a `NearbyHost`, a small WebSocket server
  (port 47530) on the host's phone, and announces itself with UDP broadcasts
  (port 47531) while in the lobby.
- Joining a friend's room uses `NearbyClientService`, which talks to the
  host's phone and reconnects by itself if the Wi-Fi drops briefly.

Rooms travel between phones as JSON through `RoomCodec`, with timers sent as
time left, because phone clocks differ. The real network code is in
`nearby_io.dart`, picked by a conditional export so the web build still
compiles; tests use `MemoryServer`, `FakeRoomFinder` and `FakeRoomBeacon`
instead of sockets. Online play (Phase 5) swaps the Wi-Fi connection for
one through the relay, behind the same `NearbyServer` and `NearbyLink`:
`RelayServer` on the host's phone (it reconnects with the room's key if its
own connection drops, and completes `lost` if it can't) and
`relayConnector` for guests, both in `lib/services/online/relay.dart`. The
games' hosts and clients don't change. `OnlineRooms`
(`onlineRoomsProvider`) opens a room with a fresh code (another if it's
taken) and makes guests' connectors; each game's App service takes it as
`online`, and the engines accept the relay's `code`. Tests use `MemoryRelay`
(`test/memory_relay.dart`); `relay_live_test.dart` runs against a real
relay when `RELAY_URL` is set. A Dart WebSocket's `done` waits for this
side to close too, so `IoRelaySocket` treats the end of its messages as
the end of the connection. The free relay host (Render) shuts the server
down after 15 minutes without a new web request, and WebSocket messages
don't count, so while a phone hosts an online room, `RelayServer` sends
the relay a plain `GET /` every 2 minutes (`wakeRelay`) to keep it awake.

## Design system

Use the tokens in `lib/core/theme/` and shared widgets in `lib/core/widgets/`.
Never hard-code colours or spacing on a screen.

| Token | Value |
| --- | --- |
| Brand | Navy `#1B2A5B`, mint `#3DDC97` |
| Accents | Sky `#4FB8F0`, sunshine `#FFD23F`, coral `#FF8A80`, lavender `#B79CED`, peach `#FFB26B` |
| Voting | Valid `#15803D`, Invalid `#C62828`, with white text and icons |
| Text | Navy on every pastel colour |
| Fonts | Fredoka for headings, Nunito for body text |
| Spacing | 4, 8, 12, 16, 24, 32 |
| Corners | 16 for small items, 24 for cards, fully rounded for buttons |
| Tap targets | At least 56dp, with 64dp for main buttons |
| Motion | 150-400ms, reduced when the phone asks for it |

Playful style: screens sit on a sky background with clouds, a sun and a star (top left; the bottom-right one sat on text, so it was removed)
(`GameBackground`). Headers use `RainbowTitle`, with each letter a candy
colour and a navy outline, drawn as chunky 3D toy letters by `Title3D`: a
raised side in a darker shade, a glossy shine and a soft shadow. The
PlayPals name and each game's name on the hub use `Title3D` too. Cards are cream paper (`GameCard`, optionally with
a folded corner and a sticker). Number and letter choices use `CandyTile`,
which shows white numbers with a navy outline and a crown on the chosen one.
Sticker art is in `assets/images/stickers/`. Each category has an illustrated
3D picture, wide 3:2, with its own thick rounded frame drawn in, a plain
soft background and the subjects large and centred (`CategoryPicture`,
from `assets/images/categories/`, shown whole),
used on Create Room, the Lobby, answer cards, voting and How to Play. The
blob characters are used for player avatars. To replace the pictures, run
`py -3 tool/import_category_pictures.py "<folder of PNGs>"` with files named
like `Animal.png` and `Person name.png`, which resizes them to 900x600 WebP
and makes the white left outside the frame see-through (picture makers
draw a fake checkerboard when asked for transparency, so ask for plain
white corners instead); a category whose picture isn't in the folder keeps
its own.

Motion: screen parts arrive one by one through `Entrance` (give each an
`index`). Outlined letters use `OutlinedText`, a single stroke pass, never
stacks of shadows, which were slow. Wrap anything that animates forever in a
`RepaintBoundary`. The splash screen preloads the category pictures and SVGs.

Game hub: `GameCatalog.games` lists the hub's games (and `GameCatalog.later` the ideas off it) with their name, tagline,
devices and card picture (3:4, `assets/images/games/<id>.webp`). A game
becomes playable by giving it a `route`. The header has a small picture of the pals, "PlayPals" (`Title3D`)
with the tagline, and a rounded-square settings button. Below it, two
tabs along the bottom (`HubTab`; Back from One Phone returns to Party
Room). Party Room (`PartyRoomTab`, `GameCatalog.partyGames`, every phone):
a card with the pals, "One room for all your games" and Create Room, a
"Have a room code?" box with Join, and a Practice Word Battle with bots
link (no game tiles: games are picked inside the room). One Phone
(`OnePhoneTab`, `GameCatalog.onePhoneGames`): the pass-around games as a
grid. Grids (here and the Party Room's Pick a Game) are
`GameGrid`: two 3:4 tiles to a row, the picture in a navy frame with the
name on a cream band, in plain bold navy (rainbow letters are kept for the
PlayPals logo). A One Phone tile opens the game's start screen; the party
games have none, nor their own Create, Join or lobby screens (removed in
phase 6 of `docs/party-room-plan.md`). Each One Phone game's start screen is a `GameStartScreen`: the name fixed at the top,
the buttons pinned at the bottom (How to Play last), and between them the
game's card picture, which grows to fill the room, its tagline and quick
fact chips (`GameFact`, such as "3-8 players"). Every titled `GameScreen`
keeps its title row at the top, and a `bottom` (such as Create Room) stays
pinned below the scrolling part. Every game's How to Play is a `RulesScreen`
(`lib/core/widgets/rules_screen.dart`): the game as numbered picture steps
joined by arrows, each a few words (`RuleStep`), a points chart
(`RuleScore`), and the full rules in words folded under Full rules
(`RuleDetail`), because most players never read sentences. To replace the pictures, run
`py -3 tool/import_game_pictures.py "<folder of PNGs>"`; files are named like
`01_word_battle.png`, and the number is dropped.

The bundled fonts are variable fonts, so a weight must be set through
`AppText` (which sets `fontVariations`). Setting only `fontWeight` won't
reliably change how heavy the text looks.

Logo: the pals, three glossy characters (purple with a crown, red
laughing, blue in sunglasses), from a picture made with Gemini. It is the
app icon (on a yellow sunburst, `tool/icon_background.dart`) and the
Android launch splash, both without the confetti. The in-app splash shows
them with their confetti, bobbing gently, above "PlayPals" (`Title3D`, with
a star sticker) and the tagline, and a "Loading party games..." pill whose
bar fills as the pictures load; it goes to the hub once they have and at
least 1.5 seconds have passed, or after 3 seconds at the latest. To replace
the picture, run `py -3 tool/import_pals_picture.py "<pals.png>"` (a square
PNG on plain white), then the three icon and splash commands below. The old
tile-pals logo (`assets/images/logo.svg`) is no longer shown; the Play
icon (`docs/store/icon_512.png`, the app icon at 512) and feature graphic
show the pals, rendered by `tool/store_screenshots_test.dart`.

Characters: Tilo is the mascot, a round mint letter tile with a face.
Players are 8 glossy blob characters, original SVG in `assets/images/pals/`
(`AppAssets.characters`, each on a light shade of its colour from
`AppColors.avatarTints`): King Pip (purple, crown), Cool Blu (blue,
sunglasses), Sunny Coral (laughing), Starry Mint (cheering, a star on
top), Zesty Lemon (winking), Berry Pop (starry-eyed), Peachy Puff (tongue
out) and Splash (teal, amazed). Their order never changes, because a
player's character travels between phones as its position. They replaced
the animal characters, after a settings design with blobs; Settings shows
the chosen one's name in a pill.

## Game decisions

These settle conflicts and gaps in the briefs.

| Situation | Decision |
| --- | --- |
| Style conflict | The kid-friendly brief wins; navy keeps it from looking too young |
| Shared valid answer | Each player gets 10 divided by the number sharing it |
| Score storage | Whole hundredths, so 3.33 is stored as 333 |
| Everyone gave the same answer | Automatically valid and shared, with no validator points |
| 2-player game | The only voter decides, with no +1 or -1 |
| Tied vote | Disputed: 0 answer points and 0 validator points |
| No votes | An answer that went to the vote but got no votes (everyone skipped it or ran out of time) counts as correct, with full points (or the shared split), and no vote points for anyone. Results say "No votes, so it counts" |
| Wrong starting letter | Warn while typing, then mark invalid without a vote |
| Matching answers | Ignore capitals and extra spaces only |
| Timer runs out | Lock what was typed; blank fields count as empty |
| Skipped vote | Abstains and scores 0 |
| Letter picker | Host first, then rotating; used letters are greyed out. Only the picker sees the letter tiles; everyone else sees the picker's avatar, "<name> is choosing the letter..." and a mystery tile flicking through the letters still in play (a "?" with reduced motion) |
| Next Round | Next round in the same room, with running totals. Every round must be played, so results before the final round have no Return Home: everyone presses Next Round, and faces show who is ready or waiting. The round starts once all are ready, or after 60 seconds (`GameRules.nextRoundWait`) with only the ready players; the rest leave the room and go home. With fewer than 2 left, the room closes. A host who leaves hands over to the first player still there. Bots press it in 1-4 seconds |
| Return Home | Only after the final round (or Leave Game from the back button); clears the room and scores, and goes back to the hub |
| Room types | Friends play in a Party Room, nearby (same Wi-Fi or the host's hotspot) or online (anywhere, through the relay, joined by typing the code). Practice Word Battle (1 human and 1-7 bots) is the Party Room tab's link to the Practice screen (`CreateRoomScreen`, `AppRoutes.createRoom`), titled Practice, with Start Practice |
| Online rooms | Party Rooms, and every game in them. They work like nearby rooms (the host's phone runs the game, guests reconnect, the screen stays on) but aren't announced and have no address: the lobby shows the code with Share code (the phone's share sheet, `shareTextProvider`), for everyone. While an online room opens, "Connecting to the online server... can take up to a minute" shows, because the free server sleeps. If the host's connection is lost for good, the room closes and a snack bar says why (`roomNoticeProvider`). The relay address is `relayAddress` in `online_rooms.dart`, changed with `--dart-define=RELAY_URL=...` (`ws://10.0.2.2:8080` reaches a relay on this PC from the emulator) |
| Simulation | Practice is 1 human and 1-7 bots, with some deliberately wrong bot answers. Nearby rooms only have bots if the host turns on "Fill empty seats with bots" |
| Joining | Only with a Party Room's code (see Party Room). Each game's service still has `joinRoom`, which the Party Room uses behind the scenes. Refusals (full, started, wrong code, not found) explain themselves in a dialog |
| Room size | Practice asks "How many players?" (2-8): you plus bots. A Party Room's size is asked on its Create Room, and a game in it is sized to the room. The Word Battle service still supports `Room.fillWithBots` (bots take the seats nobody took), but no screen offers it since phase 6 |
| Nearby rooms | Only the lobby can be joined. A guest who drops out of the lobby leaves it; one who drops mid-game is marked away, the game doesn't wait for them, and they rejoin as the same player if they come back. A phone gets 6 seconds to answer each connection check (about 12 seconds to be marked away), so slow or battery-saving phones aren't dropped; an old connection noticed dying after the player is back doesn't mark them away. A guest's vote shows at once and is resent every 2 seconds, and after a reconnect, until the host has it. A guest picker gets 30 seconds, then a letter is picked for them. When the host leaves, the room closes for everyone. The screen stays on during a nearby room (wakelock_plus), because a sleeping host phone would pause the game |
| Host ready status | The host is always ready, and starts once everyone else is |
| Bot speed | Bots take 25-80 seconds, or 1-5 seconds once the player locks in |
| Blank answers | Locking in early with blanks asks for confirmation first |
| Answer screen | One category per step, with a progress row of category pictures (tap to jump), Next and Previous, and Lock In on the last step; the keyboard's Next key also moves on; after locking in, all answers show together |
| Hidden answers | `Round.answers` stays empty until results; voters only receive `BallotItem`s, which carry no authors |
| Voting words | Players see Correct and Incorrect (not Valid and Invalid), and results show "Votes" points; code names stay `valid` and `invalid` |
| Voting screen | One answer at a time, so each takes one choice; players can skip; each card ignores taps for 350ms to catch double taps |
| Lone voters | Validator points need at least 2 votes cast on an answer, in any game size |
| Answer check | Word Battle's settings ask "How are answers checked?" (`GameSettings.answerCheck`): Smart check (default: answers in the word list are correct at once, the rest are voted on), Players vote (every answer is voted on) or Auto only (no voting: listed answers are correct, the rest wrong). Answers the list settles earn no vote points, and results mark them "In the word list" or "Not in the word list". Only the host's phone checks. Until the list has loaded, or if it fails to load, answers are voted on. Rooms from an older app version, which don't say, are voted on |
| Word list | Built-in, offline and free: `assets/words/<category>.txt`, made by `tool/build_word_list.py` from Wikidata (public domain, so no credits screen), with films, brands and foods about alcohol, tobacco, gambling, weapons or adult content left out, and rude words blocked. Wikidata files some everyday things where the queries miss them (a dog is a kind of wolf), so hand-written core lists in `tool/core_words/` add the answers children type most. Big queries are split in 10 by item id, because the free service stops at 60 seconds; a part that still fails is skipped and filled in by running the script again. Famous people (actors, singers, sports stars, comedians, presenters and more, with a lower bar for Indian stars) are in Celebrity and also in Person Name by full name; any other full name counts in Person Name when each of its 2-3 parts is a known first or family name ("Priya Sharma"). The bots' word bank is always included. It loads in the background the first time a room opens. Matching (`WordCheck` in `lib/services/rules/word_check.dart`) ignores capitals, spaces, accents, punctuation, "the" at the start and plurals, treats & as "and", and matches British and American spellings (colour, centre). Typos don't match |
| Voting time | One timer for the whole ballot: 5 seconds per answer (`GameRules.voteTimePerCard`), sized for the biggest ballot, with no per-card timer. Answers not voted on in time are skipped. Voting ends early once every player still here has finished, and bots vote then. The waiting screen shows the faces of players still voting |
| Bot votes | Bots judge against the word bank and trust unknown words 75% of the time, at every bot level |
| Bot level | Practice asks "How smart are the bots?": Easy, Medium (default) or Hard (`GameSettings.botLevel`, `BotStyle` in `bot_player.dart`). Easy uses only the everyday word bank and leaves 25% blank; Medium leaves 10% blank and gives a short word from the big word list a quarter of the time; Hard leaves 3% blank, is deliberately wrong half as often, and mostly gives rare word list answers (up to 22 letters, written in Title Case), which are often unique. Until the word list has loaded, every level uses the word bank. Only the level's own answers change, never how bots vote. The lobby shows "Bots: Medium". Rooms from an older app version are Medium |
| Stars | One for each unique valid answer worth the full 10 points |
| Tied leaderboard | Shared rank with the next rank skipped, so 1, 2, 2, 4 |
| Play Again as a guest | New Game after the final round is host-only; guests see it greyed out and can Return Home |
| Every letter used | The used letters reset after 26 rounds |
| Saved profile | Name and character are kept with shared_preferences; Create and Join fill in the name and save any change |
| Large text | System text size is supported up to 1.6x (`ThinkCraftApp.maxTextScale`); letter tiles ignore it |
| Confetti | Only when the local player is in first place, and never with reduced motion |
| Orientation | Portrait only, set in the Android manifest and in `main.dart` |
| Categories | 15: Animal, Bird, Place, Person Name, Celebrity, Movie, Cartoon, Food, Vegetable, Flower, Thing, Vehicle, Sport, Game and Brand, in that order everywhere. Settings start with four picked (`Category.startingPicks`: Animal, Bird, Place, Person Name); the standard game, used when a room doesn't say (such as a practice bot host's), is the classic six (`Category.defaults`: Animal, Place, Person Name, Movie, Food, Brand); the rest are picked on Create Room, two to a row. Names travel between phones, so they never change. With more than 7 in a room, the answer screen's step row scrolls and follows the current step. Related categories (Animal and Bird, Person Name and Celebrity, Movie and Cartoon, Food and Vegetable, Sport and Game, Brand and Vehicle) are never used for a bot's deliberately wrong answer. The bots' words for the newer nine are in `lib/services/word_bank_more.dart`; a few letters have none (a vegetable with X), and a bot leaves those blank |
| Room settings | The host picks 1, 3, 5 or 10 rounds (default 3), a 30, 60 or 90 second timer (default 90) and any of the categories (at least 1, default Animal, Bird, Place and Person Name) on Practice or in the Party Room's settings for Word Battle; `GameSettings` validates them |
| Sound effects | Original tones made by `tool/generate_sounds.py`; on by default with a switch in Settings; they mix with other audio instead of pausing it; votes and Lock In play their own sound instead of the button pop |
| Background music | Original looping tunes made by `tool/generate_music.py` (OGG, in `assets/music/`): one for the hub and menus, and one for each game with its own feel (Word Battle quick, Guess the Drawing dreamy, The Impostor sneaky, Most Likely To... a game show, Truth or Dare drums, Pass the Bomb hurried ticking, Dumb Charades a bouncy mime show with festival drum fills). Rewriting a file gives it a new random OGG stream number, so restore tunes that didn't change rather than committing them. A game's tune starts with its lobby (Truth or Dare and Dumb Charades: their play screen) and lasts to its results; everywhere else, including a game's start, Create and Join screens, has the menu tune. Quiet (35% volume) and mixed with other audio, paused while the app is in the background. A Music switch in Settings (on by default, `PlayerProfile.musicOn`) works straight away. `BackgroundMusic` in `app.dart` picks the tune with `musicForRoute`; tests use `FakeMusicPlayer` |
| Shorter timers | Bot answer times scale with the timer, and the ring turns yellow at a third and red at a ninth of the time left |
| Joined rooms | Guests play by the host's settings; the practice bot host uses the standard 3 rounds and all categories |
| Between rounds | Results shows Next Round, or New Game after the final round; New Game keeps players and settings but clears scores and letters |
| Final round | The banner names the game winner, and confetti only plays for winning the whole game |
| Player name | 2-12 letters, numbers or spaces |
| Room code | 6 characters from A-Z and 2-9, without I, O, 0 or 1 |
| App name | PlayPals; Word Battle is one game inside it |
| Rooms | One room for every game where each player has a phone: the Party Room. The host picks game after game inside it |
| One-phone games | Truth or Dare, Dumb Charades, Complete the Lyrics and Who Am I? share one phone and skip rooms |
| Trademarked games | Our UNO-style game is Colour Rush (a placeholder name) and Heads Up is Who Am I?; never use UNO or Heads Up names or looks |

## Guess the Drawing

Its own code, beside Word Battle's rather than inside it:
`DrawingRoom` and `Sketch` in `lib/models/`, `DrawingRules` and
`rude_words.dart` in `lib/services/rules/`, `DrawingWords` (about 370
kid-safe words in Easy, Medium and Hard), and `lib/services/drawing/`:
`DrawingEngine` runs the game on the host's phone, `DrawingHost` and
`DrawingClient` carry it between phones over the shared `NearbyLink` and
`NearbyServer`, and `AppDrawingService` (`drawingServiceProvider`) is what
the screens use. Messages carry `'game': 'guess_the_drawing'`, so a Word
Battle phone and a drawing phone turn each other away. Room announcements
carry the game too. Strokes are points from 0 to 1000 on a square
canvas, so they land in the same place on every phone; the drawer's phone
shows them at once and sends them in batches every 40ms (`InkBatcher`).

| Situation | Decision |
| --- | --- |
| Rooms | Friends nearby or online. No practice and no bots: bots can't draw or see a drawing. 2-8 players (the room's size), and the host can start with 2 once everyone is ready |
| Room settings | Rounds 1, 2, 3 or 5 (default 2; each round everyone draws once), draw time 60, 80 or 100 seconds (default 80), words Easy (default), Medium, Hard or Mixed |
| Turn order | The host first, then in joining order. Players who are away when their turn comes are skipped |
| Choosing | The drawer alone sees 3 unused words and has 15 seconds; then one is picked for them. Others see "Sam is choosing a word..." |
| Drawing | 8 colours, 3 pen sizes, eraser, Undo and Clear. Guessers see the drawing live and the word as blanks, with one letter shown at half time and another with a quarter left (one hint for 3 letters, none for shorter) |
| Guesses | Match ignoring capitals, spaces and plurals. A wrong guess shows in everyone's feed; a right one shows "Riya got it!" without the word; one letter off (4+ letters) shows "so close!" only to that player. Rude guesses are never shown. 30 characters at most |
| Turn end | When every guesser here has it, or time runs out. Then 6 seconds showing the word and the turn's points |
| Points | Guessers by order: 10, 8, 6, 5, 4, then 3; the first also gets a star. The drawer gets 3 for each player who guessed, plus 2 if everyone did. A drawer who leaves or drops mid-turn ends the turn and nobody scores |
| Between rounds | Leaderboard with Next Round, like Word Battle: starts when everyone here is ready, or after 60 seconds with those who are; the rest leave. Fewer than 2 left closes the room |
| Final round | Winner banner, confetti for the winner, New Game (host only, same players and settings) and Return Home |
| Leaving | A guest who drops is marked away and can rejoin; one who leaves on purpose is gone. The host leaving closes the room |

## The Impostor

Built like Guess the Drawing, beside it: `ImpostorRoom` in `lib/models/`,
`ImpostorRules` in `lib/services/rules/`, `ImpostorWords` (about 300
kid-safe words in 7 topics) and `lib/services/impostor/`: `ImpostorEngine`
runs the game on the host's phone, `ImpostorHost` and `ImpostorClient`
carry it between phones, and `AppImpostorService`
(`impostorServiceProvider`) is what the screens use. Messages and room
announcements carry `'game': 'the_impostor'`. The host's phone keeps the
whole room; `roomFor(playerId)` hides the word from the Impostor, the
Impostor from everyone else until the reveal, and other players' votes
until the reveal.

| Situation | Decision |
| --- | --- |
| Rooms | Friends nearby or online. Online players need a voice call to say clues, which the Party Room's settings for The Impostor say in an online room (`VoiceCallNote`; typed clues may come later). No practice and no bots: bots can't talk. 3-8 players; the host can start with 3 once everyone is ready |
| Room settings | Rounds 3, 5 or 8 (default 5), 15, 20 or 30 seconds per clue (default 20), 1 or 2 clue turns each (default 2), and topics: Animals, Food, Places, Things, Jobs, Sports, Movies and cartoons (at least 1, default all) |
| Round | Secret word (10s) → clues → talk it over (30s, the host can tap Vote now) → secret vote (20s) → reveal (8s) → the Impostor's guess (15s) → results with Next Round |
| Secret word | Shown only while the card is held down, so nobody can peek. Normal players see the word and topic; the Impostor sees "You are the Impostor!" and the topic. A smaller card lets players check again during clues and talking |
| Clues | Said out loud. Everyone in a random order, never starting with the Impostor, once or twice round. The speaker taps Done, or the timer moves on. Away players are skipped |
| Vote | Tap a face, then Lock vote; no voting for yourself, and a vote can't be changed. Faces show who has voted, never for whom. Ends when everyone here has voted or time is up |
| Caught | Most votes on the Impostor catches them. A tie, or no votes, means not caught |
| Guess | Always, caught or not: the Impostor picks the word from 6 of the same topic. Running out of time counts as wrong. Everyone else sees the choices but can't tap them |
| Points | Voting for the Impostor: 3. Everyone but the Impostor gets 1 more if they're caught. The Impostor: 2 for each player who voted for someone else (players who didn't vote don't count), 3 if not caught, and 3 for the right word, caught or not |
| Picking the Impostor | Random, with the same chance for everyone every round (`ImpostorRules.pickImpostor`), so the same player can be picked twice running. Lowering past Impostors' chances made picks go round almost in turn, which players could predict |
| Words | Never repeat in a room until a topic runs out. Kept free of anything `soundsRude` catches, even inside a word (so no "grapes" or "peacock") |
| Impostor leaves | If the Impostor leaves or drops mid-round, the round ends: "The Impostor left!", nobody scores, and results show Next Round |
| Between rounds | Like the other games: Next Round starts when everyone here is ready, or after 60 seconds with those who are; the rest leave. Fewer than 3 left closes the room, as does the host leaving |
| Final round | Winner banner, confetti for the winner, Best Detective (most right votes) and Master of Disguise (most points as the Impostor), New Game (host only) and Return Home |

## Most Likely To...

Built like The Impostor, beside it: `MostLikelyRoom` in `lib/models/`,
`MostLikelyRules` in `lib/services/rules/` and `MostLikelyQuestions`
(about 200 questions in 4 topics), and `lib/services/most_likely/`:
`MostLikelyEngine` runs the game on the host's phone, `MostLikelyHost` and
`MostLikelyClient` carry it between phones, and `AppMostLikelyService`
(`mostLikelyServiceProvider`) is what the screens use. Each question
finishes "Who is most likely to ...?". Messages and room announcements
carry `'game': 'most_likely_to'`. `roomFor(playerId)` gives each player
only their own vote, and only their own points until the leaderboard.

| Situation | Decision |
| --- | --- |
| Rooms | Friends nearby or online. No practice and no bots. 3-8 players; the host can start with 3 once everyone is ready |
| Room settings | 10, 15 or 20 questions (default 10), and topics: Silly, Future, Adventure, Everyday (at least 1, default all) |
| Question | Vote (20s): tap a face and lock it in; voting for yourself is allowed, and a vote can't be changed. Faces show who has voted, never for whom. Ends when everyone here has voted or time is up. Then the reveal (8s): each player's vote count and a crown on the most likely |
| Votes stay secret | Nobody ever sees who voted for whom, only the counts, so friends don't fall out. Each player sees only their own points until the leaderboard, because points would give votes away |
| Points | Mind-reader: 1 point for voting for the player who got the most votes. On a tie, voting for any of the tied players scores, and they all get the title. No votes, no points |
| Rounds | Every 5 questions a leaderboard with Next Round, like the other games: starts when everyone here is ready, or after 60 seconds with those who are; the rest leave. Fewer than 3 left closes the room, as does the host leaving |
| Final results | Winner banner (most points; ties share), confetti for the winner, each player's titles (the questions they were most likely for), New Game (host only) and Return Home |
| Questions | Funny or nice to be picked for, never mean: nothing about looks, bodies, being clever, money worries or crushes, and kept free of anything `soundsRude` catches. They never repeat in a room until a topic runs out |

## Party Room

One room for every game where everyone plays on their own phone, built
like Pass the Bomb's networking: `PartyRoom` in `lib/models/`, and
`lib/services/party/`: `PartyEngine` keeps the room on the host's phone,
`PartyHost` and `PartyClient` carry it between phones, and
`AppPartyService` (`partyServiceProvider`) is what the screens use
(`lib/features/party/`). Messages, room announcements and the relay's room
label carry `'game': 'party'`; the relay only checks that a guest's label
matches the room's, so games picked inside the room need no relay change.

| Situation | Decision |
| --- | --- |
| Create | The Party Room tab's Create Room asks the name, Friends nearby or Friends online, and the room size (2-8). No practice |
| Join | Only the code, typed on the Party Room tab: a party room announced nearby with that code (listened for 3 seconds), otherwise the online room with it. With no saved name, a dialog asks for one |
| Lobby | The code with Share code (nearby too, since the code works everywhere), the host's address for a nearby room, "2 of 4 players" and the faces. Back asks first; the host leaving closes the room for everyone |
| Dropping out | A guest who drops keeps their seat, shown greyed out as Away, and comes back as the same player when their phone reconnects (unlike a single game's lobby) |
| Older apps | A phone that comes for one game, such as an older app, is told the code is for a Party Room and to update |
| Picking a game | Once a friend is here, the host taps Pick a Game: the party games as a grid, with games the room is too small for greyed out ("Needs 3 players"), then that game's own settings only (who plays is the room), on plain number tiles, and Play This Game. Friends see "Sam is picking a game..." while the host is on the grid. The lobby then shows the game's card (picture, name, settings in a few words; Change for the host). Settings travel as the game's own JSON (`PartyGames`, `lib/services/rules/party_games.dart`), checked on the host |
| Ready and Start | Once a game is picked, friends tap I'm Ready (or Not Ready) and the faces show Ready badges; picking another game clears everyone's Ready. The host's Start turns on when enough players are here for that game and every friend here is ready; away friends don't hold it up |
| Playing a game | Start moves everyone here into the game. The game runs on the host's phone as always, but travels inside the room's own connection as a channel (`party_channel.dart`: game messages wrapped as `'t': 'g'`, `'gx'` hangs up), so the game hosts and clients don't change, nearby or online, and the relay needs nothing new. Each game's App service implements `PartyGame` (`hostInParty`, `joinInParty`): the game takes the room's code, isn't announced, skips its own lobby, and starts by itself once every phone has joined, or after 15 seconds (`partyStartWithin`) with those who did; with too few, it closes. The room shows "Starting Pass the Bomb..." meanwhile. `PartyRoom.playingIds` is who plays and `match` counts games, so a phone joins each game once |
| After a game | The final results show Back to Room instead of New Game and Return Home. The host's ends the game for everyone; everyone is back in the room with the same game picked, and friends get ready again. A friend who goes back early (or leaves mid-game) leaves the game, not the room, and sees "Pass the Bomb is on. You can play the next game!". Leaving mid-game says where you go: the host's ends it for everyone. The host leaving the room ends the game too. A friend whose connection drops mid-game rejoins the game through the room once it reconnects |
| Room ending | A friend whose room ends without leaving it is told why in a snack bar: "Sam closed the room.", a lost connection (join again with the code), or the 2-hour limit. A friend who joins while a game is on waits in the room ("Pass the Bomb is on. You can play the next game!") |
| 2-hour limit | The relay keeps an online room 2 hours (`onlineRoomAge`). `PartyRoom.closesAt` (sent as time left) says when; the lobby warns in the last 15 minutes (`ClosingSoonNote`), and when it closes everyone hears "Online rooms last 2 hours..." (`onlineRoomExpired`). Nearby rooms have no limit |
| Too few players | A picked game the room is too small for tells the host "The Impostor needs 3 players. Wait for a friend, or pick another game." and friends "Waiting for 1 more..." |

## Truth or Dare

One phone passed around the group, so no rooms or networking:
`TodGame` in `lib/models/truth_or_dare_game.dart`, `TruthOrDareRules` in
`lib/services/rules/` (every move returns a new game), the cards in
`TruthOrDareCards` (`lib/services/truth_or_dare_cards.dart`) and
`truthOrDareProvider` (`lib/services/truth_or_dare_providers.dart`), which
holds the game; `truthOrDareRandomProvider` can be seeded.

| Situation | Decision |
| --- | --- |
| Players | 2-12 names typed on the players screen (the saved name is filled in); no duplicates, ignoring capitals. Each gets a character face, different where there are enough |
| Settings | 3, 5 or 10 rounds (default 5) and cards: Kids (default, silly and gentle), Teens (cheekier, still clean) or Mix |
| Turns | A spinner lights the faces and lands on the player (instant with reduced motion). Everyone still in has one turn a round, in a random order, never the same player twice in a row |
| Card | The player picks Truth or Dare and plays the card they get: no swapping, so the only way out is Skip. Cards don't repeat until a deck runs out |
| Done or Skip | Done: 1 point (a truth or a dare). Skip: a life lost. Everyone has 3 lives (hearts); after 3 skips a player is out, keeps their points and gets no more turns. Fewer than 2 players still in ends the game |
| End | After the last round, or End game (asks first). Winner by points (ties share), Bravest (most dares), Most Honest (most truths), confetti when someone scored, Play Again (same players and settings) and Return Home |
| Cards | 60 in each of Kids truths, Kids dares, Teens truths and Teens dares. Dares happen in the room: nothing dangerous, nothing to eat or drink, nothing that costs money, nothing posted online, nothing done to people outside the game. Truths never ask about crushes, bodies, looks or money |

## Pass the Bomb

Built like Most Likely To..., beside it: `BombRoom` in `lib/models/`,
`BombRules` and `BombPuzzles` in `lib/services/rules/`, and
`lib/services/pass_the_bomb/`: `BombEngine` runs the game on the host's
phone, `BombHost` and `BombClient` carry it between phones, and
`AppBombService` (`bombServiceProvider`) is what the screens use. Messages
and room announcements carry `'game': 'pass_the_bomb'`. When the bomb goes
off is only in the engine (`fuseEnd`), never in any room sent out, the
host's included; `roomFor(playerId)` gives the puzzle only to the holder.

| Situation | Decision |
| --- | --- |
| Rooms | Friends nearby or online. No practice and no bots. 2-8 players; the host can start with 2 once everyone is ready |
| Room settings | Lives 1, 2 or 3 (default 2) and puzzles Easy (default: counting, small sums, patterns, odd one out), Medium (bigger sums, times tables, patterns going down, opposites) or Hard (big sums, harder tables, dividing, doubling and growing patterns) |
| A bomb | Lit with a random player still in (and here). The fuse is a hidden random 20-40 seconds; nobody's phone knows it. Everyone hears ticking, faster for the last 5 seconds (`hurry`) |
| Puzzles | Only the holder sees theirs: a prompt and 4 answers to tap. Right: the bomb passes to a random player still in, not straight back to whoever passed it (unless there's nobody else), never to a player who is out, and to away players only if nobody else is here. Wrong: a new puzzle, and answers are locked for 2 seconds (checked on the host). Answers to an old puzzle are ignored. Exactly one answer is right: odd-one-out groups and opposite pairs never share a word |
| Boom | The holder loses a life; with none left they're out (they watch: "You're out. Cheer them on!"). 5 seconds showing who it caught, then the next bomb, until one player is left |
| Away and leaving | A holder who drops or leaves passes the bomb on, no point. A guest who drops can rejoin. Fewer than 2 players in the room closes it, as does the host leaving; fewer than 2 still in ends the game |
| Results | The last one standing wins (players still in when a game ends early share 1st); then the order out, last out highest. Each player's passes, and the Quickest thinker (most puzzles solved, ties share). Confetti for the winner, New Game (host only) and Return Home. No rounds or Next Round |
| Sound and music | A cartoon "poof" (`GameSound.boom`) when it goes off, a ding for solving, a boop for a wrong answer, and its own hurried tune |

## Dumb Charades

One phone passed between two teams, like Truth or Dare: `CharadesGame` in
`lib/models/charades_game.dart`, `CharadesRules` in `lib/services/rules/`
(every move returns a new game), the movies in `CharadesMovies`
(`lib/services/charades_movies.dart`) and `charadesProvider`
(`lib/services/charades_providers.dart`); `charadesRandomProvider` can be
seeded. The screen stays on while a game is open, because nobody touches
the phone while the actor acts.

| Situation | Decision |
| --- | --- |
| Players | 4-16 names on the teams screen (the saved name is filled in), split into Team Mango 🥭 and Team Coconut 🥥, at least 2 in each. New names join the smaller team; tap a name to move them; Shuffle teams splits everyone evenly at random |
| Settings | 2, 3 or 5 rounds (default 3; each round both teams act once), 60, 90 or 120 seconds to act (default 90), and movies: Mix (default), Old favourites (before 2008) or New hits (2008 on) |
| Turns | The first team is random and goes first every round. In a team, whoever has acted least goes next, so everyone acts in turn |
| A turn | Hand over ("Pass the phone to Riya", movie hidden) → the actor looks: the movie and its word count, with up to 2 swaps for a movie they don't know; the clock hasn't started → Start acting!: the clock runs, the movie is hidden (hold the card to see it again), ticking for the last 10 seconds → Got it!, Give up or time's up → the movie and the points |
| Points | Got it! in the first third of the time: 3, the second third: 2, the last: 1. Give up or time's up: 0. Points go to the team and count for the actor |
| Movies | About 190 Malayalam titles in English letters, well-known and family-friendly: no titles or films about crime, violence, horror, drinking or grown-up themes, kept free of anything `soundsRude` catches. They don't repeat until an era runs out |
| End | After the last turn, or End game (asks first; a turn being acted doesn't count). The team with the most points wins (ties share; nobody if no points), Best Actor (most points won while acting, ties share), each team's players with turns and points, confetti for a winner, Play Again (same teams and settings) and Return Home |

## Phase status

- [x] Phase 1: foundation (approved)
- [x] Phase 2: lobby and answers (approved)
- [x] Phase 3: voting and scoring (approved)
- [x] Phase 4: polish and APK (approved)
- Phase 5 needs separate approval.

## Commands

```powershell
flutter analyze
flutter test
flutter run -d chrome
flutter emulators --launch Medium_Phone_API_35
flutter run
flutter build apk --debug
flutter build apk --release
```

Tests load the real Fredoka and Nunito fonts in `test/flutter_test_config.dart`,
so layout tests measure text as a phone draws it. Keep that file.

To rebuild the word lists (for example after changing a query or the
blocklist), run `py -3 tool/build_word_list.py`. Downloads are kept in
`build/word_sources/`; add `--refresh` to download them again.

To change a sound effect, edit `tool/generate_sounds.py`, then run
`py -3 tool/generate_sounds.py`. To change a tune, edit `TUNES` in
`tool/generate_music.py`, then run `py -3 tool/generate_music.py` (it needs
`py -3 -m pip install soundfile`; numpy and scipy are already here). Screens play sounds through `playSound`
in `lib/services/sound_service.dart`, which respects the Settings switch. Every audioplayers player is made
with `quietPlayer`, which switches off position tracking: by default each
player asks Android for its position on every frame, and quick sounds never
report finishing, so the app slowed down the longer it was played. Sound
effects use a fixed set of 3 players per sound, reused in turn, instead of
audioplayers' `AudioPool`, which made a new player for every play.

To change the app icon or splash, run `tool/import_pals_picture.py` (see
Logo above), then:

```powershell
flutter test tool/render_brand_assets_test.dart
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Release builds are signed with the Play Store upload key when
`android/key.properties` exists (git ignores it; it points to the key in
`D:\MyPersonalProjects\PlayPals-signing\`, kept outside the project and
never committed). Without it they fall back to the debug key. For the
Play Store, build the bundle with `flutter build appbundle --release`
(`build/app/outputs/bundle/release/app-release.aab`), and raise the
build number after `+` in `pubspec.yaml` for every upload.

Store listing text and the form answers are in `docs/store-listing.md`,
and the privacy policy in `docs/privacy-policy.md`, published from the
separate public repo `playpals-privacy` (`D:\MyPersonalProjects\playpals-privacy`,
GitHub Pages: https://abdulkhader824.github.io/playpals-privacy/), so copy
any change there as `index.md` and push it; keep both true when
the app changes what it stores or sends. The store images are in
`docs/store/`, rendered from the real screens by
`flutter test tool/store_screenshots_test.dart` (no emulator needed).

`Medium_Phone_API_35` is the default emulator, because the Pixel 9 one uses
about 7.5 GB of RAM. Start it on the graphics card with a cold boot.
Software graphics (`-gpu swiftshader_indirect`) also works, but every
animation lags. A black screen comes from loading a snapshot saved in a
different graphics mode, which `-no-snapshot-load` avoids:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" emu kill
& "$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe" -avd Medium_Phone_API_35 -gpu host -no-snapshot-load -no-boot-anim
```

If adb then lists the emulator as `unauthorized`, run `adb kill-server`.
