# Kill Tony: The Game

Your name comes out of the bucket. You've got sixty seconds, then Tony wants
to know where you live.

## [▶ Play in your browser](https://dempking.github.io/Kill_Tony_Game/)

It works on phones and computers. Progress saves in your browser. On a phone, use
"Add to Home Screen" to play it full screen.

A fan-made parody. All jokes, guests and dialogue are fictional, and the
show, its hosts and the venue have not approved or endorsed it.

## How it plays

**The minute.** Pick a joke from your hand and the setup plays out. Then
comes the pause: the spotlight closes on you, and the longer you wait before
the punchline, the bigger the laugh, until the room breaks. As the laugh falls,
tag the joke or roll into the next one. Your score is the laughter itself,
added up over sixty seconds. The kitten means time. The bear means leave.

**The interview.** Four questions. Read whether they're fishing, teasing or
swinging, and spend your nerve on the right answer. Admit something true and
it becomes a joke you can tell next week.

**The season.** Ten Mondays. In between, write, hit open mics, work, buy gear
or see what happens. Joke book, golden ticket, regular, arena.

| | Phone | Keyboard |
|---|---|---|
| Pick a joke | Tap a card | 1, 2, 3 |
| Punchline, tag, end the set | Tap the big button | Space |
| Work the crowd | Tap the green bubble | R |
| Pause | Gear | Esc |

Settings has relaxed timing (no interview timer) and a less-motion mode.

## Develop

Plain TypeScript and Canvas, built with Vite. Nothing but fonts ships from npm,
and every drawing and sound is made in code.

```
npm install
npm run dev      # play locally
npm test         # rules, content and full simulated seasons
npm run build    # production build in dist/
```

Every push to `main` tests, builds and publishes to GitHub Pages.

| Where | What |
|---|---|
| `src/game/minute.ts` | The set: pauses, laughs, tags, scoring |
| `src/game/interview.ts`, `career.ts` | The interview and the ten-week season |
| `src/game/bot.ts` | A simulated player, used to test and tune difficulty |
| `src/content/` | Jokes, questions, guests, events, gear |
| `src/art/` | The cartoon people, stage, desk and crowd |
| `src/core/audio.ts` | Crowd, band, kitten and bear |
| `src/ui/` | Screens and styles |

To add a joke, add an entry to `src/content/jokes.ts`. `power` is how hard it
hits (1 to 10), `fuse` is how many seconds of silence it can take, and `cb` is
what a callback calls it.

Fonts: Dela Gothic One, Bricolage Grotesque and Covered By Your Grace (SIL Open
Font License).

The earlier Godot version is in the history at commit `7d3a788`.
