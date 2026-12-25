# Notes

## Layout

- `src/sim`: the game itself. Deterministic, 60 ticks a second, no rendering, no randomness. Every number that affects play is in `tuning.gd`.
- `src/net`: `net.gd` rooms, seats and bench; `roll.gd` prediction and rollback; `rtc_link.gd` and `relay_link.gd` the two ways to carry packets.
- `src/view`: `match_view.gd` turns the sim into pictures (camera, effects, replays), `fruit.gd` animates, `arena.gd` is the venue, `controls.gd` reads input.
- `src/ui`: HUD, menus, settings.
- `worker`: room codes, WebRTC signalling and packet relay. One hibernating Durable Object per room.
- `tests`: `t_*.gd`, run by `t.sh`. `shots.gd` and `bench.gd` in `src` are the visual and speed checks.

## Decisions

- **The hit lands 9 ticks after release.** That is long enough to send the release to the host before contact, so everyone sees the same hit at the same moment even at 120 ms, and the host gets no head start.
- **The host is the authority and accepts input up to 12 ticks late** by rewinding. Clients predict and correct smoothly.
- **Hit-stop, shake and slow motion are only visual.** The sim never pauses, so they cannot desync a match.
- **Timing error becomes direction, depth and net clearance**, never chance.
- **Bots are basic on purpose.** They do not chase balls outside the cage. They need a moment to read a shot and get sloppier with ball speed and rally length; without that four of them never miss.
- **What a shot may not do is checked, not hoped for.** `_hit` flies the ball ahead (`Shots.escapes`) and takes pace and spin off anything that would come back over the net or leave the cage, unless it is a finisher (`T.BRING_BACK`). `T.AIR` caps the flight of everything that is not a lob, `T.HOT` is the speed at which a block stops working. `t_balance.gd` holds these rules over thousands of contacts.
- **A lob's depth is earned, not aimed** (`clean` in `_hit`). Heavy topspin (`T.LOB_TOP`) makes a clean one dive, a negative kick kills its bounce so that it stays low off the glass. `t_lob.gd` sends a net player after it.
- **The back glass swallows part of very fast balls** (`T.GLASS_SOAK`), so a perfect kick smash lands on the smasher's half instead of flying over the court.
- **The dial and the hit share one calculation.** `best_contact` picks the pass of the ball to play and `_plan` commits to the same one; `t_feet.gd` compares them over hundreds of balls. The dial moves a fixed distance per tick, so its picture is the error you get.
- **Bodies face the ball up to side-on, never past it.** `MatchView._facing` limits the turn, chest and head do the rest (`Fruit.drive`).
- **The crowd is silent until something happens.** There is no background loop: `Sfx.crowd` plays applause, a gasp or a roar after points, big smashes and saves.
- **The tutorial runs on a normal singles match.** `Tutor` keeps the sim in "point over" between balls, launches the feeds itself, and judges the same events the match view gets.
- **Friends need the same build.** A change to `src/sim` changes the match, so raise `Net.VERSION` with it; other builds are then turned away at the door.
- **No TURN server.** The free ones need a payment method. The Worker relay does that job.
- **The key is in the zip.** Anyone holding the zip can open rooms, which is fine for six friends. To lock it, change the Worker secret and `secret.cfg` and send a new zip.
- **Animation is procedural.** Springs for body, head and hands; feet planted in the world with real steps, blended into a run cycle; swings go hips, chest, hand, racket head and are pinned to the exact contact point. `t_anim.gd` checks contact, popping and foot sliding.
- **Faces are drawings, not models.** `eye.gdshader` and `mouth.gdshader` paint them on two patches, so an expression is a handful of numbers (`Fruit.MOUTH`, `_face`). The first version had modelled lids, lips and teeth and looked creepy. Realistic eyes with brows were tried next and still looked scary, so only dots and a line are left. The Faces setting adds cheeks or hides the patches; it is local to each player. The crowd is modelled with simple faces only, and None hides those too.
- **Courts are one shader.** `Arena.TURF` holds the carpet colours and `sandy` turns the sand and worn patches off. Also local to each player, so it never touches the match.
- **The process ends itself after a WebRTC session.** The library deadlocks when Windows unloads it and leaves a ghost process, so `Net._exit_tree` closes the room and kills its own process. Settings are saved on every change, so nothing is lost.
- **The lobby page rebuilds only when seats or rules change.** Names and pings update in place, otherwise typing and gamepad focus would be interrupted every two seconds.
- **High has no screen-space reflections and no SDFGI, and uses soft-low shadows.** The reflection probe already overrode SDFGI on the roof, and it froze a frame at every replay cut. No visible loss.
- **Everything is drawn once behind the title page** (`_warm_up` in `main.gd`, `Fx.warm_up`), so shaders compile there and not in the first rally. A new effect or material has to be added there.
- **Point calls wait for the host.** Clients keep "point", "game" and similar calls in `Roll._wait` until the host's match reaches them, because a late save can still undo them.
- **A short network break is not a goodbye.** Guests get 12 s to get back into the room, and the Worker keeps a room whose host's socket died without closing. Changing `worker/` needs `npx wrangler deploy`.

## Measured (RTX 4060, 1080p)

- Exported build, average fps: High 248 (1 % low 231, worst frame 5.3 ms), Medium 331, Low 667. Video memory 526, 408 and 235 MB. The first start on a new PC holds the title page for about 2 s.
- 100 bot matches: 2809 points, average rally 17.7, longest 93, none stuck.
- Host and two clients through the live Worker at 60 ms each way and 2 % loss: same score on all three, direct and relay. Bot rallies are long, so two games take 5 to 15 minutes.

## Next

- Play it with real people in Egypt and Germany and tune `LEAD`, `PERFECT` and `SPEED` from that. Nobody but bots has played it yet.
