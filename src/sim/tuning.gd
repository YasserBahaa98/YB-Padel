class_name T
## Every gameplay number lives here. Units: metres, seconds, m/s; "ticks" are 1/60 s.

const HZ := 60
const DT := 1.0 / 60.0
const SUB := 2                     # ball sub-steps per tick

# --- court ---
const HALF_W := 5.0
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
const DRAG := 0.019
const MAGNUS := 0.021
const E_FLOOR := 0.77
const E_GLASS := 0.73
const GLASS_SOAK := [11.0, 17.0, 0.35]      # hit faster than this (m/s) the back glass swallows up to this share: a kick smash comes home, not over the house
const E_MESH := 0.42
const MU_FLOOR := 0.24
const MU_GLASS := 0.16
const MU_MESH := 0.5
const SPIN_E := 0.012              # topspin lifts, backspin deadens the floor bounce (per m/s of spin)

# --- movement ---
const SPEED := 5.4
const SPEED_1V1 := 6.3
const ACCEL := 38.0
const CHARGE_SLOW := 0.45          # preparing a shot: get there first, then load
const BACKPEDAL := 0.68            # away from the net while the ball is still in the air
const DASH_SPEED := 9.5
const DASH_T := 11
const DASH_CD := 75
const SPLIT_BOOST := 1.22          # reward for being set when the opponent strikes
const SPLIT_T := 26
const ADRENALINE := 1.4            # chasing a ball that has left the court
const P_RADIUS := 0.4

# --- swing ---
const LEAD := 9                    # ticks from release to ideal contact (also hides network latency)
const LEAD_MIN := 2
const LEAD_MAX := 17
const PERFECT := 1                 # |err| in ticks
const GOOD := 3
const CHARGE_T := 40               # ticks to full charge
const TAP := 7                     # shorter than this is a block
const GLIDE := 2.4                 # m/s of the last small step into the ball
const REACH := 0.90                # leftover distance to the ideal spot that still makes contact
const REACH_OVER := 1.1            # the same for a high ball: a full arm and a racket
const SET := 0.15                  # leftover distance that still counts as standing right
const FOOT_OK := 0.65              # footwork needed for a perfect hit or a finisher
const OVER_BACK := [0.7, 0.42]     # standing too far behind a high ball: how much of the gap counts against the quality, and against reaching it at all
const FWD := 0.42                  # ideal contact: this far in front ...
const LAT := 0.72                  # ... and this far to the side
const Y_GROUND := 0.9
const Y_VOLLEY := 1.25
const Y_OVER := 2.7
const OVER_MIN := 1.95             # ball higher than this at contact means an overhead
const Y_MAX := 3.2
const RECOVER := 9
const RECOVER_BIG := 17

const ERR_ANGLE := 0.26            # rad of pull/push at worst timing
const ERR_DEPTH := 3.6             # m long/short at worst timing
const ERR_NET := 0.75              # m of net clearance lost when late

enum K { SERVE, FLAT, SLICE, LOB, BLOCK, VOLLEY, CHIQUITA, DROP, SMASH, KICK, BANDEJA, VIBORA, SAVE, BAJADA }
const K_NAME: Array[String] = ["SERVE", "DRIVE", "SLICE", "LOB", "BLOCK", "VOLLEY", "CHIQUITA", "DROP SHOT", "SMASH", "KICK SMASH", "BANDEJA", "VIBORA", "EXIT SAVE", "BAJADA"]

# pace0, pace1 (avg m/s at no/full charge), topspin, sidespin, net clearance, depth min, depth max, kick, power weight
const SHOT := {
	K.SERVE:    [13.0, 19.0,  -3.0,  2.0, 0.22, 4.2, 6.6, 0.0, 0.7],
	K.FLAT:     [15.0, 27.0,   2.0,  0.0, 0.18, 4.0, 9.5, 0.0, 1.0],
	K.SLICE:    [11.0, 16.0,  -6.0,  1.0, 0.28, 3.0, 9.4, 0.0, 0.45],
	K.LOB:      [ 6.2,  6.2,   1.0,  0.0, 2.2,  6.4, 9.0, 0.0, 0.5],      # depth: a bad one, a clean one
	K.BLOCK:    [12.0, 12.0,  -2.0,  0.0, 0.35, 4.0, 9.0, 0.0, 0.2],
	K.VOLLEY:   [14.0, 24.0,  -3.0,  0.0, 0.16, 3.5, 9.4, 0.0, 0.7],
	K.CHIQUITA: [ 9.0, 11.5,   5.0,  0.0, 0.12, 2.2, 4.8, 0.0, 0.35],
	K.DROP:     [ 6.5,  7.5, -10.0,  0.0, 0.18, 1.2, 2.8, 0.0, 0.35],
	K.SMASH:    [21.0, 38.0,  -1.0,  0.0, 0.12, 2.6, 9.4, -0.25, 1.0],
	K.KICK:     [17.0, 28.0,  11.0,  4.0, 0.30, 2.6, 9.0, 0.56, 1.0],
	K.BANDEJA:  [12.0, 15.0,  -5.0,  2.0, 0.55, 4.5, 9.0, 0.0, 0.35],
	K.VIBORA:   [16.0, 22.0,   1.0, 11.0, 0.18, 4.5, 9.4, 0.0, 0.75],
	K.SAVE:     [13.0, 22.0,   2.0,  0.0, 0.25, 3.0, 9.0, 0.0, 0.8],
	K.BAJADA:   [17.0, 29.0,   5.0,  0.0, 0.16, 4.0, 9.4, 0.0, 1.0],
}

const LOB_AIR := [2.15, 1.3]      # flight of a lob in seconds: a bad one hangs there to be smashed, a loaded clean one is gone
const LOB_TOP := 45              # and dives behind them: spin enough to drop far steeper than a plain ball
const LOB_BOUNCE := -2.0           # Ball.kick of a lob: up it goes, at most this fast (m/s), keeping this share of its way forward
const LOB_UP := 6.6
const LOB_ON := 0.34
const NET_AIM := 0.09              # aimed closer to the net than this share of the half: straight into the net, if the way is open
const KICK_FROM := 5.2             # m from the net: from further back no smash leaves the court or comes home
const AIR := 1.3                   # and of any other ground shot or volley: a bad contact floats, but it never turns into a lob
const HOT := [21.0, 34.0]          # m/s: a ball met in the air above this gets away from a block, at the top it owns it
const BRING_BACK := 0.8            # charge a kick smash needs to come back over the net off their glass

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
