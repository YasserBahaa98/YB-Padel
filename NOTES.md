# Notes

## Layout

- `src/sim`: the game itself. Deterministic, 60 ticks a second, no rendering, no randomness. Every number that affects play is in `tuning.gd`.
- `src/net`: `net.gd` rooms, seats and bench; `roll.gd` prediction and rollback; `rtc_link.gd` and `relay_link.gd` the two ways to carry packets.
- `src/view`: `match_view.gd` turns the sim into pictures (camera, effects, replays), `fruit.gd` animates, `arena.gd` is the venue, `controls.gd` reads input.
- `src/ui`: HUD, menus, settings.
- `worker`: room codes, WebRTC signalling and packet relay. One hibernating Durable Object per room.
- `tests`: `t_*.gd`, run by `t.sh`. Whole matches over a fake network are in `t_traffic.gd` and use the same sending code as the game (`Roll.host_send`); one match has only about 27 contacts, so its limits are loose and `SEEDS=5` gives real averages. `shots.gd` and `bench.gd` in `src` are the visual and speed checks.

## Decisions

- **The hit lands `T.LEAD` ticks after release.** That is long enough to send the release to the host before contact, so everyone sees the same hit at the same moment even at 120 ms, and the host gets no head start.
- **The host is the authority and accepts input up to 12 ticks late** by rewinding. Clients predict and correct smoothly.
- **Hit-stop, shake and slow motion are only visual.** The sim never pauses, so they cannot desync a match.
- **Timing error becomes direction, depth and net clearance**, never chance.
- **Bots are basic on purpose.** They stay on the side they began the point on. Whose ball it is, is worked out for both of a pair the same way (`Bot._claim`): whoever the ball comes closest to, off the glass too, so nobody runs to a ball their partner waits for. A hard smash is let through at the net, and they back off when one is coming. They do not chase balls outside the cage. They need a moment to read a shot and get sloppier with ball speed and rally length; without that four of them never miss.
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
- **Only inputs travel.** Everybody plays the same match from the same key presses, so the host sends who changed what and when, at once, and nothing else. Bots cost nothing: each computer thinks for them itself. A few bytes of checksum (`Roll.check`) now and then tell whether two matches are still the same, and only a guest whose match has gone another way asks for the whole state. Whatever `Bot.think` reads must therefore be part of the state or of the snapshot header.
- **Guests run one tick early on an even direct line, two otherwise** (`Roll._early`). Later than that and the host has to rewind for them.
- **The look-ahead flies only as far as somebody asks** (`MatchSim._ahead`). A correction throws it away, so working it out in full was half the cost of a tick.
- **Speed must not change the picture.** Pictures from `shot look` with `--fixed-fps 60` repeat to the last pixel, so compare before and after pixel by pixel. Tried on 27 December 2026 and dropped for that reason: the Mobile renderer with baked lamps (3 times faster, but half the pixels moved) and splitting the stands into blocks (no gain). No single part of the picture dominates; the biggest are the sun with its shadows, the lamps, the stands and the smooth edges, about 15 % each.
- **Point calls wait for the host.** Clients keep "point", "game" and similar calls in `Roll._wait` until the host's match reaches them, because a late save can still undo them.
- **Two seconds of silence replay the point** (`Net._watch`, `Roll.hold`). The host keeps the state at the last few serves (`_marks`). The point that was on when the silence began is taken back to its serve, one that was over by then stands. The match then waits with `pt` = -1 while its clock runs on, so the network stays in step. After 15 s a bot takes the seat. A freeze of the host's own computer counts too, and so does a break only a guest noticed (`cut`). Leaving on purpose (`quit`) stops nothing. Guests stand still while cut off.
- **The host can leave, the match cannot** (`Net._host_gone`, `_take_over`, `_look_for_them`). The roster carries the code of the next room (`next`). Guests go there when the server says the host left, or after 10 s without a word from the host while the server does answer (otherwise it is our own network). The first guest in seat order opens the room with their own token, the next one after 4 s more; the server lets only one in, so there are never two hosts in a room. Everybody already runs the whole match, so the new host just goes back to the serve of the running point and waits up to 20 s for the others (ids from 100 on). Players are recognised by a hash of their token, and by name after a restart. An old host who heard nobody for 10 s looks into the next room and follows as a guest. The server did not change. Limits: only during a match, a lobby still closes with its host; a guest whose own line to the host is stuck while the others still play ends up in a room alone.
- **A movement change goes out three times on a direct line, a button four times.** With one copy less other players jumped 8 instead of 2 times a minute on bad Wi-Fi (3 % loss), which averages of the position error did not show. Count visible jumps, not only averages.
- **A short network break is not a goodbye.** Guests get 12 s to get back into the room, and the Worker keeps a room whose host's socket died without closing. Changing `worker/` needs `npx wrangler deploy`.

## Measured (RTX 4060, 1080p)

- Exported build, average fps: High 266 (1 % low 236, worst frame 4.9 ms), Medium 347, Low 722. Video memory 522, 403 and 231 MB. The first start on a new PC holds the title page for about 2 s.
- A tick of the match 0.04 ms, a correction of 8 ticks 0.35 ms (version 25: 0.08 and 0.72).
- Online with four people, all messages per second: direct 82 and 18 kbit/s for the host (version 25: 175 and 240), relay 30 and 7 kbit/s (44 and 43). `./t.sh traffic` measures it.
- 100 bot matches: 2809 points, average rally 17.7, longest 93, none stuck.
- Host and two clients through the live Worker at 60 ms each way and 2 % loss: same score on all three, direct and relay. Bot rallies are long, so two games take 5 to 15 minutes.

## Next

- Play it with real people in Egypt and Germany and tune `LEAD`, `PERFECT` and `SPEED` from that. Nobody but bots has played it yet.
