/goal Build "YB Padel", a private skill-based online padel game for me and 5 friends, in this folder (github.com/YasserBahaa98/YB-Padel). Cartoon fruit athletes with arms and legs, made for ADULTS. Go all out on feel, creativity, graphics and performance.

TOOLS (verified): Godot 4.7.2 at "C:\Program Files\Godot\Godot_v4.7.2-stable_win64_console.exe" (else Godot.exe there), export templates installed. Blender 5.3 in "C:\Program Files\Blender Foundation\Blender 5.3"; make every asset with committed headless scripts, export glTF. No system Python. RTX 4060. git/gh push works; wrangler (npx) is logged in to Cloudflare. Windows, Forward+, typed GDScript. EVERYTHING FREE: no paid plans, payment methods, new accounts or downloaded art/audio. Official godotengine/webrtc-native is allowed. Commit and push to main after each working milestone.

GAMEPLAY
- Real padel: 20x10 m court, underhand diagonal serve (2 tries), glass/mesh rules, golden point, games and sets.
- 2v2 and 1v1, VERY BASIC bots fill empty slots (test aid only; spend no effort on their AI), spectating and winners-stay rotation for 6; keyboard+mouse and gamepad.
- Skill, not dice: timing, positioning, footwork, aim and charge decide shots, with readable timing feedback and risk on power.
- Flat, topspin, slice, lob, volley, bandeja, vibora, chiquita, wall returns, x3/x4 smashes out of court, and exit saves through the side door.
- Spin changes flight, bounce and glass rebounds. Distinct attack and defence play.
- Weighty hits: hit-stop, shake, squash/stretch, trails, particles, layered sound, slow-mo replays.

LOOK AND TONE: stylish adult cartoon, not a kids' game: sharp character design, attitude, dry and cheeky humour, taunts, trash-talk emotes; nothing sexual. Toon-PBR, fluid blended animation, procedural textures, custom shaders, soft shadows, SSAO, glow, GI, lively venue with MultiMesh crowd, clean menus/HUD. Low preset for weaker PCs.

ONLINE (players: 4 in Egypt, 2 in Germany)
- Player-hosted, server-authoritative, host in Egypt. Direct WebRTC P2P for lowest latency, free stun.cloudflare.com.
- Cloudflare Worker + SQLite Durable Object on the Free plan for room codes and signalling, like my other games; protect with a shared group secret kept out of git.
- If P2P fails, automatically relay over WebSocket through that Durable Object, within free limits. Use Cloudflare TURN only if it needs no payment method. Show ping and connection type.
- Client prediction, interpolation, lag-compensated hit timing; neutralise host advantage.
- Deploy the Worker. Ship a zip I send to friends: unzip, run, enter code.

WORKFLOW: first build a cheap test loop: headless deterministic physics/rules/netcode tests; faster-than-real-time bot matches logging rally length and shot mix; screenshot script with fixed cameras; 2-client test at 120 ms and 2% loss; fps benchmark. Run only what a change affects, batch tweaks, screenshot only visual changes, full suite before push. Tuning values in one file. Keep NOTES.md (decisions, progress, next step). Subagents only when they save time or context; cheaper models for mechanical work; one writer per file.

ORDER: test loop, grey-box feel, rules, bots, netcode + Worker, art, animation, audio, polish. Decide and log; don't stop to ask.

DONE when shown in this conversation:
1. Full test suite output passes.
2. 100 bot matches, no errors or stuck states; scripted input tests prove every listed shot, including x3, x4 and exit saves.
3. Host + 2 clients finish a match through the DEPLOYED Worker, both direct and forced relay, under lag, with matching scores.
4. 144+ fps average at 1080p High.
5. Screenshots of menu, rally, smash, exit save, all characters, reviewed and defects fixed.
6. Exported zip launches and plays a bot match.
7. README: controls, mechanics, how friends join, troubleshooting; all pushed.
If something can't be met, say why instead of weakening the test. Stop after 200 turns and report.
