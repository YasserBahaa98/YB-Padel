class_name Tutor extends Control
## The tutorial: a coach feeds balls on a real court and every lesson checks what was really played.

signal done

## What the texts name besides the buttons in Binds, which the player can change.
const KEY := {"move": ["", "Left stick"], "aim": ["mouse", "right stick"], "skip": ["N", "Back"], "back": ["P", "-"], "place": ["R", "L3"]}

const DEEP := {"at": Vector3(0, 0, 8.4), "from": Vector3(0, 1, -7), "to": Vector3(0.75, 0, 5.2), "pace": 11.0, "clr": 0.6}
const NETTED := {"at": Vector3(0, 0, 2.7), "from": Vector3(0.4, 1, -8), "to": Vector3(0.75, 0, 6.4), "pace": 13.0, "clr": 0.35}
const HIGH := {"at": Vector3(0, 0, 2.9), "from": Vector3(0, 1, -8), "to": Vector3(0.35, 0, 4.7), "pace": 6.0, "clr": 3.0, "k": T.K.LOB, "kick": T.LOB_BOUNCE}      # a poor lob

const SMASHED := {"at": Vector3(0, 0, 3.6), "from": Vector3(0.4, 2.7, -4.6), "to": Vector3(0.75, 0, 8.6), "pace": 29.0, "clr": 0.2, "k": T.K.SMASH, "bite": 0.72}
const KICKED := {"at": Vector3(0, 0, 8.2), "from": Vector3(0, 2.7, -3.0), "to": Vector3(0.75, 0, 6.6), "pace": 20.0, "clr": 0.2, "top": 11.0, "kick": 0.45, "k": T.K.KICK, "bite": 0.75}      # a great kick smash
const POOR := {"at": Vector3(0, 0, 3.6), "from": Vector3(0.4, 2.7, -4.6), "to": Vector3(0.75, 0, 6.2), "pace": 13.0, "clr": 1.0, "k": T.K.SMASH, "bite": 0.2}

## A short lob: only right at the net can a kick smash leave over the back wall.
const GIFT := {"at": Vector3(0, 0, 1.5), "from": Vector3(0, 1, -8), "to": Vector3(0.35, 0, 2.4), "pace": 6.0, "clr": 3.0, "k": T.K.LOB, "kick": T.LOB_BOUNCE}

const ANY := [T.K.FLAT, T.K.SLICE, T.K.LOB, T.K.BLOCK, T.K.VOLLEY, T.K.CHIQUITA, T.K.DROP, T.K.SMASH, T.K.KICK, T.K.RULO, T.K.BANDEJA, T.K.VIBORA, T.K.BAJADA]

## tac: a tactics lesson (when to play what), the second course; note: a rule worth knowing, the third course, with its numbers read from T (FACTS); both are kept at the end, in this order; all the others teach how to hit and say it short. perfect: only a perfect one. kind: shots that count. charge: least preparation. good: let go while it is green, from the right spot. wall: off the glass. zone: where it must land. out: it must leave over the back wall, or with door through a side door. btn: only with this button. area: a kick smash into the area for home (0) or for the side (1). moves: the ball comes somewhere else every time. net: inside the own service line by the time it lands. n: how often. mirror: every other one comes to the other side. bot: the scripted pupil in shots.gd needs help.
const LESSONS := [
	{"t": "FEET FIRST", "s": "Run to each marker with {move}. The last one is far: tap {dash} for a quick push.", "run": [Vector3(-3, 0, 5), Vector3(3, 0, 8.6), Vector3(-3.6, 0, 2.4)], "at": Vector3(0, 0, 8.0)},
	{"t": "PICK YOUR SEAT", "s": "Press {cam} to change the camera, also in the middle of a rally.", "cam": true, "at": Vector3(0, 0, 8.0)},
	{"t": "WATCH THE BALL", "s": "Hold {flat} and let go when the ball lights up green. Press only once.", "feed": DEEP, "kind": [T.K.FLAT], "key": "flat", "good": true, "n": 3},
	{"t": "PREPARE", "s": "Hold {flat} early so the arc beside you fills. Full and green is your best shot.", "feed": DEEP, "kind": [T.K.FLAT], "key": "flat", "good": true, "charge": 0.95, "n": 2},
	{"t": "STAND RIGHT", "s": "Run into the circle, one step beside the ball, until it turns green. Then hit.",
		"feed": {"at": Vector3(-1.6, 0, 7.6), "from": Vector3(0, 1, -7), "to": Vector3(1.9, 0, 5.2), "pace": 9.5, "clr": 0.9}, "kind": [T.K.FLAT], "key": "flat", "foot": true, "n": 2},
	{"t": "AIM", "s": "Move the {aim}: the marker shows where the ball goes. Land one in each circle.", "feed": DEEP, "kind": [T.K.FLAT, T.K.SLICE, T.K.BLOCK, T.K.LOB, T.K.CHIQUITA], "key": "flat", "zone": [Vector3(-2.7, 0, -7.0), Vector3(2.7, 0, -7.0)], "n": 2},
	{"t": "SLICE", "s": "Hold {slice}: a slower, lower shot.", "feed": DEEP, "kind": [T.K.SLICE], "key": "slice", "good": true, "n": 1},
	{"t": "OFF THE GLASS", "s": "Too deep: let it bounce off your back glass, then hit it when it lights up.",
		"feed": {"at": Vector3(0, 0, 7.9), "from": Vector3(0, 1.2, -7), "to": Vector3(0.65, 0, 6.6), "pace": 16.0, "clr": 0.4}, "kind": [T.K.FLAT, T.K.SLICE, T.K.LOB, T.K.BLOCK], "key": "flat", "wall": true, "n": 2},
	{"t": "THE LOB", "s": "Hold {lob} early and send it high over them. Only a perfect one counts here.", "feed": DEEP, "kind": [T.K.LOB], "key": "lob", "good": true, "perfect": true, "n": 1},
	{"t": "BLOCK", "s": "At the net, tap {flat} once just before the ball reaches you. Never hammer it: every extra press spoils the shot.", "feed": NETTED, "kind": [T.K.BLOCK], "key": "flat", "n": 1},
	{"t": "VOLLEY", "s": "Hold {flat} before the ball comes, then let go: a harder volley.", "feed": NETTED, "kind": [T.K.VOLLEY], "key": "flat", "good": true, "charge": 0.4, "n": 2},
	{"t": "BAJADA", "s": "Let the lob bounce off your back glass while you hold {flat}, then let go while it is still above your head: you jump and hammer it.",
		"feed": {"at": Vector3(0, 0, 9.0), "from": Vector3(0, 1, -8), "to": Vector3(0.4, 0, 8.6), "lob": 0.85, "k": T.K.LOB}, "kind": [T.K.BAJADA], "key": "flat", "wall": true, "good": true, "charge": 0.8, "n": 2},
	{"t": "BLOCK A SMASH", "s": "Flat or kick smash, it is the same: tap {flat} the moment the ball lights up. It is quick, so be ready before it comes.",
		"feed": SMASHED, "kind": [T.K.BLOCK, T.K.VOLLEY], "key": "flat", "n": 1},
	{"t": "FLAT SMASH", "s": "Stand on the footprints until they turn green. Hold {flat} and let go when {go}. The longer you hold, the harder it goes.", "feed": HIGH, "kind": [T.K.SMASH], "key": "flat", "good": true, "charge": 0.4, "n": 1},
	{"t": "KICK SMASH", "s": "Hold {top} on a high ball and land it straight ahead where the court is green: from 93% it comes back home over everybody. The colours move with you. Green costs nothing, yellow a little, and in the dark even a perfect one wins nothing.", "feed": HIGH, "moves": [Vector3.ZERO, Vector3(-2.4, 0, 1.6), Vector3(2.0, 0, 0.8)], "area": 0, "kind": [T.K.KICK], "key": "top", "good": true, "charge": 0.8, "n": 3},
	{"t": "THE X3 CHALLENGE", "s": "Now aim for the green on the left or the right: out over the side. It takes 88% near the net and up to 96% from the back. Straighter it comes home, wider the side glass keeps it in.", "feed": HIGH, "moves": [Vector3.ZERO, Vector3(-2.4, 0, 1.2)], "area": 1, "kind": [T.K.KICK], "key": "top", "good": true, "charge": 0.8, "out": true, "side": true, "n": 2},
	{"t": "THE X4 CHALLENGE", "s": "Get your feet within 1.5 m of the net. Hold {top} or {flat}, aim into the green circle right under you, and let go.", "feed": GIFT, "kind": [T.K.KICK], "key": "top", "good": true, "charge": 0.8, "zone": [Vector3(0, 0, -1.6)], "out": true, "aim": Vector2(0, 0.16), "n": 1},
	{"t": "RULO", "s": "Hold {top} and aim wide and short, at their side fence.", "feed": HIGH, "kind": [T.K.RULO], "key": "top", "charge": 0.5, "aim": Vector2(0.95, 0.3), "n": 2},
	{"t": "READ THE FENCE", "s": "The coach hits your side fence. Wait for the ball to come off it, then return it.",
		"feed": {"at": Vector3(1.0, 0, 7.0), "from": Vector3(-0.4, 2.7, -2.6), "to": Vector3(4.2, 0, 3.7), "pace": 19.0, "clr": 0.12, "top": 5.0, "k": T.K.RULO}, "mirror": true, "bot": true, "kind": [T.K.FLAT, T.K.SLICE, T.K.LOB, T.K.BLOCK, T.K.VOLLEY, T.K.CHIQUITA, T.K.DROP, T.K.BAJADA, T.K.SMASH, T.K.KICK, T.K.RULO, T.K.BANDEJA, T.K.VIBORA], "key": "flat", "n": 2},
	{"t": "JUMP AT THE NET", "s": "Wait near the net. Tap or hold {flat} or {slice} and let go when the ring shuts green, as the ball comes over you. You jump by yourself and touch it back high over them.",
		"feed": {"at": Vector3(0.3, 0, 3.0), "from": Vector3(0, 2.7, -2.6), "to": Vector3(0.25, 0, 5.8), "pace": 28.0, "clr": 0.1, "top": 11.0, "kick": -0.12, "k": T.K.KICK}, "kind": [T.K.JUMP], "key": "flat", "n": 2},
	{"t": "THE JUMP CHALLENGE", "s": "Same ball, but be within 1.5 m of the net: go to the marker. Let go exactly when the ring closes, and it leaves over their back wall. Red inside the inner circle is late.",
		"feed": {"at": Vector3(0.3, 0, 3.0), "from": Vector3(0, 2.7, -2.6), "to": Vector3(0.25, 0, 5.8), "pace": 28.0, "clr": 0.1, "top": 11.0, "kick": -0.12, "k": T.K.KICK}, "kind": [T.K.JUMP], "key": "flat", "out": true, "n": 2},
	{"t": "THE SIDEWAYS TAP", "s": "This one comes higher. Same marker, same moment: now it leaves over the side. Aim left or right, the rest is luck.",
		"feed": {"at": Vector3(0.3, 0, 3.0), "from": Vector3(0, 2.7, -2.6), "to": Vector3(0.25, 0, 5.8), "pace": 28.0, "clr": 0.1, "top": 11.0, "kick": -0.05, "k": T.K.KICK}, "kind": [T.K.JUMP], "key": "flat", "out": true, "side": true, "aim": Vector2(0.7, 0.3), "n": 1},
	{"t": "BANDEJA AND VIBORA", "s": "{slice} on a high ball. Under 60% of the arc it is a bandeja, from 60% on a vibora.", "feed": HIGH, "kind": [T.K.BANDEJA, T.K.VIBORA], "key": "slice", "good": true, "n": 2},
	{"t": "DROP SHOT", "s": "Hold {touch} with {slice}: a soft ball that dies behind the net.", "feed": DEEP, "kind": [T.K.DROP], "key": "slice", "touch": true, "n": 1},
	{"t": "CHIQUITA", "s": "Hold {touch} with {flat}: slow and low, at their feet.", "feed": DEEP, "kind": [T.K.CHIQUITA], "key": "flat", "touch": true, "good": true, "n": 2},
	{"t": "EXIT SAVE", "s": "Follow the arrow out of the side door and play it back before the second bounce: {flat}, {slice} or {lob}.",
		"feed": {"at": Vector3(3.6, 0, 3.6), "from": Vector3(-1, 2.8, -2.6), "to": Vector3(1.8, 0, 5.0), "pace": 18.0, "clr": 0.1, "top": 10.0, "kick": 0.4, "k": T.K.KICK}, "mirror": true, "kind": [T.K.SAVE], "key": "flat", "n": 2},
	{"t": "SAVE FROM THEIR HALF", "s": "Run round the net post: the ball goes where you aim. Aim at the net itself to drive it in.",
		"feed": {"at": Vector3(3.6, 0, 3.0), "from": Vector3(-2.34, 2.8, -3.09), "to": Vector3(1.2, 0, 7.69), "pace": 18.0, "clr": 0.1, "top": 8.48, "kick": 0.864, "k": T.K.KICK}, "mirror": true, "kind": [T.K.SAVE], "key": "lob", "n": 2},
	{"t": "THE SERVE", "s": "Hold {flat} and let go while the white line is in the green.", "serve": true, "at": Vector3(1.6, 0, 7.5), "kind": [T.K.SERVE], "btn": Inp.FLAT, "key": "flat", "good": true, "n": 2},
	{"t": "SPIN SERVE", "s": "Same, with {top}: it curves sideways. Aim wide.", "serve": true, "at": Vector3(1.6, 0, 7.5), "kind": [T.K.SERVE], "btn": Inp.TOP, "key": "top", "good": true, "n": 1},
	{"t": "SLICE SERVE", "s": "Same, with {slice}: short and slow. Aim left or right.", "serve": true, "at": Vector3(1.6, 0, 7.5), "kind": [T.K.SERVE], "btn": Inp.SLICE, "key": "slice", "good": true, "n": 1},
	{"t": "RETURN A SLICE SERVE", "s": "It lands short. Run in early, then hit it any way you like.",
		"feed": {"at": Vector3(2.9, 0, 8.2), "from": Vector3(-1.95, 0.74, -7.05), "to": Vector3(2.7, 0, 3.0), "pace": 9.55, "clr": 0.12, "top": 6.0, "kick": T.SLICE_BOUNCE - 1.0, "k": T.K.SERVE}, "mirror": true, "kind": [T.K.FLAT, T.K.SLICE, T.K.LOB, T.K.BLOCK, T.K.CHIQUITA, T.K.DROP], "key": "flat", "n": 2},
	{"t": "FROM THE BACK", "tac": true, "s": "They own the net: do not drive into their rackets. Lob over them ({lob}) when you have time to prepare. When they crowd the net, a chiquita ({touch} with {flat}) at their feet makes them lift it.",
		"feed": DEEP, "kind": [T.K.LOB, T.K.CHIQUITA], "key": "lob", "n": 2},
	{"t": "LOB YOUR WAY OUT", "tac": true, "s": "After a hard smash or vibora your best drive comes out slower, a lob does not. Let it come off the glass, prepare {lob}, send it over them and be inside your service line before it lands.",
		"feed": {"at": Vector3(0, 0, 8.6), "from": Vector3(-0.4, 2.6, -3.5), "to": Vector3(0.4, 0, 8.0), "pace": 21.0, "clr": 0.18, "top": -3.0, "side": 13.0, "k": T.K.VIBORA}, "kind": [T.K.LOB], "key": "lob", "good": true, "charge": 0.5, "net": true, "n": 2},
	{"t": "WHICH SMASH", "tac": true, "s": "Full arc and green feet: {top}. From 65% it comes back over the net, straight and from 93% over everybody. At an angle it leaves over the side, from 88% near the net to 96% from the back. Less ready: {slice} from 60% of the arc (vibora) still attacks, below that (bandeja) it keeps the net. {flat} is for pace.",
		"feed": HIGH, "kind": [T.K.SMASH, T.K.KICK, T.K.RULO, T.K.BANDEJA, T.K.VIBORA], "key": "flat", "n": 2},
	{"t": "BLOCK OR SWING", "tac": true, "s": "A good smash can only be blocked. The better it is and the closer you are to the net, the shorter the moment: down to one frame. Behind your service line there is more room, a vibora is kinder, and off the glass you can swing freely.",
		"feed": SMASHED, "kind": [T.K.BLOCK, T.K.VOLLEY], "key": "flat", "n": 1},
	{"t": "PUNISH A POOR SMASH", "tac": true, "s": "Under 35% a smash is slow and sits up: be ready with {flat} and volley it back. It only goes back hard if the arc had time to fill. A fast one you can only block.", "feed": POOR, "kind": [T.K.VOLLEY], "key": "flat", "good": true, "charge": 0.25, "n": 2},
	{"t": "PUSH IT BACK", "tac": true, "s": "At your feet near the net, anything hard goes up into their hands. {slice} takes the pace out and pushes it back low, so the net stays yours. It works on drop shots too.",
		"feed": {"at": Vector3(0, 0, 2.7), "from": Vector3(0.2, 0.9, -8), "to": Vector3(0.75, 0, 3.6), "pace": 11.0, "clr": 0.12, "top": 5.0, "k": T.K.CHIQUITA, "dip": true}, "kind": [T.K.SLICE], "key": "slice", "good": true, "n": 2},
	{"t": "POP IT UP", "tac": true, "s": "A great kick smash still going up can only be popped up: slow, any height, any depth. With less than 40% of the arc it goes into the net, so hold {flat} as soon as they hit it, let it bounce, and let go when the ball lights up.",
		"feed": KICKED, "kind": [T.K.LOB], "key": "flat", "charge": T.POP_PREP, "n": 2},
	{"t": "ONE PRESS ONLY", "note": true, "s": "Miss, and you cannot swing for {miss}. Every extra quick press takes {mash} off your next shot, and makes a miss {longer} longer. Return three balls with a single press each.",
		"feed": NETTED, "kind": [T.K.BLOCK, T.K.VOLLEY], "key": "flat", "n": 3},
	{"t": "RUN FIRST, THEN HOLD", "note": true, "s": "While you hold a shot you run at only {slow} of your speed, and a dash takes {dashed} off the arc. So get there first, then prepare.",
		"feed": {"at": Vector3(-2.6, 0, 7.6), "from": Vector3(0, 1, -7), "to": Vector3(2.2, 0, 5.2), "pace": 9.5, "clr": 0.9}, "kind": ANY, "key": "flat", "foot": true, "n": 2},
	{"t": "STAND STILL AS THEY HIT", "note": true, "s": "Stop just before the coach hits. If your feet are still at that moment, you run {split} faster for the next {splitfor} and reach more balls. If you are still running, you get nothing.",
		"feed": DEEP, "kind": ANY, "key": "flat", "mirror": true, "still": true, "n": 2},
	{"t": "HIGH AND LOW BALLS", "note": true, "s": "Met near the floor a shot comes out up to {low} slower, between chest and head up to {high} faster. Go and meet the ball where it is comfortable.",
		"feed": DEEP, "kind": ANY, "key": "flat", "n": 2},
	{"t": "TAKE LOBS EARLY", "note": true, "s": "Let a good lob bounce and your answer is up to {soft} slower. Only a bajada off the glass keeps its speed. So smash it before it lands, or let it come off the glass.",
		"feed": HIGH, "kind": ANY, "key": "flat", "n": 2},
]

const TOSS := 66                 # ticks the coach's ball is up in the air before it is hit: time to get ready
const CALM := 20                 # held this early in a point: from tick 30 everybody turns to the camera, and here they watch the coach

const NICE := ["Clean.", "That's the one.", "Look at you.", "The coach nodded. He never nods.", "Again. Same thing. Lovely.", "Textbook. Tear out the page."]

var spot := Vector3.ZERO         # where to stand for this ball
var drop := Vector3(0.35, 0, 4.7)      # where the pupil wants the lobs to come down
var placed := false
var single := false              # one lesson picked from the list: it goes on until the pupil leaves
var view: MatchView
var hud: Hud
var roll: Roll
var m: MatchSim
var at := -1                     # lesson
var n := 0                       # good ones so far
var phase := "home"              # home, feed, live, after, off
var hit := {}                    # what the pupil did with this ball
var _t := 0                      # tick of the last phase change
var _passed := false
var _still := true
var _landed := false
var _land := Vector3.ZERO
var _run := 0
var _down := 0                  # tick at which the ball lay on the ground
var _misses := 0
var _view0 := 0
var _mark: MeshInstance3D
var _head: Label
var _title: Label
var _text: RichTextLabel
var _dots: Label
var _say: Label
var _foot: Label
var _panel: PanelContainer

func _init(v: MatchView, h: Hud, first := -1) -> void:
	view = v
	hud = h
	single = first >= 0
	at = first

const COURSES := ["HOW TO HIT", "TACTICS", "GOOD TO KNOW"]

static func course(i: int) -> int:
	return 2 if LESSONS[i].has("note") else int(LESSONS[i].has("tac"))

## Where a course starts, or the end of the list.
static func first_of(c: int) -> int:
	for i in LESSONS.size():
		if course(i) == c:
			return i
	return LESSONS.size()

## "THE X4 CHALLENGE" as "The X4 Challenge".
static func title(i: int) -> String:
	return str(LESSONS[i].t).capitalize().replace("X 4", "X4").replace("X 3", "X3")

## The numbers in the notes, straight from the rules.
static func facts() -> Dictionary:
	var pc := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
	return {"miss": "%.1f s" % (T.MISS_REC * T.DT), "mash": pc.call(T.MASH), "longer": "%.2f s" % (T.MASH_REC * T.DT), "slow": pc.call(T.CHARGE_SLOW), "dashed": pc.call(T.DASH_COST), "split": pc.call(T.SPLIT_BOOST - 1.0),
		"splitfor": "%.1f s" % (T.SPLIT_T * T.DT), "low": pc.call(T.LOW[2]), "high": pc.call(T.HIGH[2]), "soft": pc.call(T.LOB_SOFT)}

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_panel = UI.panel(0.88, 24)
	_panel.position = Vector2(32, 28)
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_panel)
	var box := UI.vbox(6)
	box.custom_minimum_size.x = 500
	_panel.add_child(box)
	_head = UI.label("", 21, UI.MINT, 700, 90)
	_title = UI.label("", 46, UI.CREAM, 800, 78)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_text.custom_minimum_size.x = 500
	_text.add_theme_font_override("normal_font", UI.font(500, 92))
	_text.add_theme_font_override("bold_font", UI.font(800, 88))
	_text.add_theme_font_size_override("normal_font_size", 25)
	_text.add_theme_font_size_override("bold_font_size", 25)
	_text.add_theme_color_override("default_color", UI.CREAM)
	_dots = UI.label("", 30, UI.LEMON, 700)
	_say = UI.label("", 25, UI.LEMON, 700, 88)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.custom_minimum_size = Vector2(500, 64)
	_foot = UI.label("", 20, UI.DIM, 500, 90)
	for c: Control in [_head, _title, _text, _dots, _say, _foot]:
		box.add_child(c)
	roll = Net.roll
	m = roll.sim
	m.replays = false
	roll._bots = [false, false, false, false]
	Net.local_input = _input_now
	hud.lesson = true
	view.teach = true
	view.happened.connect(_on)
	view.who[2].name = "Coach"
	view.tags[2].text = "Coach"
	_mark = view.fx._quad(1.0, "land")
	_mark.visible = false
	_go(_start(at))

## Jump to one lesson from the list, or -1 and -2 to start a course over.
func pick(i: int) -> void:
	single = i >= 0
	at = -1
	_go(_start(i))

## -1 is the first course from its beginning, -2 the tactics.
func _start(i: int) -> int:
	return i if i >= 0 else first_of(-1 - i)

func _exit_tree() -> void:
	hud.lesson = false
	view.teach = false
	view.areas = MatchView.Areas.SMASH
	view.aim_fixed = false
	Net.local_input = view.controls.sample
	if is_instance_valid(_mark):
		_mark.queue_free()

func _key(k: String) -> String:
	var pad := view.controls.pad
	if Binds.ACTIONS.has(k):
		return Binds.text(k, pad)
	return Binds.move_text() if k == "move" and not pad else KEY[k][int(pad)]

func _go(i: int) -> void:
	if single:
		i = posmod(i, LESSONS.size())
	if i >= LESSONS.size() or not single and at == i - 1 and course(i) != course(at):      # a course ends where the next begins
		_finish()
		return
	at = maxi(i, 0)
	n = 0
	_run = 0
	_misses = 0
	_view0 = Opt.view
	_say.text = ""
	placed = false
	_phase("place" if single and LESSONS[at].get("feed", {}) == HIGH else ("home" if LESSONS[at].has("kind") else "live"))

## The feed of this lesson, moved to where the pupil asked for it. They start in front of it, as after a real lob.
func _feed_of(l: Dictionary) -> Dictionary:
	if not placed:
		if l.has("moves"):
			var by: Vector3 = l.moves[n % l.moves.size()]
			var g: Dictionary = l.feed.duplicate()
			g.at += Vector3(by.x * 0.85, 0, by.z)      # met before it is all the way over there
			g.to += by
			return g
		if not l.get("mirror", false) or n % 2 == 0:
			return l.feed
		var o: Dictionary = l.feed.duplicate()
		for k: String in ["at", "from", "to"]:
			o[k] = Vector3(-o[k].x, o[k].y, o[k].z)
		return o
	var f: Dictionary = l.feed.duplicate()
	f.to = drop
	f.at = Vector3(drop.x * 0.6, 0, clampf(drop.z - 2.6, 1.6, 6.0))
	return f

## Point at the own half and click, or move the circle with the left stick.
func _choose() -> void:
	if view.controls.pad:
		var pads := Input.get_connected_joypads()
		if pads.size() > 0:
			var v := Vector2(Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_X), Input.get_joy_axis(pads[0], JOY_AXIS_LEFT_Y))
			if v.length() > 0.2:
				drop += Vector3(v.x, 0, v.y) * 6.0 * get_process_delta_time()
	else:
		var o := view.cam.project_ray_origin(get_viewport().get_mouse_position())
		var d := view.cam.project_ray_normal(get_viewport().get_mouse_position())
		if d.y < -0.001:
			drop = o - d * (o.y / d.y)
	drop = Vector3(clampf(drop.x, -4.2, 4.2), 0, clampf(drop.z, 3.2, 8.8))
	_marker(drop, 1.6)

func _phase(p: String) -> void:
	phase = p
	_t = m.tick

func _finish() -> void:
	at = LESSONS.size()
	_phase("off")
	_mark.visible = false
	_panel.visible = false
	hud.call_out("GRADUATED", "The rest is sweat. Go and ruin a friendship.", UI.LEMON)
	Sfx.ui("match_win", -4.0)
	Sfx.crowd("roar", 0.0)
	view.arena.cheer(1.0)
	view.fx.burst("confetti", Vector3(0, 6, 5), Vector3.DOWN)
	get_tree().create_timer(4.0).timeout.connect(func() -> void: if is_inside_tree(): done.emit())

## While the coach waits, the pupil jogs back to the mark on their own.
func _input_now() -> int:
	if phase == "home" and not LESSONS[at].has("run"):
		var d := _home() - m.pl[0].p
		return Inp.pack(Vector2(d.x, d.z) * 3.0 if d.length() > 0.12 else Vector2.ZERO, view.controls.aim, 0)
	return view.controls.sample()

func _home() -> Vector3:
	var l: Dictionary = LESSONS[at]
	return _feed_of(l).at if l.has("feed") else l.at

func _process(_dt: float) -> void:
	if Net.roll != roll:             # left through the menu
		queue_free()
		return
	visible = not roll.paused
	var coach := m.pl[2]                 # nobody plays him, so nobody takes him out of his swing
	if coach.st == Pl.SWING and m.tick - coach.hit_at > T.RECOVER_BIG + 6:
		coach.st = Pl.IDLE
	if phase == "off":
		_hold()
		return
	var l: Dictionary = LESSONS[at]
	var since := m.tick - _t
	_draw_text(l)
	_mark.visible = false
	view.areas = MatchView.Areas.NEVER if l.has("zone") else MatchView.Areas.SMASH if not l.has("area") else MatchView.Areas.ALWAYS if phase != "live" or hit.is_empty() else MatchView.Areas.HOLD      # still only while the ball is in the air
	match phase:
		"place":
			_hold()
			_choose()
		"home":
			_hold()
			var q := m.pl[0]
			if since > 100 or absf(q.p.x) > T.half_w and since > 20:
				_put(0, _home())
			if q.p.distance_to(_home()) < 0.35 and since > 30:
				if l.has("feed"):
					_wind_up(_feed_of(l))
				elif l.has("serve"):
					_serve()
				else:
					_phase("live")
		"feed":
			_hold()
			var c := m.pl[2]
			if since >= TOSS - 12 and c.st != Pl.SWING:
				c.st = Pl.SWING
				c.t = 0
				c.hit_at = _t + TOSS
			if since >= TOSS:
				_feed(_feed_of(l))
		"live":
			if l.has("run"):
				_hold()
				var to: Vector3 = l.run[_run]
				_marker(to, 1.3, true)
				if m.pl[0].p.distance_to(to) < 0.8 and (_run < 2 or m.pl[0].dash_cd > 0):
					_run += 1
					Sfx.ui("perfect", -10.0, 0.9 + 0.12 * _run)
					if _run == l.run.size():
						_pass()
				elif _run == 2 and m.pl[0].p.distance_to(to) < 0.8:
					_say.text = "You walked. Step away and come back with %s." % _key("dash")
			elif l.has("cam"):
				_hold()
				if Opt.view != _view0:
					_pass()
			elif l.has("serve"):
				m.pt = mini(m.pt, 60 if m.ph == MatchSim.Ph.SERVE else 100)
				m.faults = 0
			if l.has("foot") and hit.is_empty() and m.ph == MatchSim.Ph.RALLY:
				_marker(spot, 1.1, true)
			if l.has("zone"):
				_marker(_zone(l), 1.6 if l.has("out") else 3.4)
			if l.has("out"):
				view.fx.land.visible = false      # the green circle is enough
				if T.K.JUMP in l.kind and hit.is_empty():
					_marker(_under(), 1.1, true)
		"watch":                      # until the ball has come down, wherever that is
			if m.ph == MatchSim.Ph.POINT:
				m.pt = mini(m.pt, CALM)
			if _down == 0 and m.ph != MatchSim.Ph.RALLY and (m.ball.p.y < 0.15 or m.ph != MatchSim.Ph.POINT):
				_down = m.tick
			if _down > 0 and m.tick - _down > 45 or since > 480:
				_phase("after")
		"after":
			_hold()
			var through := _passed and not single and n >= int(l.get("n", 1))
			if since > (70 if through else 25):
				if through:
					_go(at + 1)
				else:
					_run = 0
					_view0 = Opt.view
					_phase("home" if l.has("kind") else "live")

func _zone(l: Dictionary) -> Vector3:
	return l.zone[n % l.zone.size()]

## Between balls the match stands in "point over", which lets people run but not swing, and never moves on.
func _hold() -> void:
	if m.ph != MatchSim.Ph.POINT:
		m.ph = MatchSim.Ph.POINT
		m.pt = 0
		m.winner = -1
		m.ball.v = Vector3.ZERO
		m.ball.p = Vector3(0, 0.1, -45)        # out of sight
	m.pt = mini(m.pt, CALM)

func _put(i: int, p: Vector3) -> void:
	m.pl[i].p = p
	m.pl[i].v = Vector3.ZERO
	roll.prev_pl[i] = p

## Where to stand to win the point with a jump: in the way of the ball, right at the net.
func _under() -> Vector3:
	var js := m.jump_spot(0)
	return Vector3(js[3].x if js[0] >= 0 else 0.7, 0, 0.7)

func _marker(p: Vector3, size_: float, feet := false) -> void:
	_mark.visible = true
	_mark.position = Vector3(p.x, 0.016, p.z)
	_mark.scale = Vector3.ONE * size_ * (1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.006))
	var mt := _mark.material_override as ShaderMaterial
	mt.set_shader_parameter("mode", 2)
	mt.set_shader_parameter("col", UI.CREAM if feet and m.pl[0].p.distance_to(p) > T.LIT and (m.cue(0).x < 1.0 or m.pl[0].p.distance_to(p) > T.REACH) else UI.MINT)      # it lights up under you
	mt.set_shader_parameter("amount", 1.0)

func _wind_up(f: Dictionary) -> void:
	var q := m.pl[2]
	var b: Vector3 = f.from
	_put(2, Vector3(b.x + T.LAT, 0, b.z - T.FWD))
	q.over = b.y > T.OVER_MIN
	q.side = 1
	q.charge = 0.4
	q.b = {T.K.LOB: Inp.LOB, T.K.KICK: Inp.TOP, T.K.RULO: Inp.TOP, T.K.SERVE: Inp.SLICE}.get(f.get("k", T.K.FLAT), Inp.FLAT)
	q.hx = b.x; q.hy = b.y; q.hz = b.z
	q.st = Pl.IDLE
	q.hit_at = 0
	var t := TOSS * T.DT                       # tossed so that it is back down at b when it is hit
	var hand := minf(b.y, 1.1)
	m.ball.p = Vector3(b.x, hand, b.z)
	m.ball.v = Vector3(0, (b.y - hand) / t + 0.5 * T.G * t, 0)
	m.ball.s = Vector3.ZERO
	m.ball.kick = 0.0
	m.traj += 1
	roll.prev_ball = m.ball.p
	_phase("feed")

func _feed(f: Dictionary) -> void:
	hit = {}
	_landed = false
	_passed = false
	m.ph = MatchSim.Ph.RALLY
	m.pt = 0
	m.last_team = 1
	m.last_slot = 2
	m.last_kind = f.get("k", T.K.FLAT)
	m.bite = f.get("bite", 0.7)
	m.dip = f.get("dip", false)
	m.sure = false
	m.rally = 2
	m.bounces = 0
	m.exited = 0
	m.walled = false
	m.crossed = false
	m.cord = false
	m.is_serve = false
	m.must_bounce = false
	m.winner = -1
	m.hot = 0
	m.traj += 1
	m.ball.p = f.from
	var pace: float = f.get("pace", 0.0)
	var r: Array
	if f.has("lob"):                 # a real one, as good as this
		pace = (f.to - f.from).length() / MatchSim.lob_air(f.lob)
		r = Shots.solve(f.from, f.to, lerpf(T.SHOT[T.K.LOB][2], T.tune.lob_top, f.lob), 0.0, pace, T.SHOT[T.K.LOB][4])
	else:
		r = Shots.solve(f.from, f.to, f.get("top", 0.0), f.get("side", 0.0), pace, f.clr)
	m.ball.v = r[0]
	m.ball.s = r[1]
	m.ball.kick = T.LOB_BOUNCE if f.has("lob") else float(f.get("kick", 0.0))
	m.ball.tired = false
	m.attack = MatchSim.pressing(r[0].length(), absf(f.from.z))
	m.pl[0].need = MatchSim.prep_time(m.last_kind, m.ball.p, m.ball.v, m.pl[0].p)
	_still = m.pl[0].v.length() < 1.6      # as in a match, see _hit
	m.pl[0].split = T.SPLIT_T if _still else 0
	for k in 150:
		var b := m.path_at(k)
		if b.z > f.at.z - T.FWD:
			spot = Vector3(b.x - T.LAT, 0, b.z + T.FWD)
			break
	roll.prev_ball = m.ball.p
	roll.events.append({"type": "hit", "tick": m.tick, "slot": 2, "kind": m.last_kind, "err": 0, "perfect": false, "power": pace, "btn": m.pl[2].b, "charge": 0.4, "q": 1.0, "foot": 1.0, "exact": false,
		"heat": 0.0, "p": f.from, "wall": false, "over": m.pl[2].over, "side": 1})
	_phase("live")

func _serve() -> void:
	hit = {}
	_landed = false
	_passed = false
	m.srv_team = 0
	m.faults = 0
	m.is_serve = false
	m.winner = -1
	_put(2, Vector3(-2.9, 0, -8.2))
	m.ph = MatchSim.Ph.SERVE
	m.pt = 0
	_phase("live")

# ------------------------------------------------------------------ what the pupil did

func _on(e: Dictionary) -> void:
	if phase != "live":
		return
	var l: Dictionary = LESSONS[at]
	if not l.has("kind"):
		return
	match e.type:
		"hit":
			if e.slot == 0:
				hit = e
				var bad := _fault_in(l, e)
				if bad != "":
					_miss(bad)
		"ball":
			if e.hit in [Ball.NET, Ball.CORD] and not hit.is_empty() and not _landed:
				hit["netted"] = true
			if e.hit == Ball.FLOOR and not hit.is_empty() and not _landed and phase == "live":
				_landed = true
				_land = e.p
				if not l.has("out") or e.p.z > 0.0 or not Ball.inside(e.p):
					_judge(l, e.p)
		"exit":
			if l.has("out") and _landed and phase == "live":
				if e.kind == (1 if l.has("side") else 2):
					_pass()
				else:
					_miss("Over the side: that is an x3. Aim straighter." if e.kind == 1 else "Over the back wall. Nice, but this one is about the side.")
		"fault":
			_miss("Fault. " + ("You let go late, that makes it long." if hit.get("err", 0) < -T.SERVE_OK else "Into the box diagonally across, and over the net first."))
		"point":
			if hit.is_empty():
				_miss("You were still running when the coach hit. Stop just before, then go." if l.has("still") and not _still else "Missed it. " + ("Wait right at the net, in its way, and let go when the ring closes." if T.K.JUMP in l.kind else "Stand one step to the side of the ball, then press %s." % _key(l.key)))
			elif not _landed:
				_miss("Out. " + _why_out())
			elif l.has("out"):
				_miss(_why_in(l))

## Why a smash that landed well did not leave over the wall it should have.
func _why_in(l: Dictionary) -> String:
	if l.has("side") and T.K.KICK in l.kind:
		if hit.grade < hit.need:
			return "Only %d%%, from here it takes %d%%. %s" % [floori(hit.grade * 100.0), ceili(hit.need * 100.0), "The spot cost %d%%: aim for the green at the side." % roundi(hit.cost * 100.0) if hit.cost > 0.03 else "Fill the arc, and both feet on the marker."]
		return "Strong enough, but into the side glass. Aim a little straighter." if hit.corner else "Strong enough, but too straight. Aim a little wider."
	if T.K.JUMP in l.kind:
		return "Only a touch: " + ("get to the marker, within 1.5 m of the net." if hit.foot < 1.0 else "you let go %d ms %s." % [roundi(absi(hit.err) * 16.67), "early" if hit.err > 0 else "late"] if hit.err != 0 else "almost.")
	if hit.stand > T.X4_FROM or hit.far_net > 0.08:
		return "Too far from the net. Get right up to it, then tap it down."
	if hit.aimed > T.X4_DEEP:
		return "Too deep. Right under you, into the green circle just behind the net."
	if absf(_land.x) > 2.0:
		return "Too wide. Straight ahead is the shortest way out."
	return "Good spot, but only %d%%. It takes %d%%: the arc full and both feet on the marker." % [roundi(hit.grade * 100.0), roundi(T.X4_NEED * 100.0)]

## The tutorial always lights the ball, also for those who switched it off.
func _cue() -> String:
	return "the ball lights up"

func _fault_in(l: Dictionary, e: Dictionary) -> String:
	if l.has("still") and not _still:
		return "You were still running when the coach hit. Stop just before, then go."
	if e.get("mash", 0) > 0:
		return "One press only. Every extra one within half a second spoils the shot."
	if e.get("beaten", false):
		return "%s by %d ms. A real smash wants the exact moment." % ["Early" if e.err > 0 else "Late", roundi(absi(e.err) * 16.67)] if e.err != 0 else "Right moment, wrong spot. Stand one step beside it."
	if e.kind in l.kind and l.has("btn") and not e.btn & int(l.btn):
		return "That was a %s. This one is with %s." % [MatchView.shot_name(e.kind, e.btn).to_lower(), _key(l.key)]
	if e.kind not in l.kind:
		if T.K.JUMP in l.kind:
			return "Too early. Let it bounce and come back off your glass, then jump right at the net."
		if T.K.RULO in l.kind and e.kind == T.K.KICK:
			return "That was a kick smash. Aim wider and shorter: at the side fence, not at the glass."
		if T.K.BAJADA in l.kind and e.kind == T.K.FLAT:
			return "That was a drive: too low. Let go a little sooner, while the ball is still above your head."
		if T.K.VOLLEY in l.kind and e.kind == T.K.BLOCK:
			return "That was a tap. Hold it a little before the ball arrives."
		if T.K.BLOCK in l.kind and e.kind == T.K.VOLLEY:
			return "That was a volley. Only a short tap for this one."
		if e.kind == T.K.BLOCK:
			return "That was only a tap. Hold %s earlier." % _key(l.key)
		var also := "%s + " % _key("touch") if l.has("touch") else ""
		return "That was a %s. Try it with %s%s." % [T.K_NAME[e.kind].to_lower(), also, _key(l.key)]
	if l.get("wall", false) and not e.wall:
		return "Too soon. Let it reach the glass first."
	if l.has("serve"):
		return "" if e.perfect or not l.get("good", false) or e.err < 0 else "Early: the line was not in the green yet."
	if l.get("good", false) and e.err + T.LEAD > T.OPEN + 1:
		return "Too soon. Wait until the ball lights up."
	if l.get("good", false) and e.err + T.LEAD < T.LEAD_MIN:
		return "Too late, it was past you. Let go while it is lit."
	if l.get("perfect", false) and not e.perfect and e.foot > T.FOOT_OK:
		if e.load > 0.97:
			return "Good, but not perfect: fully prepared, but a step off the spot."
		return "Good, but not perfect. Hold earlier."
	if e.foot < 1.0 if l.has("foot") else l.get("good", false) and e.foot <= T.FOOT_OK:
		return "From the wrong spot. Stand one step beside the ball before you swing."
	if e.load < float(l.get("charge", 0.0)) and m.pl[0].lost > 0:
		return "You dashed while holding, that cost 40% of the arc. Dash first, then hold."
	if e.load < float(l.get("charge", 0.0)):
		return "Not prepared enough. Press earlier and keep holding."
	return ""

func _why_out() -> String:
	return "Aim shorter." if not hit.exact or absi(hit.err) <= T.GOOD else ("You let go early." if hit.err > 0 else "You let go late.")

func _judge(l: Dictionary, p: Vector3) -> void:
	if p.z > 0.0:
		_miss("Into the net. " + ("Aim a little deeper." if not hit.exact or absi(hit.err) <= T.GOOD else _why_out()))
	elif l.has("serve") and hit.err < -T.SERVE_OK:
		_miss("Late: the line was past the green. That makes it long.")
	elif not Ball.inside(p):
		_miss("Out. " + _why_out())
	elif l.has("net") and m.pl[0].p.z > T.SERVICE:
		_miss("Good lob, but you stayed at the back. Hit it, then run to the net at once.")
	elif l.has("zone") and Vector2(p.x - _zone(l).x, p.z - _zone(l).z).length() > 1.9:
		_miss("In, but %s. Point at the green circle before you let go." % ("too short" if p.z > _zone(l).z + 1.2 else ("too deep" if p.z < _zone(l).z - 1.2 else "the wrong side")))
	elif l.get("area", 1) == 0 and _off_green(p) != "":
		_miss(_off_green(p))
	elif l.has("area") and hit.grade < T.tune.kick_high:
		_pass()
		_say.text = "Right spot. %d%% comes home low, from 93%% nobody reaches it." % roundi(hit.grade * 100.0)
	else:
		_pass()

## What is wrong with this landing spot for a kick smash that should come home over everybody. Nothing if a perfect one from there does.
func _off_green(p: Vector3) -> String:
	var from := Vector2(hit.p.z, hit.p.x)
	var to := Vector2(p.x, -p.z)
	if [Vector2.ZERO, Vector2(0.2, 0), Vector2(-0.2, 0), Vector2(0, 0.2), Vector2(0, -0.2)].any(func(o: Vector2) -> bool: return MatchSim.kick_keeps(from.x, from.y, to + o)[1] == 0):
		return ""
	var e := MatchSim.kick_edges(from.x, from.y)
	if to.x < e[2].x + e[2].y * (to.y - 7.0):
		return "Not in the green straight ahead: aim more to the right."
	if to.x > e[3].x + e[3].y * (to.y - 7.0):
		return "Not in the green straight ahead: aim more to the left."
	return "In the dark: too %s from here." % ("short" if to.y < MatchSim.kick_best(from.x) else "deep")

func _pass() -> void:
	_passed = true
	n += 1
	_misses = 0
	_say.add_theme_color_override("font_color", UI.MINT)
	_say.text = "Perfect." if hit.get("perfect", false) and LESSONS[at].has("feed") else NICE[(at + n) % NICE.size()]
	Sfx.ui("point_win", -6.0)
	_phase("after") if not LESSONS[at].has("kind") else _later()

func _miss(why: String) -> void:
	_passed = false
	_misses += 1
	_say.add_theme_color_override("font_color", UI.CORAL)
	_say.text = why + ("  %s skips this one." % _key("skip") if _misses >= 4 else "")
	_later()

## Let the ball finish its flight before the next one: smashes are fun to watch.
func _later() -> void:
	_phase("watch")
	_down = 0

func _draw_text(l: Dictionary) -> void:
	var c := course(at)
	_head.text = "%s   %d / %d" % [COURSES[c], at + 1 - first_of(c), first_of(c + 1) - first_of(c)]
	_title.text = l.t
	var s: String = l.s.replace("{go}", _cue())
	for k: String in KEY.keys() + Binds.ACTIONS.keys():
		s = s.replace("{%s}" % k, "[b][color=#ffd43d]%s[/color][/b]" % _key(k))
	var num := facts() if l.has("note") else {}
	for k: String in num:
		s = s.replace("{%s}" % k, "[b]%s[/b]" % num[k])
	if _text.text != s:
		_text.text = s
	var need: int = l.run.size() if l.has("run") else int(l.get("n", 1))
	var have := _run if l.has("run") else n
	_dots.text = "●".repeat(have) + "○".repeat(maxi(0, need - have)) if not single or l.has("run") else "%d good" % n
	_foot.text = "%s next lesson%s     %s menu" % [_key("skip"), "" if view.controls.pad else "     P previous", "Start" if view.controls.pad else "Esc"]
	if single:
		_foot.text = _foot.text.replace("menu", "all lessons")
		if l.get("feed", {}) == HIGH:
			_foot.text = "%s move the lob     " % _key("place") + _foot.text
	if phase == "place":
		_say.add_theme_color_override("font_color", UI.LEMON)
		_say.text = "Where should the lobs come down? %s." % ("Move the circle with the left stick, then press A" if view.controls.pad else "Click on your half of the court")

func _unhandled_input(e: InputEvent) -> void:
	if not visible or phase == "off":
		return
	if phase == "place" and (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_A):
		if e is InputEventMouseButton:
			view.controls.pad = false
			_choose()
		placed = true
		_say.text = ""
		Sfx.ui("ui_move")
		_phase("home")
		get_viewport().set_input_as_handled()
		return
	if single and phase != "place" and LESSONS[at].get("feed", {}) == HIGH and (e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_R or e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_LEFT_STICK):
		Sfx.ui("ui_move")
		_phase("place")
		return
	var pad: bool = e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_BACK
	if pad or e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_N:
		Sfx.ui("ui_move")
		_go(at + 1)
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_P:
		Sfx.ui("ui_back")
		_go(at - 1)
