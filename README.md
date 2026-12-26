# YB Padel

Online padel for six friends. Everyone is a fruit. 2v2 or 1v1 on a rooftop with real padel rules: glass, fences, side doors, golden point.
Windows only, Godot 4.7. No accounts and no paid services.

## Play

1. Unzip `YB-Padel.zip` and keep the `.exe` and the `.dll` in the same folder.
2. Run `YB Padel.exe`. If Windows shows "Windows protected your PC", choose **More info**, then **Run anyway**. The game is not signed.
3. One person picks **Open the club** and shares the four-letter code. The host's PC runs the match, so pick whoever has the steadiest connection.
4. Everyone else picks **Join with a code**.

New here? **Tutorial** in the main menu teaches every shot, in about four minutes. You can also pick any single lesson there and play it again, for example the **x4 challenge**: only a kick smash out over the back wall counts. Settings can show FPS, latency and a small list of the controls while you play.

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
| Touch: with kick smash or slice button | Q or Ctrl | LB or LT |
| Dash | Shift | RB or RT |
| Camera: Club, TV, Balcony, Courtside, Fixed (still unless someone has to leave the cage) | C | Right stick click |
| Emotes | 1 to 7 | D-pad (four of them) |
| Menu | Esc | Start |
| Back, in menus | Esc | B |

Settings has the graphics presets, time of day, camera, whether the camera looks up at lobs, separate volumes for music, game effects and crowd, and two looks that only change your own screen:

- **Court**: Sandy blue, or without sand: Clean blue, green, purple or black.
- **Faces**: Simple (two dots and a line), With cheeks (the same, rosy, and it laughs with an open mouth) or None. The crowd is always simple, or none.

**Shot lab** in the main menu has sliders for the kick smash and the lob, and a machine that hits one of any quality. For the kick smash, click where it is hit from and where it lands, pick the quality, and press "Hit it" as often as you like. There is also "Copy numbers" to share what you found. Changes stay in the lab.

## How it works

Nothing is random. The same timing, feet and aim always give the same shot.

- **Swing.** Hold a shot button to charge and let go to swing. The racket meets the ball 0.1 s later. The moment is settled up to 0.6 s ahead and then stays put, unless the ball changes its way or you cannot get there any more.
- **Timing.** Perfect is within 33 ms, good within 67. The game tells you PERFECT, GOOD, or how many milliseconds EARLY or LATE you were. Early pulls the ball across you, late pushes it wide and lower over the net. More charge makes a bad release cost more.
- **Power.** The longer you hold, the harder it goes, for shots that get harder that way: drive, slice, volley, smashes, serve, exit save. For a lob, drop shot or chiquita holding longer does nothing and shows nothing. No ball ever flies faster than 130 km/h.
- **When to let go.** A small bar under your feet shows it. A white line runs from left to right at the same speed for every ball: let go while it is in the green. Green is perfect, yellow is good, red is early or late, exactly as the rules have it, so the green gets narrower for a hard ball at the net. When you let go, the line stops for half a second to show where you landed. The orange line under the bar is the power. The bar fades when the ball is behind it, and can be switched off in Settings.
- **One press.** Every extra press within half a second spoils the next shot a little more, and a missed swing takes longer to recover from.
- **Timing record.** In every match the game writes down how early or late each real player let go, bots left out, to `timing.csv` in `%APPDATA%\Godot\app_userdata\YB Padel`. The file never leaves your computer.
- **Feet.** Nothing pulls you to the ball. Stand one step beside it: from a bad spot even perfect timing gives a short, soft shot, and too far away is a miss. Loading a shot slows you to under half speed and backing away from the net is slower than running in, so arrive first and load second. Standing still as the opponent hits gives you a fast first step.
- **Overheads.** A high ball is met long before it lands, so a circle shows where to stand for the smash. It turns green when you are there. Too far back still gives an overhead, only a weaker one. No circle means you cannot get there: let it bounce.
- **Lobs.** Aim only left or right: the depth is earned. How long you hold it does not matter, only when you let go. On time, a lob climbs over the net players and dives down deep behind the service line, too quick to reach from the net. A perfect one also catches everyone within 5 m of the net flat-footed for half a second, unless they were already moving back. Off the floor it jumps up high and only just touches the glass. A late or stretched one hangs and lands short, ready to be smashed. Winning flat smashes only work from within 5.2 m of the net.
- **Ball trail.** Its colour tells how hard the ball was hit. Blue: slow (slice, bandeja, drop shot, chiquita). White: normal (flat, volley, block, serve, lob). Red: power (smash, jump smash, vibora, rulo, and a hard hit after the glass). Green: kick smash, jumps high.
- **Tap.** A very short press is a block. It tames normal balls. A hard one (from about 75 km/h, fully from 97) wants a tap within 17 ms, from the net back to your service line, whatever the button. Off by more it goes into the net or the fence. Behind the service line it gets easier with every step. A block of a hard ball is easy to return, but its height, depth and speed are anybody's guess. A loaded, well-timed volley still holds. A volley met late loses pace and is pulled off line, the later the more.
- **A bad contact is a weak ball.** A mistimed drive or slice floats back short. It never turns into a high lob.
- **Double glass.** The first glass a ball meets takes a little pace, the second one in the same flight about half of what is left, the more the faster it comes. Out of the corner nothing flies back to the net.
- **Only finishers come back.** Bouncing off their glass and back over the net, or out of the cage, takes a loaded and nearly perfect kick smash, or a perfect flat smash from close to the net.

| Shot | How |
|---|---|
| Drive, slice, lob | The flat, slice and lob buttons from the back |
| Volley | Any shot button before the ball bounces |
| Chiquita | Touch + kick smash button: slow, at the feet of the net players. A good one has to be lifted by whoever volleys it |
| Drop shot | Touch + slice |
| Off the glass | Let it bounce and come off the wall, then play it. The timing bar already knows about the wall |
| Bajada | Hit a high ball coming off your back glass |
| Bandeja | Slice on a high ball: safe, keeps you at the net |
| Vibora | The same with a full charge: side spin that bites on the glass, and it stays low |
| Smash | Flat on a high ball: the fastest shot, jumps off the glass but stays on their side |
| Kick smash | The kick smash button on a high ball: slower, jumps much higher. Its quality is shown in percent, made of timing, feet, load (about 0.45 s is full) and aim, and the text says what cost the most. It jumps highest from one depth on their side, and only the tutorial marks it with a ring: just short of the service line when you are at the net, closer to their back glass the further back you stand. Quality: from 65% it comes back over the net, a gift just above that and only reachable right at the net near 85%. From 86% it leaves over the side (aimed wide, x3) or flies home over everybody. Into the side glass it always stays in and stays low |
| x4 | A kick smash from as close to the net as you can get, tapped down right under you, 1 to 2.5 m behind the net. Right at the net there is no loss, further back every step costs quality, and from about 2 m even a perfect one stays in. From 86% it goes up into the sky and out over the back wall. Less, and it jumps high but stays in for them |
| Jump smash | When their kick smash is about to fly home over the net, yellow footprints show right behind the net. Be near them and let go of any shot button when the line is in the green: you jump and hit it down, forehand or backhand. Perfect timing sends it out over their back wall (x4), a little off only touches it back into their court, too far off misses. You leap for a ball up to 2 m from the footprints: within 0.75 m it costs nothing, further off it can no longer be an x4 and the touch gets weaker and wilder. The higher the ball, the shorter the perfect moment. Nobody reaches higher than 3.6 m, so a kick smash of 86% and more is safe, and after a jump it takes over half a second to be ready again |
| Rulo | A kick smash aimed wide and short, so that its line meets the side fence. If it meets the side glass it is a normal kick smash. The wire takes most of the pace, so the ball never leaves the court off it, but it goes where nobody expects, the harder the wilder, and about once in twelve it just drops. Needs 75%: less ends in the net or the wire |
| Exit save | When their smash leaves the cage, run out of the side door and play it back before it bounces twice. You may run right round to their half, but not onto their court. As soon as it bounces on its way out, white footprints show where to stand, and they turn green when you are on them; once it is outside, a white line shows what is under the ball. Flat drives it, slice is softer, lob goes high over the fence. From their half every button does the same: the ball goes where you aim it, and if the fence is in the way it is lobbed over. Close to the net you can aim at the net itself and drive it in there. The worse the hit, the further it strays from the aim |

At 40-40 the next point wins the game. The receivers can change sides with the lob button.

## Troubleshooting

| Problem | Try |
|---|---|
| "Could not enter the room" or "This build has no online key" | Check your internet. If that is fine you have an old zip, so ask for a new one |
| "No room with code ..." | Check the four letters. The room closes when the host leaves |
| Top right says **Relay** instead of **Direct** | Your two networks refuse a direct line, so packets go through Cloudflare. It works, with more delay. Allow the game in Windows Firewall, turn off any VPN, or let someone else host |
| It feels laggy | Use a cable or 5 GHz Wi-Fi and stop downloads. The ping is shown top right |
| Low frame rate | Settings, then Medium or Low. On laptops make Windows use the dedicated graphics card for the game |
| It does not start | Unzip everything first and update the graphics driver. It needs Vulkan |
| Logs | `%APPDATA%\Godot\app_userdata\YB Padel\logs` |

## Development

`NOTES.md` explains the design and the decisions.

```
./t.sh                     all tests (about 6 minutes, 100 bot matches included)
./t.sh shots               only the tests whose name contains "shots"
./net_test.sh direct 60    host and two clients through the live Worker, 60 ms each way, 2 % loss
./t.sh traffic            messages per second, and how far players and ball are from the truth (SEEDS=6 for averages)
./net_test.sh relay 60     the same with the direct line forbidden
./clip.sh                  films a labelled tour of the mechanics to build/mechanics.mp4 (needs ffmpeg)
./build.sh                 build/YB-Padel.zip
"Godot.exe" -- bench 2     frame rate on High (1 Medium, 0 Low)
"Godot.exe" --fixed-fps 60 -- shot menu rally smash save lineup strips      pictures in shots/
"Godot.exe" --fixed-fps 60 -- shot walk      plays through every menu and a match with real key, mouse and gamepad events
"Godot.exe" --fixed-fps 60 -- shot faces faces_cheeks faces_none watch sizes presets views beat      faces, motion, window shapes, presets, cameras, timing bar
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
