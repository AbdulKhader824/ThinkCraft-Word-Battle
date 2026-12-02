# PlayPals games

Every game, where it stands, and what's next. Update this file whenever a
game changes status. In the code, the hub's games are `GameCatalog.games`
and the ideas waiting are `GameCatalog.later`
(`lib/features/hub/game_catalog.dart`).

## On the hub

| # | Game | Players | Status |
| --- | --- | --- | --- |
| 1 | Word Battle | Every phone (or practice with bots) | ✅ Playable |
| 2 | Guess the Drawing | Every phone, 2-8 | ✅ Playable |
| 3 | The Impostor | Every phone, 3-8 | ✅ Playable |
| 4 | Most Likely To... | Every phone, 3-8 | ✅ Playable |
| 5 | Truth or Dare | One phone, 2-12 | ✅ Playable |
| 6 | Pass the Bomb | Every phone, 2-8 | ✅ Playable |
| 7 | Dumb Charades | One phone, 4-16 in 2 teams | ✅ Playable |

## Ideas for later (hidden from the hub)

Their names, taglines and card pictures are kept, so any of them can come
back. To start one, move it from `GameCatalog.later` into
`GameCatalog.games`, where it shows as Coming soon until it has a route.

| Game | Players | Idea |
| --- | --- | --- |
| Colour Rush | Every phone | Match colours and numbers; skip, reverse and draw. A placeholder name: never use UNO's name or look |
| Ludo | Every phone | Roll the dice and race tokens home |
| Two Truths, One Lie | Every phone | Three facts about you; spot the fake |
| Tap Tug-of-War | Every phone | Tap fast to pull the rope |
| Bluff It | Every phone | Write fake answers, find the real one |
| Complete the Lyrics | One phone | Sing the missing line |
| Turtle Elephant Goat | Every phone | Pass cards; three of a kind, tap first |
| Who Am I? | One phone | Phone on your head, ask questions to guess. Never use Heads Up's name or look |

## Plan

1. ~~Build Dumb Charades.~~ Done.
2. A week of testing every game, then fixes.
3. Prepare the Play Store release and run the 14-day closed test.
4. Pick the next ideas from the list above by what players ask for.
