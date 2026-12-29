# YB Padel

Online padel for six friends. Everyone is a fruit. 2v2 or 1v1 on a rooftop with real padel rules: glass, fences, side doors, golden point.
Windows only, Godot 4.7. No accounts and no paid services.

## Play

1. Unzip `YB-Padel 2.6.zip` and keep the `.exe` and the `.dll` in the same folder.
2. Run `YB Padel.exe`. If Windows shows "Windows protected your PC", choose **More info**, then **Run anyway**. The game is not signed.
3. One person picks **Open the club** and shares the four-letter code. The host's PC runs the match, so pick whoever has the steadiest connection.
4. Everyone else picks **Join with a code**.

What changed in each version: [RELEASE_NOTES.md](RELEASE_NOTES.md).

New here? **Tutorial** in the main menu has three courses: how to hit every shot, with a line of text each (about four minutes), tactics, on what to play and when, and good to know, the rules that decide points. You can also pick any single lesson there and play it again, for example the **x4 challenge**: only a kick smash out over the back wall counts. Settings can show FPS, latency and a small list of the controls while you play.

Empty seats are filled by bots: Normal, Hard or Insane, the host picks in the lobby or the pause menu. With more than four people the rest watch from the bench. Any time during a match a spectator can press **H** to ask for a seat; someone on court presses **H** to give up theirs, and they swap before the next serve. After a match everyone keeps their seat: in the lobby the host clicks a player and then the place they should go. The host sets doubles, singles, or singles court (the real 6 x 20 m court for two, instead of 10 x 20), games per set and sets to win.

Send the zip privately. It contains the group key for our rooms, so never attach it to this public repository.

## Controls

| | Keyboard and mouse | Gamepad (Xbox names) |
|---|---|---|
| Move | W A S D | Left stick |
| Aim | Mouse, pointing at their court | Right stick, or left stick |
| Flat | Left mouse | X |
| Kick smash (high balls) | E or a mouse side button | A |
| Slice, bandeja, vibora | Right mouse | B |
| Lob | Space | Y |
| Touch: with flat or slice button | Ctrl | LB or LT |
| Dash | Shift | RB or RT |
| Camera: Club, TV, Balcony, Courtside, Fixed (still unless someone has to leave the cage) | C | Right stick click |
| Emotes | 1 to 7 | D-pad (four of them) |
| Menu | Esc | Start |
| Back, in menus | Esc | B |

These are the defaults. **Settings > Change controls** rebinds movement, the shots, touch, dash and camera, each with two buttons; a button already in use changes places. Esc, the number keys, H, N, P, R, Start, Back and the D-pad stay with the game. To change a gamepad button, click it with the mouse, then press the pad.

Settings has the graphics presets, time of day, camera, whether the camera looks up at lobs, separate volumes for music, game effects and crowd, and two looks that only change your own screen:

- **Court**: Sandy blue, or without sand: Clean blue, green, purple or black.
- **Faces**: Simple (two dots and a line), With cheeks (the same, rosy, and it laughs with an open mouth) or None. The crowd is always simple, or none.

**Shot lab** in the main menu has sliders for the kick smash and the lob, and a machine that hits one of any quality. For the kick smash, click where it is hit from and where it lands, pick the quality, and press "Hit it" as often as you like. There is also "Copy numbers" to share what you found. Changes stay in the lab.

## How it works

Your quality is never random. The same preparation, feet and aim give the same shot, except into a back corner: there the ball lands up to 40 cm further in and shorter, so it does not come out the same way every time.

- **Swing.** Hold a shot button to prepare and let go to swing. Any moment in the last quarter of a second before the ball is there gives the very same shot.
- **Preparation.** How long you hold makes the shot good: harder, and where you aimed it. The arc beside your player fills while you hold. It takes about 0.8 s and counts from the moment the other side hits the ball, so you may hold earlier but it does not help. In a quick exchange at the net it fills faster, as low as 0.4 s, but not against a smash or a vibora. Dashing while you hold empties 40% of the arc. The arc fills quickly at first and clearly slower towards the end: the first half takes about 0.35 s, the rest 0.45 s. No ball ever flies faster than 130 km/h.
- **When to let go.** The ball itself shows it: at the moment to let go it turns white in a small disc of green light, and any time while it is lit is fine. It lights up from anywhere you can reach it: it is about timing only, your feet are judged separately. Can be switched off in Settings.
- **Serve.** Hold a shot button: the ball drops and a white line climbs an arc beside you. Let go in the green, 0.12 s in the middle of it. Early is weak and short, late is long and soon a fault. Flat is the fastest, the kick smash button bends it away sideways like a vibora, slice is slow (about 55 km/h), dips, lands short and barely hops. Start at once and you can run it down, a little late it takes a dash.
- **How the ball comes.** A slow ball between chest and head can be hit harder, one near the floor or flying fast across you softer. A volley gets that extra only as far as you prepared it.
- **Smashes and viboras.** The only balls, with the jump at the net, that want an exact moment: let go as the ball lights up. On a vibora and on the jump a ring closes on the ball too: when it meets the inner circle, green, let go. Late, it goes on shrinking inside that circle and turns red. A smash has no ring, it is too fast to read one. How exact depends on how well it was hit. A great smash at the net leaves one frame (17 ms), right behind the service line three, a good vibora at the net nine and a great one (95% and more) only five, behind the service line any moment will do. Such a ball can only be blocked. Only a really poor smash, under 35%, can be volleyed: it is slow, about 50 km/h, and sits up. The volley back is only hard if you prepared it (about 100 km/h fully prepared, 60 barely). Off the glass none of this counts.
- **What you read after a shot.** How good it was in percent, with PERFECT, EARLY or LATE when the timing calls for it. A swing that misses says TOO EARLY or TOO LATE.
- **One press.** Every extra press within half a second spoils the next shot a little more, 15% each time. A missed swing takes 0.4 s to recover from, 0.08 s more for every extra press.
- **Timing record.** In every match the game writes down how early or late each real player let go, bots left out, to `timing.csv` in `%APPDATA%\Godot\app_userdata\YB Padel`. The file never leaves your computer.
- **Feet.** Nothing pulls you to the ball. Stand one step beside it: a small step off costs a fifth of the shot, a bad spot 40% and more, and too far away is a miss. Holding a shot slows you to under half speed and backing away from the net is slower than running in, so arrive first and hold second. Standing still as the opponent hits gives you a fast first step.
- **Overheads.** A high ball is met long before it lands, so a circle shows where to stand for the smash. It turns green when you are there. Too far back still gives an overhead, only a weaker one. No circle means you cannot get there: let it bounce.
- **Lobs.** Aim only left or right: the depth is earned. Well prepared, a lob climbs over the net players and dives down deep behind the service line, too quick to reach from the net. A perfect one also catches everyone within 5 m of the net flat-footed for half a second, unless they were already moving back. Off the floor it jumps up high and only just touches the glass. A hasty or stretched one floats up much higher, hangs and lands short, ready to be smashed. A lob you let bounce has no pace to use: whatever you hit off it, a bajada apart, is up to 25% slower, the better the lob the more. Winning flat smashes only work from within 5.2 m of the net.
- **Ball trail.** Its colour tells how hard the ball was hit. Blue: slow (slice, bandeja, drop shot, chiquita). White: normal (flat, volley, block, serve, lob). Red: power (smash, jump smash, vibora, rulo, and a hard hit after the glass). Green: kick smash, jumps high.
- **Tap.** A very short press is a block. It tames any normal ball. A hard smash, and a hard vibora met with less than half a preparation, pops up at a height nobody can foresee, whatever the button: a drop shot or chiquita too.
- **A bad contact is a weak ball.** A mistimed drive or slice floats back short. It never turns into a high lob.
- **Defending.** After a hard volley, vibora or smash from the net (75 km/h and more) drives and volleys from behind your service line are 15% slower, however well prepared. A ball that comes off the glass and up to your chest is yours again. A ball almost on the floor (below 35 cm) can only be scooped up, up to 15% slower. Lobs, chiquitas, slices and drop shots lose nothing: lob, and take the net.
- **Double glass.** The first glass a ball meets takes a little pace, the second one in the same flight a little under half of what is left, the more the faster it comes. Out of the corner nothing flies back to the net.
- **Only finishers come back.** Bouncing off their glass and back over the net, or out of the cage, takes a well prepared kick smash, or a perfect flat smash from close to the net. Any other flat smash stays on their side or comes back no higher than 0.5 m over the net. A well hit one jumps clearly higher than a vibora.

| Shot | How |
|---|---|
| Drive, slice, lob | The flat, slice and lob buttons from the back |
| Volley | Any shot button before the ball bounces |
| Chiquita | Touch + flat (the kick smash button works too): slow, at the feet of the net players. A good one has to be lifted by whoever volleys it, unless they push it back with slice |
| Drop shot | Touch + slice. Volleyed low, a good one has to be lifted just like a chiquita. From right at the net it goes up a little higher and hangs 0.2 s longer, less the further back you are, nothing from 5 m. Only one of 95% or more can leave through their side door |
| Push | Slice against a chiquita or drop shot from inside your service line: slow, at a normal height, so you keep the net |
| Off the glass | Let it bounce and come off the wall, then play it. The ball lights up when it comes back to you |
| Bajada | Hit a ball above your head (1.75 m or higher) as it comes off your back glass: one of the hardest shots there is, and it stays fairly low off their glass. At the net a quick tap stops it, but the ball only floats back. Lower than 1.75 m it is a drive |
| Bandeja | Slice on a high ball with less than 60% of the preparation: safe, keeps you at the net |
| Vibora | The same with 60% or more: faster, with side spin that bites on the glass, and it stays low |
| Smash | Flat on a high ball: the fastest shot, jumps off the glass, at most back over the net no higher than 0.5 m above it. Its speed comes from the preparation: about 55 km/h without any, 100 half prepared, 129 fully. After a bounce the ball has to be 2.3 m high for a flat or kick smash, below that it is a normal shot |
| Kick smash | The kick smash button on a high ball: slower, jumps much higher. Its quality is made of preparation, feet and aim. It jumps highest from one depth on their side, and only the tutorial marks it with a ring: just short of the service line when you are at the net, closer to their back glass the further back you stand. Quality: from 65% it comes back over the net, a gift just above that, higher the better. The quality decides how hard it jumps off the floor, the rest is flight: straight it comes home highest, at an angle it has further to go and crosses the net lower. At an angle it leaves over the side (x3): from 86% if it lands up to 6 m deep, 93% at the service line, then 3% more for every metre deeper and 2% more for every metre you stand further back than 2.6 m. From 93% and straight it flies home over everybody. Off the glass it drifts a little to the right of whoever hit it, a bit more or less every time, so an x3 is slightly easier to the right. Into the side glass it always stays in and stays low. In the air it is blocked like a flat smash, at the exact moment. Met while still going up off the floor or your glass, a great one (65% and more) only pops up slowly, 3.5 to 6.5 m high and 3.5 to 8 m deep, different every time, and only with at least 40% of the arc: with less it goes into the net. |
| x4 | A kick smash, or a flat one aimed right under you (both buttons do it), with your feet within 1.5 m of the net, tapped down right under you, 1 to 2.5 m behind the net. From further back there is no x4. From 86% it goes up into the sky and out over the back wall, and nobody can touch it inside the court. Less, and it jumps high but stays in for them |
| Jump smash | When their kick smash is about to fly home over the net, wait near the net, in its way. A ring closes on the ball: let go when it is shut and green, as the ball comes over your head (up to 2.6 m from the net). You leap up to 2 m sideways by yourself, forehand or backhand, and every button does the same. It wins the point only with your feet within 1.5 m of the net, no more than 1.2 m beside the ball, and let go from 0.05 s early to 0.03 s late. A ball met no higher than 2.9 m then goes out over their back wall (x4) at no more than 75 km/h, and nobody can touch it inside the court. A higher one goes sideways, see below. Anything else only touches it back (from 0.2 s early to 0.1 s late): high over whoever stands right at the net, about 5 m deep into their court, where someone further back can smash it, further off misses. There is no other shot at such a ball from there: far too early is a miss. Nobody reaches higher than 3.6 m, so a kick smash of 93% and more is safe: a faint dashed line then shows what is under it, and a swing under it is a jump that comes up short. After a jump it takes over half a second to be ready again |
| Sideways tap | The same jump at a ball higher than 2.9 m, which is a kick smash of about 82% to 92%. You hammer it down so that it bounces once on their side and leaves over the side. You choose left or right (aimed straight it goes over the nearer side), the rest is different every time: anywhere from the doorway to the end of the first side glass, up to 3 m above the fence, and down 1 to 7 m outside. Nobody can touch it inside the court: only somebody right at that side door who starts at once has a chance |
| Rulo | A kick smash aimed wide and short, so that its line meets the side fence. If it meets the side glass it is a normal kick smash. The wire takes most of the pace, so the ball never leaves the court off it, but it goes where nobody expects, the harder the wilder, and about once in twelve it just drops. Needs 75%: less ends in the net or the wire |
| Exit save | When their smash leaves the cage, run out of the side door and play it back before it bounces twice. You may run right round to their half, but not onto their court. As soon as it bounces on its way out, white footprints show where to stand, and they turn green when you are on them; once it is outside, a white line shows what is under the ball. Flat drives it, slice is softer, lob goes high over the fence. From their half every button does the same: the ball goes where you aim it, and if the fence is in the way it is lobbed over. Close to the net you can aim at the net itself and drive it in there. The worse the hit, the further it strays from the aim |

At 40-40 the next point wins the game. The receivers can change sides with the lob button.

## Troubleshooting

| Problem | Try |
|---|---|
| "Could not enter the room" or "This build has no online key" | Check your internet. If that is fine you have an old zip, so ask for a new one |
| "No room with code ..." | Check the four letters. A room closes when its host leaves. A running match moves to a new room, and the new code is in the corner of the screen |
| The host leaves or crashes during a match | The match goes on: another player becomes the host by themselves, and the point is replayed with the same score. At once if the host walks off, after about 10 seconds if their computer or internet died. An old host who was only cut off comes back by themselves. After a restart they join with the new code and the same name, and get their seat back |
| Top right says **Relay** instead of **Direct** | Your two networks refuse a direct line, so packets go through Cloudflare. It works, with more delay. Allow the game in Windows Firewall, turn off any VPN, or let someone else host |
| Somebody cannot join, or nobody can join them | They press **Join with a code**, then **It does not work**. The host presses **Somebody can't join** in the lobby. The game tests every step, says what is wrong and copies a report: paste it in the group chat. It holds no names, addresses or keys |
| **Connection lost** in the middle of a point | Somebody was gone for more than 2 seconds. The match waits, and the point is replayed with the same score once they are back. After 15 seconds a bot takes over, and they get their seat back when they return |
| It feels laggy | Use a cable or 5 GHz Wi-Fi and stop downloads. The ping is shown top right |
| Low frame rate | Settings, then Medium or Low. On laptops make Windows use the dedicated graphics card for the game |
| It does not start | Unzip everything first and update the graphics driver. It needs Vulkan |
| Logs | `%APPDATA%\Godot\app_userdata\YB Padel\logs` |

## Development

`NOTES.md` explains the design and the decisions.

```
./t.sh                     all tests, side by side (about 40 seconds), failures only
./t.sh shots               only the tests whose name contains "shots"
./net_test.sh direct 60    host and two clients through the live Worker, 60 ms each way, 2 % loss
./t.sh traffic            messages per second, and how far players and ball are from the truth (SEEDS=6 for averages)
./net_test.sh relay 60     the same with the direct line forbidden
./clip.sh                  films a labelled tour of the mechanics to build/mechanics.mp4 (needs ffmpeg)
./build.sh                 build/YB-Padel 2.6.zip
"Godot.exe" -- bench 2     frame rate on High (1 Medium, 0 Low)
"Godot.exe" --fixed-fps 60 -- shot menu rally smash save lineup strips      pictures in shots/
"Godot.exe" --fixed-fps 60 -- shot walk      plays through every menu and a match with real key, mouse and gamepad events
"Godot.exe" --fixed-fps 60 -- shot faces faces_cheeks faces_none watch sizes presets views beat      faces, motion, window shapes, presets, cameras, colour of the ball
"Godot.exe" --fixed-fps 60 -- shot tutorial      plays the whole tutorial
```

Online play needs `secret.cfg` (git-ignored) next to `project.godot`:

```
[net]
url="wss://<your worker>"
key="<same value as the Worker secret GROUP_KEY>"
```

Deploy the Worker with `npx wrangler deploy` inside `worker/`, after `npx wrangler secret put GROUP_KEY`.

Everything in `assets/` is generated by the scripts in `tools/` (Blender for models and textures, Node for sound). `addons/webrtc_native` is Godot's own WebRTC library; its licences are next to it.
