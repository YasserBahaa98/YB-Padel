class_name Pl extends RefCounted
## Player state inside the simulation. Everything here is saved and rolled back.

enum { IDLE, CHARGE, SWING, RECOVER }

var on := true               # slot in play
var p := Vector3.ZERO
var v := Vector3.ZERO
var prev := 0                # last buttons
var st := IDLE
var t := 0                   # ticks in state
var b := 0                   # shot button being charged (Inp bits, may include TOUCH)
var charge := 0.0
var hit_at := 0              # absolute tick of planned contact, 0 = whiff
var err := 0                 # contact tick minus ideal; >0 swung early
var over := false            # overhead
var side := 1                # +1 ball on the right hand
var ax := 0.0
var az := 0.7
var hx := 0.0                # planned contact point, for animation
var hy := 1.0
var hz := 0.0
var dash := 0
var dash_cd := 0
var split := 0
var emote := 0
var emote_t := 0
var last_k := -1             # last shot kind, and how it went
var last_q := 0.0
var rec := 0
var jump := false            # this swing is a jump at the net
var flat := 0                # ticks on the wrong foot, caught by a perfect lob
var meet := 0                # tick at which the ball is to be met, 0 while that is open; settled T.SHOW ahead, it does not move any more
var meet_tr := 0             # MatchSim.traj it was settled for
var mash := 0                # presses too many since the last own shot
var tap_at := -99            # tick of the last press
var need := T.CHARGE_T       # ticks to a full preparation against the ball in the air
var lost := 0                # ticks of preparation that dashing has cost
# stats
var winners := 0
var errors := 0
var perfects := 0
var hits := 0
var outs := 0                # x3 / x4 smashes
var saves := 0

func save(a: PackedFloat64Array) -> void:
	a.append_array([float(on), p.x, p.y, p.z, v.x, v.z, prev, st, t, b, charge, hit_at, err, float(over), side, ax, az, hx, hy, hz,
		dash, dash_cd, split, emote, emote_t, last_k, last_q, rec, winners, errors, perfects, hits, outs, saves, float(jump), flat, meet, meet_tr, mash, tap_at, need, lost])

const SIZE := 42

func load(a: PackedFloat64Array, i: int) -> void:
	on = a[i] > 0.5
	p = Vector3(a[i + 1], a[i + 2], a[i + 3]); v = Vector3(a[i + 4], 0, a[i + 5])
	prev = int(a[i + 6]); st = int(a[i + 7]); t = int(a[i + 8]); b = int(a[i + 9]); charge = a[i + 10]
	hit_at = int(a[i + 11]); err = int(a[i + 12]); over = a[i + 13] > 0.5; side = int(a[i + 14])
	ax = a[i + 15]; az = a[i + 16]; hx = a[i + 17]; hy = a[i + 18]; hz = a[i + 19]
	dash = int(a[i + 20]); dash_cd = int(a[i + 21]); split = int(a[i + 22]); emote = int(a[i + 23]); emote_t = int(a[i + 24])
	last_k = int(a[i + 25]); last_q = a[i + 26]; rec = int(a[i + 27])
	winners = int(a[i + 28]); errors = int(a[i + 29]); perfects = int(a[i + 30]); hits = int(a[i + 31]); outs = int(a[i + 32]); saves = int(a[i + 33]); jump = a[i + 34] > 0.5; flat = int(a[i + 35])
	meet = int(a[i + 36]); meet_tr = int(a[i + 37]); mash = int(a[i + 38]); tap_at = int(a[i + 39]); need = int(a[i + 40]); lost = int(a[i + 41])
