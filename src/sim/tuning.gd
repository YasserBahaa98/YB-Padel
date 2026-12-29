class_name T
## Every gameplay number lives here. Units: metres, seconds, m/s; "ticks" are 1/60 s.

const HZ := 60
const DT := 1.0 / 60.0
const SUB := 2                     # ball sub-steps per tick

# --- court ---
static var half_w := 5.0          # set by MatchSim: 3.0 on the singles court
const WIDTHS := [5.0, 3.0]         # half the width: the normal court is 10 x 20 m, a singles court 6 x 20 m
const HALF_L := 10.0
const SERVICE := 6.95
const NET_MID := 0.88
const NET_POST := 0.92
const DOOR := 1.9                  # |z| below this on the side walls is open doorway
const OUT_X := 12.0                # how far out players may run
const OUT_Z := 13.0
const WALL_LOW := 3.0
const WALL_HIGH := 4.0

# --- ball ---
const R := 0.04
const G := 9.81
const TOP := 36.0                  # m/s, 130 km/h: nothing makes the ball fly faster than this
const DRAG := 0.019
const MAGNUS := 0.021
const E_FLOOR := 0.77
const E_GLASS := 0.73
const GLASS_SOAK := [11.0, 17.0, 0.35]      # hit faster than this (m/s) the glass, back or side, swallows up to this share: a kick smash comes home, not over the house
const GLASS_TWICE := [3.0, 8.0, 0.2]     # the same for the second glass in one flight, side and back, on top of that: out of the corner a ball is tired
const E_MESH := 0.42
const MU_FLOOR := 0.24
const MU_GLASS := 0.16
const MU_MESH := 0.5
const SPIN_E := 0.012              # topspin lifts, backspin deadens the floor bounce (per m/s of spin)

# --- movement ---
const SPEED := 5.2
const SPEED_1V1 := 6.1             # alone on the full court; on the singles court everybody runs at SPEED
const ACCEL := 24.0                # the first steps are quick, so lining up stays easy ...
const EASY := 2.6                  # ... up to this speed (m/s); from there a body has to be brought up to speed
const ACCEL_TOP := 9.0
const BRAKE := 24.0                # stopping, and losing the old direction in a turn
const CHARGE_SLOW := 0.45          # preparing a shot: get there first, then load
const BACKPEDAL := 0.68            # away from the net while the ball is still in the air
const DASH_SPEED := 7.0            # from a standstill: a push that saves the slow start
const DASH_ADD := 3.8              # on the run: this much on top of the speed there already is that way ...
const DASH_TOP := 9.5              # ... up to here
const DASH_T := 8
const DASH_CD := 150
const SPLIT_BOOST := 1.22          # reward for being set when the opponent strikes
const SPLIT_T := 26
const ADRENALINE := 1.4            # chasing a ball that has left the court
const P_RADIUS := 0.4

# --- swing ---
const LEAD := 6                    # ticks from release to ideal contact (also hides network latency)
const LEAD_MIN := 1
const OPEN := 16                   # let go this many ticks before the contact or any time later: the same shot every time ...
const EARLY := 22                  # ... up to here it still gets there, but it is worse and worse
const RISE := 16.0                 # ticks over which the ball takes on its green before a moment that has to be exact
const EDGE := 0.7                  # what is left of the quality at the very edge
const LATE := 2                    # this many ticks after the ball has passed the best spot the racket can still get to it
const PERFECT := 2                 # |err| in ticks
const GOOD := 4
const SHOW := 36                   # the moment to let go is settled this many ticks ahead, and from then on it stays where it is
const TIMING := 0.9                # share of a timing error that counts, on a jump at the net
const CHARGE_T := 55               # ticks to a full preparation, counted from the moment the other side hits the ball
const QUICK_T := 24                # in a fast rally at the net less will do, never less than this
const QUICK := 0.64                # there it takes this share of the ball's flight
const PREP_0 := 0.4                # quality without any preparation, from perfect feet
const FEET_0 := 0.55               # what the worst feet leave of the quality ...
const FEET_BAD := 0.6              # ... from a bad spot (footwork of FOOT_OK) never more than this ...
const FEET_OFF := 0.8              # ... and standing a little off (footwork this good) leaves this much
const FINE := 0.9                  # from here on a shot is a perfect one
const CHARGE_EASE := 0.33          # it fills this much faster at the start than on average, and this much slower at the end
const DASH_COST := 0.4             # a dash with the racket up takes this much of a full preparation away
const TAP := 7                     # shorter than this is a block
const GLIDE := 3.6                 # m/s of the last small step into the ball ...
const STEP_T := 8                  # ... which takes no longer than this many ticks
const REACH := 0.90                # leftover distance to the ideal spot that still makes contact
const REACH_OVER := 1.1            # the same for a high ball: a full arm and a racket
const SET := [0.06, -0.02]         # leftover distance that still counts as standing right, and the same under a high ball
const LIT := 0.36                  # this close to the footprints the footwork is always perfect. They light up a little further out too, as long as it still is: see well_placed()
const FOOT_OK := 0.65              # footwork needed for a perfect hit or a finisher
const OVER_BACK := [0.7, 0.52]     # standing too far behind a high ball: how much of the gap counts against the quality, and against reaching it at all
const FWD := 0.42                  # ideal contact: this far in front ...
const LAT := 0.72                  # ... and this far to the side
const Y_GROUND := 0.9
const Y_VOLLEY := 1.25
const Y_OVER := 2.7
const OVER_MIN := 1.95             # ball higher than this at contact means an overhead
const Y_MAX := 3.2
const RECOVER := 9
const MISS_REC := 24               # ticks from letting go until a missed swing is over: 0.4 s ...
const RECOVER_BIG := 17
const MASH_T := 30                 # a press this soon after the last one, with no shot of your own in between, is mashing ...
const MASH := 0.15                 # ... each of them takes this share of the quality of the next shot ...
const MASH_REC := 5                # ... and makes a missed swing take this many ticks longer

const ERR_ANGLE := 0.26            # rad of pull/push at worst timing
const ERR_DEPTH := 3.6             # m long/short at worst timing
const ERR_NET := 0.75              # m of net clearance lost when late

enum K { SERVE, FLAT, SLICE, LOB, BLOCK, VOLLEY, CHIQUITA, DROP, SMASH, KICK, BANDEJA, VIBORA, SAVE, BAJADA, RULO, JUMP }
const K_NAME: Array[String] = ["SERVE", "DRIVE", "SLICE", "LOB", "BLOCK", "VOLLEY", "CHIQUITA", "DROP SHOT", "SMASH", "KICK SMASH", "BANDEJA", "VIBORA", "EXIT SAVE", "BAJADA", "RULO", "JUMP SMASH"]

# pace0, pace1 (avg m/s at no/full charge), topspin, sidespin, net clearance, depth min, depth max, kick, power weight
const SHOT := {
	K.SERVE:    [13.0, 24.0,   8.0,  0.0, 0.10, 4.2, 6.6, 0.0, 0.7],      # flat; the other two are in SERVES
	K.FLAT:     [15.0, 25.0,   2.0,  0.0, 0.18, 4.0, 9.5, 0.0, 1.0],
	K.SLICE:    [11.0, 16.0,  -6.0,  1.0, 0.28, 3.0, 9.4, 0.0, 0.45],
	K.LOB:      [ 6.2,  6.2,   1.0,  0.0, 2.2,  6.4, 9.0, 0.0, 0.5],      # the rest is in TUNE
	K.BLOCK:    [10.5, 10.5,  -2.0,  0.0, 0.35, 4.0, 9.0, 0.0, 0.2],
	K.VOLLEY:   [15.5, 24.0,  -2.0,  0.0, 0.16, 3.5, 9.4, 0.06, 0.7],      # its backspin and kick decide how high it comes up, and so if it can be defended: very sensitive
	K.CHIQUITA: [ 9.0, 11.5,   5.0,  0.0, 0.12, 2.2, 4.8, 0.0, 0.35],
	K.DROP:     [ 6.5,  7.5, -10.0,  0.0, 0.18, 1.2, 2.8, 0.0, 0.35],
	K.SMASH:    [21.0, 38.0,   0.0,  0.0, 0.12, 2.6, 9.4, 0.10, 1.0],
	K.KICK:     [17.0, 28.0,  11.0,  3.5, 0.30, 2.6, 9.3, 0.56, 1.0],
	K.BANDEJA:  [11.8, 19.6,  -5.0,  2.0, 0.35, 4.5, 9.0, 0.0, 0.35],
	K.VIBORA:   [16.0, 22.0,  -3.0, 13.0, 0.18, 4.5, 9.4,  0.0, 0.75],
	K.SAVE:     [13.0, 22.0,   2.0,  0.0, 0.25, 3.0, 9.0, 0.0, 0.8],
	K.RULO:     [18.0, 23.0,   5.0,  0.0, 0.12, 2.4, 4.8, 0.0, 0.5],
	K.JUMP:     [ 7.5,  7.5,  -2.0,  0.0, 0.35, 5.0, 5.0, 0.0, 0.0],      # the touch that only saves the point; a perfect one right at the net leaves over the back wall or a side
	K.BAJADA:   [17.0, 29.0,  -0.5,  4.0, 0.16, 4.0, 9.4, 0.0, 1.0],
}

## The numbers of the kick smash and the lob. The shot lab changes them live; everywhere else they are these defaults.
## name: [what the slider says, value, from, to]
const TUNE := {
	"kick_p0": ["Power of a bad one, m/s", 21.0, 12.0, 35.0],
	"kick_p1": ["Power of a great one, m/s", 28.0, 15.0, 42.0],
	"kick_cross": ["Comes back over the net from", 0.65, 0.3, 1.0],
	"kick_finish": ["Full flight, x3 from", 0.88, 0.5, 1.0],
	"kick_high": ["Too high to jump at the net from", 0.925, 0.65, 1.0],      # shown as 93%
	"kick_h0": ["Net height, just enough, m", 1.4, 1.0, 4.0],
	"kick_h1": ["Net height, nearly perfect, m", 3.1, 1.0, 5.0],
	"kick_jump": ["Jump at full flight", 0.56, 0.1, 1.2],
	"lob_t0": ["Flight of a bad one, s", 2.55, 1.0, 3.0],
	"lob_t1": ["Flight of a clean one, s", 1.5, 0.9, 2.5],
	"lob_top": ["Dive (topspin)", 40.0, 0.0, 60.0],
	"lob_d0": ["Depth of a bad one, m", 6.4, 3.0, 9.0],
	"lob_d1": ["Depth of a clean one, m", 9.0, 5.0, 9.6],
	"lob_up": ["Jump off the floor, m/s", 6.6, 2.0, 10.0],
	"lob_on": ["Speed kept forward", 0.34, 0.0, 1.0],
}
static var tune := defaults()

static func defaults() -> Dictionary:
	var d := {}
	for k: String in TUNE:
		d[k] = TUNE[k][1]
	return d

## The serve is a moment on the way up of the arc beside the server: ticks from the press to the best moment to let go ...
const SERVE_AT := 34
const SERVE_SWEEP := 68            # ... which is the middle of the arc ...
const SERVE_OK := 3                # ... ticks off that still give a perfect one ...
const SERVE_GOOD := 10             # ... and a decent one. Earlier is weak and short, later is long, soon too long
const SERVE_UP := 28               # let go too early the racket waits this long: the ball has to come up from its bounce first
const SERVE_LATE := 0.28           # m longer for every tick too late
## pace, topspin, sidespin, net clearance
const SERVES := {2: [18.5, 4.0, 18.0, 0.18], 4: [9.55, 6.0, 0.0, 0.12]}      # Inp.TOP breaks away sideways like a vibora, Inp.SLICE dips
const SLICE_IN := 1.4              # that one stays this far from the side fence, or it would hop into the wire, which is a fault ...
const SLICE_AT := 3.0              # ... lands this short ...
const SLICE_BOUNCE := -3.0         # ... and dies: Ball.kick is this minus how well it was hit ...
const SLICE_ON := [0.6, 0.24]       # ... it keeps this share of its way forward, badly hit and perfect ...
const SLICE_HOP := [3.65, 3.1]     # ... and hops up this fast (m/s)

const FLAT_LOW := -0.25            # as far as the bounce of a flat smash is held down ...
const FLAT_UP := 1.3               # a flat smash climbs this many times as high as its bounce alone would send it
const FLAT_OVER := 1.0             # ... so that it comes back no higher than this (m) over the net
const RULO_AIM := 0.8              # a kick smash aimed this wide goes for the side fence
const RULO_GOOD := 0.75            # quality it takes; anything less finds the net, or the fence without a bounce
const RULO_IN := 0.8               # it bounces this far in front of the fence
const FENCE_DEAD := 0.085          # chance that the fence swallows the ball, about 1 in 12
const FENCE_SOFT := [0.5, 0.75]    # share of its pace a ball keeps off the side fence, on top of the soft bounce
const FENCE_TOP := 2.6             # m: no ball climbs higher than this off the side fence, so none leaves the court that way
const FENCE_WILD := [5.0, 17.0]    # m/s straight into the fence: from here it is lively, from there all it can be
const DIG := [1.05, 0.6]           # a good chiquita or drop shot taken in the air below this height has to be lifted, at the second one fully
const PUSH := [11.0, 14.0, 6.5, 0.12]      # slice against a chiquita or drop shot from inside the service line pushes it back without lifting it: average m/s without and with full preparation, no deeper than the third, this close over the net
## Aimed into a back corner a ball lands up to this far (m) further in and shorter, or the same shot would come out of the corner the same way every time. Never closer to a wall, so it sends nothing out.
const CORNER_LOOSE := 0.4
const CORNER_SIDE := [2.0, 0.6]    # m from the side wall: from the first it starts, from the second it is all there ...
const CORNER_BACK := [3.0, 1.2]    # ... and the same from the back glass
const CORNER_K := [K.VOLLEY, K.FLAT, K.SLICE, K.VIBORA, K.BANDEJA, K.SMASH, K.BAJADA]      # not the kick smash: its heat map has to be true
const VIBORA_TOP := [0.75, 3.0]    # only a vibora better than this gets faster still, a perfect one by this much (m/s)
const LOB_BOUNCE := -2.0           # Ball.kick of a lob: up it goes, at most this fast (m/s), keeping this share of its way forward

const SAVE_MIN := 0.8              # an exit save from their half lands where it is aimed, down to this close to the net
const SAVE_STRAY := [1.4, 0.6]     # and a drive into the net from there: how much wider an error pulls it than other shots, and m it rises at the worst
const NET_AIM := 0.09              # aimed closer to the net than this share of the half: straight into the net, if the way is open
const KICK_FROM := 5.2             # m from the net: from further back no flat smash leaves the court or comes home
const KICK_DRIFT := 0.25           # share by which the spin that makes it drift off the glass is more or less every time
## Where a kick smash should land, struck 1, 3, 5, 7 and 9 m from the net: [nearly as good from, best from, best to, nearly as good to]. In the best zone it loses nothing ...
## Straight, to come home ...
const ZONES_HOME := [[3.5, 4.9, 6.3, 8.8], [4.3, 6.3, 6.9, 8.5], [5.5, 6.9, 7.3, 8.3], [6.5, 7.3, 7.8, 8.8], [7.0, 7.8, 10.0, 11.0]]
## ... and at an angle, to leave over the side
const ZONES_SIDE := [[3.3, 4.1, 5.8, 8.0], [3.8, 4.8, 6.0, 8.0], [5.6, 6.4, 7.7, 8.5], [6.4, 7.2, 8.4, 9.2], [6.2, 7.0, 10.0, 11.0]]
const ZONE_LOSS := 0.14            # ... at the edge of the wider one this much, and so on beyond it ...
const ZONE_DEEP := 0.10            # ... but straight and too deep never more than this: it still comes home, only never over everybody
const ZONE_NEED := [0.0, 0.01, 0.03, 0.05, 0.08]      # an x3 from there takes this much more than kick_finish
const ZONE_WIDE := [1.2, 2.2]      # m from the middle where its line meets the back glass: up to the first it is a straight one, from the second on one for the side
## Where to aim for the two, struck 1, 3, 5, 7 and 9 m from the net and x m to the right of the middle: measured from thousands of smashes, a test plays them again.
## Coming home: [middle, more for every m of x, half as wide]. Over the side: the same line for the left and right edge of the area on the left, then of the one on the right
const AREA_HOME := [[-0.1, 0.87, 0.45], [-0.3, 0.78, 1.0], [-0.25, 0.70, 1.1], [-0.25, 0.71, 1.1], [-0.25, 0.65, 1.1]]
const AREA_SIDE := [[-2.68, 0.45, -2.06, 0.66, 1.56, 0.66, 2.65, 0.43], [-2.73, 0.44, -2.45, 0.59, 1.89, 0.57, 2.80, 0.40], [-3.27, 0.36, -3.12, 0.46, 2.31, 0.48, 3.19, 0.34],
	[-3.74, 0.29, -3.40, 0.40, 2.56, 0.42, 3.56, 0.24], [-3.80, 0.26, -3.80, 0.40, 2.67, 0.37, 3.60, 0.20]]
const AREA_X := 4.1                # no closer to the side walls than this, m from the middle ...
const AREA_DEEP := 0.4             # ... and at least this much to either side of the best depth: there it costs a few percent at most
## Where a perfect one really wins, struck 1, 3, 5, 7 and 9 m from the net: the left and right edge over the left side, home, over the right side. Each [m to the right of the middle
## when it lands 7 m deep, more for every m the hitter stands to the right, more for every m deeper]. Measured from 50,000 smashes, a test plays them again. Only the heat map uses it.
const KICK_EDGES := [
	[[-2.93, 0.40, 0.01], [-2.25, 0.72, -0.38], [-1.69, 0.92, -0.34], [1.16, 0.79, 0.20], [1.61, 0.73, 0.40], [2.94, 0.37, -0.05]],
	[[-3.36, 0.41, -0.23], [-2.65, 0.62, -0.38], [-2.15, 0.85, -0.34], [1.50, 0.70, 0.18], [1.93, 0.59, 0.26], [3.24, 0.39, 0.14]],
	[[-3.62, 0.30, -0.37], [-2.84, 0.51, -0.34], [-2.35, 0.76, -0.29], [1.67, 0.61, -0.01], [2.07, 0.51, 0.12], [3.49, 0.27, 0.27]],
	[[-3.65, 0.21, -0.42], [-3.02, 0.44, -0.33], [-2.47, 0.80, -0.04], [1.59, 0.65, 0.01], [2.26, 0.45, 0.08], [3.64, 0.21, 0.24]],
	[[-3.83, 0.19, -0.34], [-3.22, 0.40, -0.25], [-3.12, 0.46, -0.19], [1.99, 0.47, 0.02], [2.46, 0.40, 0.02], [3.76, 0.18, 0.19]]]
const X4_NEED := 0.90              # the quality an x4 takes. It is a shot of its own, the flat button plays it too: nothing about the kick smash above touches it
const X4_FROM := 1.5               # only a kick smash struck with the feet this close to the net (m) can leave over their back wall ...
const X4_NEAR := [1.0, 0.15]       # at its best up to this far from the net (the ball; you stand 0.3 m behind it), then this much quality is lost per m
const X4_AIM := 1.6                # ... tapped down right under you, about here ...
const X4_DEEP := 2.6               # ... and no deeper than this
const X4_TOP := 20.8               # m/s, 75 km/h: nothing tapped or hammered down right at the net flies faster, or nobody would see it leave
const CORNER_TOP := 3.0            # m: a kick smash into the side glass stays in and climbs no higher than this (1 in 100 a little more)
const AIR := 1.3                   # and of any other ground shot or volley: a bad contact floats, but it never turns into a lob
const DROP_AIR := [1.25, 1.05]            # and of a drop shot or chiquita: a bad one finds the net or lands too deep, it never balloons
const DROP_LIFT := 0.2             # s: a drop shot from right at the net hangs this much longer, on a higher arc ...
const DROP_DOOR := 95              # %: only a drop shot this good rolls out through their side door, any other is kept further in
const DROP_NEAR := [1.5, 5.0]      # ... all of it up to here from the net (m), none of it from here back
const JUMP_LOW := 2.0              # a kick smash on its way home over the net can be jumped at from right behind the net, between this height ...
const JUMP_TOP := 3.6              # ... and this: nobody jumps higher, so the best kick smashes stay out of reach
const JUMP_Z := 0.6                # it is met over the head of whoever waits for it, from this far off the net ...
const JUMP_BACK := 2.6             # ... to this far
const JUMP_REACH := 2.0            # ... from no further off the footprints than this: they leap the rest of the way ...
const JUMP_NEAR := 1.2             # ... and up to here it costs nothing; beyond, the touch gets weaker and wilder with every step
const JUMP_LEAP := 12.0            # m/s
const JUMP_OK := [3, 2]            # the winner takes a release this many ticks early, and this many late
const TAP_NEAR := 1.5              # ... with the feet no further from the net than this (m). From further back it only saves the point
const TAP_HIGH := 2.9              # m: a ball met higher than this cannot be hammered over their back wall, it leaves over a side ...
const TAP_SIDE := [2.0, 8.0]       # ... anywhere from right beside the doorway to the end of the first side glass, m from the net ...
const TAP_OVER := 3.0              # ... climbing to anywhere up to this far (m) above the fence ...
const TAP_TOP := 19.5              # ... never tapped down faster along the ground than this (m/s) ...
const TAP_AT := 0.4                # ... it bounces this share of the way there ...
const TAP_OUT := [2.0, 9.0]        # ... comes down about this far (m) outside, different every time ...
const TAP_FLY := [0.85, 0.48]      # ... and takes this many seconds from the bounce to the fence, the quicker the further it goes
const TAP_PAST := 0.6              # it bounces at least this far (m) behind the net
const TAP_GRIP := 0.6              # what the floor leaves of its way forward
const TAP_AIM := 0.15              # aimed at least this far to one side it goes there, else to the nearer one
const JUMP_ERR := 5.0              # ticks off at which the touch back is as deep as it gets
const JUMP_UP := 3.8               # m: the touch back climbs this high, over the racket of whoever waits right at the net
const JUMP_REC := 34               # ticks until the feet are back and ready
const FLAT_T := 30                 # ticks a perfect lob holds the net players on their heels ...
const FLAT_NET := 5.0              # ... those closer to the net than this ...
const FLAT_BACK := 1.0             # ... and not already on their way back at this speed (m/s)
const FLAT_SLOW := 0.12            # what is left of their speed
const HOT := [21.0, 34.0]          # m/s: a ball met in the air above this gets away from a volley, at the top it owns it
const HARD := 21.0                 # m/s: a smash or a vibora this fast met with less than half a preparation is a block, whatever the button
const FREE := 99
## How precise the moment has to be to stop a real smash or vibora before it is off the glass: [how good a hit it was when it starts to get harder,
## when it is as hard as it gets, ticks off allowed at the net, right behind the service line, and far back]. Any other ball never asks for it.
const DANGER := {K.SMASH: [0.35, 0.8, 0, 1, 5], K.KICK: [0.35, 0.8, 0, 1, 5], K.VIBORA: [0.6, 0.85, 4, 10, 10]}
const POP_PREP := 0.4              # of the arc: with less a great kick smash still going up is pushed into the net
const POP_UP := [3.5, 6.5]         # m: a great kick smash met while still going up pops up to anywhere between these ...
const POP_DEEP := [3.5, 8.0]       # ... and lands anywhere between these, m behind the net
const VIBORA_TIGHT := [0.85, 0.95, 0.5]     # at the net a vibora better than the first asks for more, from the second on only this share of those ticks
const JUMP_LATE := 6                # a jump takes a release this many ticks late, for a touch back: never the winner
const JUMP_SOON := 12               # ... and this many ticks early, the same
const SITTER_VOLLEY := [0.65, 0.85]     # a volley off a sitter keeps only this share of its pace: unprepared, fully prepared
const SITTER := [0.35, 0.4, 0.55, 0.7]      # a smash worse than the first is a sitter, from the second on it is a real one: only this share of the pace, and this much (m) higher over the net
const TAME := 14.0                 # m/s: slower than this when it gets there, anybody blocks it
const FLOAT := [0.55, 4.5]          # a ball less than this (m) above a normal swing and dropping slower than this (m/s) can also wait for a volley
const HIGH := [1.1, 1.6, 0.1]      # m: a ball met between chest and head can be hit this share harder ...
const LOW := [0.3, 0.8, 0.2]       # ... one near the floor softer ...
const PRESS := [19.5, 22.0]         # m/s: a ball struck from inside the service line this fast is a hard attack, at the second one fully ...
const PRESSED := 0.15              # ... and driven or volleyed back from behind the service line it goes this share slower ...
const PRESS_UP := [1.1, 1.4]       # m: ... unless it has come off the glass and up to the chest by then
const SCOOP := [0.2, 0.35, 0.15]   # m: a ball almost on the floor is only scooped up, this share slower
const EASY_BALL := [14.0, 22.0]    # ... and only a slow one (m/s) gives itself up like that
const WITH := 0.08                 # off the own glass it is on its way to them already: this much harder
const ACROSS := 0.12               # flying fast across the body: this much softer
const VIBORA_FROM := 0.6           # a slice on a high ball prepared this far is a vibora, anything less a bandeja
const BAJADA_Y := 1.75             # off the glass and higher than this at contact: a bajada
const BOUNCE_SMASH := 2.3          # m: after a bounce only a ball this high can be smashed, below it is a normal shot
const SMASH_SWING: Array[float] = [0.52, 0.7, 0.8, 0.8, 1.0]      # the share of its pace a flat smash has after 0, 25, 50, 75 and 100% of the backswing
const BACKSWING := 0.52            # the same for a kick smash without any ...
const KICK_SWING := 0.42           # ... which has all of it from this much on: that is a 65% one, which has to come home
const LOB_EXTRA := [0.6, 0.5, 0.15]      # a lob of less than the first quality hangs in the air longer, from the second down by this much (s) more: time to get under it for a good smash
const LOB_SOFT := 0.25             # a perfect lob, once it has bounced, takes this share of the pace out of any return but a bajada, a poor one less
const HARD_BACK := 9.5             # m from the net where "far behind" begins
const HARD_UP := [1.3, 4.4]        # m: a block goes up to anywhere between these, more often low than high ...
const HARD_PACE := [8.0, 14.0]     # ... no faster along the ground than anywhere between these, m/s ...
const HARD_DEEP := [4.5, 8.5]      # ... and lands anywhere between these, m behind the net


# --- match flow (ticks) ---
const RESET_T := 80
const POINT_T := 130
const REPLAY_T := 330
const MATCH_T := 600
const SERVE_CLOCK := 60 * 14
const GAMES_DEFAULT := 3

# --- network ---
const HISTORY := 40                # ticks of rollback kept
const MAX_LATE := 12               # host accepts input this many ticks late
