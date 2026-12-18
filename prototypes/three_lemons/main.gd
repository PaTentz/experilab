extends Control
## THREE LEMONS: the screen. The rules live in rules/ (TLMachine); this only shows a spin's result
## step by step (reels stop, each reaction, each line).
## Space spin (again: skill stop) · Up/Down bet · click a symbol to HOLD it · G double or poo · A auto ·
## F turbo · F1 help · Tab hide the info panel · Esc menu. The gambling hooks (pot, frenzy, pigeon, due-o-meter, fever, gamble,
## ranks, save) come from TLMachine; this file only dresses them up.

## PLAYING ON A REAL WALLET (a host game's money, no conversion: 1 = 1).
## The host sets `wallet` before adding this scene, connects `closed`, and pauses its own world:
##     var slot := preload("res://.../three_lemons.tscn").instantiate()
##     slot.wallet = my_wallet        # any object with get_money() -> int and set_money(int)
##     slot.closed.connect(func(): slot.queue_free(); get_tree().paused = false)
##     get_tree().paused = true
##     add_child(slot)                # the slot keeps running while the tree is paused
## The money display IS the wallet: a bet leaves it and a win enters it the moment the rules decide,
## so there is nothing to cash out and nothing to lose by walking away. Optional: currency_name().
## On a wallet nothing makes money from nothing: Grandma doesn't lend, no pension, no welcome-back gift.
signal closed
var wallet: Object = null
var _wallet_last := 0  # what the wallet was last told

const CELL := 140
const GRID_POS := Vector2(190, 214)
## Effects, not symbols: these fly about without the sticker outline the symbols wear everywhere.
const EFFECT_GLYPHS := ["boom", "dash", "sneeze", "sparkles", "skull"]
const REEL := Color("dccba6")  # the parchment of the reel strips: darker than white so pale symbols still read
const ICON_POS := Vector2(16, 19)
const ICON := 102
## Symbols worth getting excited about when the first two reels line them up.
const TEASE := [&"lemon", &"seven", &"grandma"]
const MENU_SCENE := "res://prototypes/menu.tscn"
const BG := Color("1b1426")
const PANEL := Color("2a2038")
const GOLD := Color("ffd23f")
const TEXT := Color("f4eefc")
const DIM := Color("a99bbf")
const RED := Color("ff4d6d")
const GREEN := Color("6ee7a0")

const SOUND := {"fart": "fart", "flush": "flush", "boom": "boom", "defused": "cry", "cat": "crunch", "pigeon": "splat", "spread": "splat", "clown": "honk", "mirror": "ding",
	"unwrap": "ding", "fire": "boom", "wish": "bell", "teeth": "crunch", "croc": "crunch", "steal": "slide", "breed": "plop", "clog": "honk", "sneeze": "honk", "stand": "crunch"}
## Each game's cabinet colour and neon, and each event's cabinet colour.
const JUNK_TIP := "JUNK fills the reels (where an old fruit machine has empty gaps). 3 of the SAME junk on a line pay x1: your bet back. Grandma doesn't count as junk. Junk never reacts, and when something gets blown up, flushed or eaten, junk drops into the hole."
const LINES_TIP := "The 5 lines: 3 rows and 2 diagonals. 3 in a line pays."
const GAME_COL := {"classic": Color("5c0d18"), "birthday": Color("6b1450"), "sewer": Color("1f3a1c"), "vip": Color("1c1608")}
const GAME_NEON := {"classic": Color("ff3fa4"), "birthday": Color("ff7ac8"), "sewer": Color("7dff6e"), "vip": Color("ffd23f")}
const GAME_SHORT := {"classic": "LEMONS", "birthday": "BIRTHDAY", "sewer": "SEWER", "vip": "VIP"}
const EVENT_COL := {"happy": Color("7a4a00"), "dark": Color("0a0a12"), "flock": Color("3a3a46"), "cold": Color("1d4a5c"), "granny": Color("4a2a5c"), "inspector": Color("2b2b2b")}
const DARK_SHADER := """
shader_type canvas_item;
uniform vec2 hole = vec2(0.5, 0.5);
uniform vec2 screen = vec2(1280.0, 720.0);
void fragment() {
	float d = length((SCREEN_UV - hole) * screen);
	COLOR = vec4(0.0, 0.0, 0.03, smoothstep(90.0, 150.0, d) * 0.94);
}
"""
## The reel window as an old CRT tube: bulged glass, RGB fringe at the edges, scanlines, a phosphor
## mask, a slow rolling band, dark rounded corners and a glare from the top-left. It re-draws what is
## under it (reels, lines, wheel); banners and popups sit above it and stay sharp. `strength` is 1 when
## effects are LOUD, lower when CALM (and no flicker).
## THE SCREEN FILTER (owner, 2026-12-11: "a whole screen filter, it seems too plain to feel like a
## game"). One pass over everything, popups and overlays included: soft scanlines that fade on bright
## pixels (text stays readable), a faint colour fringe toward the edges, a glow on bright things, a
## punchier grade, moving grain, and a vignette with rounded tube corners. It never bends the picture,
## so clicks land where they look. `amt` is 1 LOUD, lower CALM.
const SCREEN_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amt = 1.0;
uniform float tube = 1.0;  // the reels' CRT look over the WHOLE screen, flat (no curved glass); owner picked full, 2026-12-11
uniform vec2 px = vec2(1280.0, 720.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - 0.5;
	float r2 = dot(d, d);
	// colour fringe: red and blue drift apart toward the edges (at most ~1.5 px)
	vec2 off = d * r2 * 6.0 / px * amt;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	// glow: a blurred copy of the bright parts added back
	vec3 blur = textureLod(screen_tex, uv, 3.0).rgb * 0.5 + textureLod(screen_tex, uv, 4.5).rgb * 0.5;
	float bl = max(max(blur.r, blur.g), blur.b);
	// only the brightest things glow (bloom threshold near white, soft knee, as Unity/Unreal advise):
	// it used to start at 0.45, so the cream reel paper glowed and washed out what sits on it (2026-12-12)
	col += blur * smoothstep(0.80, 1.0, bl) * 0.32 * amt;
	// grade: a touch more contrast and colour
	float luma = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(luma), col, 1.0 + 0.14 * amt);
	col = mix(col, col * col * (3.0 - 2.0 * col), 0.18 * amt);
	// scanlines: every other screen row a little darker, less so on bright pixels
	float line = 0.5 + 0.5 * cos(FRAGCOORD.y * 3.14159);
	luma = dot(col, vec3(0.299, 0.587, 0.114));
	col *= 1.0 - 0.13 * amt * (1.0 - tube) * line * (1.0 - smoothstep(0.35, 0.95, luma));
	if (tube > 0.0) {
		// the reels' tube, everywhere: bright things bloom, 3-px scanlines and an RGB phosphor mask
		// (both fade on bright pixels so text stays readable), a bright band rolling down, a flicker,
		// glare up-left. Flat: the picture never bends, so clicks land where they look.
		vec3 glow = textureLod(screen_tex, uv, 3.0).rgb * 0.6 + textureLod(screen_tex, uv, 4.5).rgb * 0.4;
		float gm = max(max(glow.r, glow.g), glow.b);
		col += glow * smoothstep(0.82, 1.0, gm) * 0.14 * tube * amt;  // brightest things only
		float fade = 1.0 - 0.7 * clamp(luma, 0.0, 1.0);
		float sl = 0.5 + 0.5 * cos(FRAGCOORD.y * 6.2832 / 3.0);
		col *= 1.0 - 0.24 * tube * amt * fade * sl;
		float mx = mod(floor(FRAGCOORD.x), 3.0);
		float mm = 1.0 - 0.10 * tube * amt * fade;
		col *= vec3(mx == 0.0 ? 1.0 : mm, mx == 1.0 ? 1.0 : mm, mx == 2.0 ? 1.0 : mm);
		col *= 1.0 + 0.10 * tube * amt;  // what the lines and dots take away, given back
		float band = smoothstep(0.0, 0.06, 0.06 - abs(fract(uv.y - TIME * 0.09) - 0.5));
		col += 0.03 * tube * amt * band;
		col *= 1.0 - 0.012 * tube * amt * (0.5 + 0.5 * sin(TIME * 59.0));
		col += smoothstep(0.6, 0.0, length((uv - vec2(0.12, 0.08)) * vec2(1.6, 1.0))) * 0.06 * tube * amt;
	}
	// grain
	col += (hash(FRAGCOORD.xy + fract(TIME * 7.13) * 91.0) - 0.5) * 0.035 * amt;
	// vignette and the tube's rounded corners
	col *= 1.0 - smoothstep(0.16, 0.62, r2 * 1.6) * 0.42 * amt;
	vec2 q = abs(d) * 2.0;
	vec2 cr = max(q - (1.0 - vec2(0.035 * px.y / px.x, 0.035)), 0.0) / vec2(0.035 * px.y / px.x, 0.035);
	float corner = smoothstep(0.85, 1.0, length(cr));
	col = mix(col, vec3(0.0), corner * min(1.0, amt * 1.5));
	COLOR = vec4(col, 1.0);
}
"""

## The light on one reel drum. A drum rolls DOWN, so its curve is shaded top to bottom (soft: every
## row must read, the middle one isn't special); it sits in its own slot, so its sides darken too
## (each reel reads as its own lit column); the light comes from the top-left like everything else.
var _drum_sh: Shader
func _drum_shader() -> Shader:
	if _drum_sh == null:
		_drum_sh = Shader.new()
		_drum_sh.code = DRUM_SHADER
	return _drum_sh


const DRUM_SHADER = """
shader_type canvas_item;
uniform float row = 0.0;  // which of the drum's 3 rows this piece is: the light sits behind each symbol (owner, 2026-12-12)
void fragment() {
	vec2 u = vec2(UV.x, (row + UV.y) / 3.0);
	// the curve: the top and bottom roll away from you (the bottom more, the light is above)
	float curve = smoothstep(0.24, 0.0, u.y) * 0.34 + smoothstep(0.74, 1.0, u.y) * 0.44;  // bolder now the light sits behind the symbols  // (owner, twice: the light reaches further up and down; only a thin rim stays dark)
	// the slot: the sides fall into shadow (the right more, the light is on the left)
	float sides = smoothstep(0.26, 0.0, u.x) * 0.20 + smoothstep(0.70, 1.0, u.x) * 0.36;
	float dark = 1.0 - (1.0 - curve) * (1.0 - sides);
	// the lamp's soft sheen, upper left of the drum's face
	float sheen = exp(-pow((u.x - 0.34) / 0.20, 2.0)) * exp(-pow((u.y - 0.45) / 0.55, 2.0)) * 0.07;  // soft: the paper stays under white, so effects can outshine it
	vec4 shadow = vec4(0.10, 0.04, 0.0, dark);
	vec4 light = vec4(1.0, 0.96, 0.86, sheen);
	COLOR = dark > sheen ? shadow : light;
}
"""


const CRT_SHADER := """
shader_type canvas_item;
// A CRT that EMITS light: it must read brighter than the painted cabinet around it. Scanlines and the
// phosphor mask fade on bright pixels (as tuned CRT shaders do), a bloom lets bright parts glow, and
// a small boost and saturation make up for what the effects take away. Tuned with tests/crt_compare.gd.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 1.0;
uniform float flicker = 1.0;
uniform vec2 px = vec2(452.0, 432.0);
uniform vec2 head = vec2(0.0);
uniform float sweep = -1.0;
uniform float curve = 0.06;
uniform float fringe = 0.0012;
uniform float scan = 0.03;  // low: the whole-screen filter draws the tube's lines over the reels too (one screen, not two)
uniform float mask = 0.0;
uniform float adaptive = 1.0;
uniform float vig = 0.2;
uniform float boost = 1.0;
uniform float bloom = 0.12;
uniform float sat = 1.18;
uniform float contrast = 1.08;

float rbox(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 c = UV - 0.5;
	vec2 bent = c * (1.0 + curve * strength * dot(c, c) * 4.0);
	vec2 uvb = bent + 0.5;
	vec2 span = vec2(dFdx(SCREEN_UV.x) / dFdx(UV.x), dFdy(SCREEN_UV.y) / dFdy(UV.y));
	vec2 suv = SCREEN_UV + (uvb - UV) * span;
	float ca = fringe * strength * length(c) * 2.0;
	vec3 col;
	col.r = texture(screen_tex, suv + vec2(ca, 0.0) * span).r;
	col.g = texture(screen_tex, suv).g;
	col.b = texture(screen_tex, suv - vec2(ca, 0.0) * span).b;
	// phosphors: a touch more colour and light
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, mix(1.0, sat, strength));
	col = ((col - 0.5) * mix(1.0, contrast, strength) + 0.5) * mix(1.0, boost, strength);
	// bloom: the bright parts bleed light around them
	vec3 glow = textureLod(screen_tex, suv, 3.0).rgb * 0.6 + textureLod(screen_tex, suv, 4.5).rgb * 0.4;
	float gm = max(max(glow.r, glow.g), glow.b);
	col += glow * smoothstep(0.82, 1.0, gm) * bloom * strength;  // only the brightest parts glow (not the cream paper)
	// scanlines (every 3 px of the tube) and an RGB phosphor mask, both fading on bright pixels
	float fade = 1.0 - adaptive * 0.7 * clamp(lum, 0.0, 1.0);
	float y = uvb.y * px.y;
	float sl = 0.5 + 0.5 * cos(y * 6.2832 / 3.0);
	col *= 1.0 - scan * fade * strength * sl;
	float x = mod(floor(uvb.x * px.x), 3.0);
	float m = 1.0 - mask * fade;
	vec3 msk = vec3(x == 0.0 ? 1.0 : m, x == 1.0 ? 1.0 : m, x == 2.0 ? 1.0 : m);
	col *= mix(vec3(1.0), msk, strength);
	// a slow bright band rolling down, and a whisper of flicker
	float band = smoothstep(0.0, 0.08, 0.08 - abs(fract(uvb.y - TIME * 0.12) - 0.5));
	col += 0.035 * strength * band;
	col *= 1.0 - 0.012 * flicker * strength * (0.5 + 0.5 * sin(TIME * 59.0));
	// vignette, glare from the top-left, dark rounded tube corners
	col *= 1.0 - vig * strength * smoothstep(0.3, 0.8, length(bent * vec2(1.0, 1.05)));
	float glare = smoothstep(0.55, 0.0, length(uvb - vec2(0.18, 0.12) + head * vec2(0.10, 0.06))) * 0.07;
	col += glare * strength;
	if (sweep >= 0.0) {  // a glint runs across the glass
		float sb = uvb.x * 0.75 + uvb.y * 0.25 - sweep * 1.8 + 0.4;
		col += 0.16 * exp(-sb * sb / 0.0025) + 0.07 * exp(-(sb + 0.06) * (sb + 0.06) / 0.0004);
	}
	float d = rbox(bent, vec2(0.5), 0.03);  // the picture's corners curve like the bezel opening (owner: the inner curve looked off)
	float inside = 1.0 - smoothstep(-0.004, 0.004, d);
	// the glass itself has the bezel opening's rounded corners: outside them it is see-through, so its
	// square corners never paint over the chrome (owner spotted black corners on the rim, 2026-12-11)
	vec2 pp = c * px;
	float glass = 1.0 - smoothstep(-1.0, 1.0, rbox(pp, px * 0.5, 12.0));
	COLOR = vec4(mix(vec3(0.02, 0.015, 0.03), col, inside), glass);
}
"""
## Follow-up sounds, a beat later.
const AFTER_SOUND := {"cat": "burp", "clown": "slide", "pigeon": "plop"}
## Seconds without a spin before the fever dies.
const FEVER_IDLE := 6.0
const MODE_COL := {"frenzy": Color("0d3a6b"), "pity": Color("3b2a5c")}

var m := TLMachine.new()
var sfx: TLSfx
var busy := false
var turbo := false
var _chain_pace := 1.0  # chains speed up as they go (and on auto)
var _tumble_told := false
var shown_coins := 0
var _rng := RandomNumberGenerator.new()  # visual randomness only (never the rules)

var _stage: Control
var _cells: Array = []  # [c][r] TextureRect
var _cell_bg: Array = []  # [c][r] ColorRect
var _pins: Array = []  # [c][r] TextureRect
var _lines_layer: Control
var _lit_lines: Array = []
var _popups: Control
var _coins_label: Label
var _bet_label: Label
var _win_label: Label
var _pull_btn: Button
var _auto_btn: Button
var _turbo_btn: Button
var auto := false
var _log: RichTextLabel
var _happened: Control  # the WHAT HAPPENED card: captions about the log appear on it
var _over: PanelContainer
var _grandma_btn: Button  # the broke screen's loan / pension button
var _grandma_note: Label
var _grandma_tick := 0.0
var _help: PanelContainer
var _pop_live: Array = []  # reel captions on screen: {"l": Label, "lane": int, "x0": float, "x1": float}
var _feed: VBoxContainer  # the side panel's short feed: whole entries only, newest at the bottom
var _feed_clip: Control
var _coach_tick := 0.0
var _spin_no := 0  # entries from this spin are bright, older ones dim
var _history: PanelContainer  # everything that happened (L)
var _banner: Label
var _dim: ColorRect
var _shown: Array = []  # [c][r] the id each cell shows now
var _flash_rect: ColorRect
var _sub_label: Label
var _stats_label: Label
var _marquee: TLCabinet.Marquee
var _lever: TLCabinet.Lever
var _spin_layers: Array = []  # [c] Control (clips the scrolling strip)
var _spin_icons: Array = []  # [c] Array of 4 TextureRect
var _tease_frame: Panel
var _ticker: Label
var _ticker_box: Control
var _rolling := false
var _rollup_skip := false
var _bet_btns: Array = []
var _nope_streak := 0
var _win_streak := 0
var _nopes := 0
var _spam := 0
var save_path := "user://three_lemons.save"
var _pot_label: Label
var _pot_title: Label
var _purse_bits: Array = []  # the purse's value labels and counter (freed when it ends)
var _pot_bar: ColorRect  # how close the pot is to MUST DROP BY
var _pot_flip := 0.0  # the pot's title alternates: your share / must drop by
var _mult_parts: Array = []  # this spin's multiplier, factor by factor: [name, value] (fever = the gauge)
var _frames: Array = []  # [c][r] Panel: the gold frame a held symbol wears (owner: the symbol is held, not its box)
var _hold_spent := false  # the held symbol did its job this round: stop showing it as held
var _pot_hold := -1  # the pot amount to keep showing until a drop is celebrated
var _fever: TLCabinet.Gauge
var _due: TLCabinet.Gauge
var _rank_label: Label
var _cab_mat: ShaderMaterial  # the cabinet body (a lit slab); its colour follows the game and mode
var _side_wall: TLCabinet.SideWall
var _pig_box: Control  # GRANDMA'S PIGGY BANK, in the cabinet's bottom-left corner
var _pig_icon: TextureRect
var _pig_label: Label
var _pig_note: Label
var _pig_bar: ColorRect
var _pig_busy := false  # the pig is being animated (no idle wobble)
var _pig_time := 0.0
var _pig_spins_before := 0  # the pig's spin count before this spin (to show a full pig until it breaks)
var _stand_frames: Array = []  # [c] the gold WILD frame round a reel Grandma stood up in
var _bag_waiting := false  # GRANDMA'S HANDBAG: waiting for a pick
var _bag_pick := TLMachine.NO_CELL
var _bag_open := {}  # pockets opened (cell -> true)
var _bag_bits: Array = []  # the handbag's labels and bar (freed when it ends)
var _nudge_waiting := false  # THE BUTLER'S NUDGES (LEMONS VIP): waiting for a reel or DONE
var _nudge_req := -1  # the reel asked for (-1 none)
var _nudge_done := false
var _nudge_bits: Array = []  # the bar and the peeks (freed when it ends)
var _nudge_peeks: Array = []  # per reel: the icon of what comes in next
var _junk_chip: HBoxContainer  # this game's junk: 3 of the same on a line pay x1
var _refill_told := false
var _lines_chip: HBoxContainer  # "5 PAYLINES"; in LEMONS VIP it also says NUDGES
var _book: PanelContainer  # GRANDMA'S NOTEBOOK (N)
var _gamble: PanelContainer
var _gamble_btn: Button
var _gamble_offer := 0
var _gamble_wait := false
var _idle := 0.0
var _idle_said := false
var _reels_spinning := false
var _skill_stop := false
var _peek: Control
var _banner_tw: Tween
var _ladder := false
var _pay_rows := {}  # symbol -> {"box": Control, "coins": Label}
# THE INFO PANEL (owner, 2026-12-11: cards fold, the whole panel folds away to the right and the
# machine slides to the centre). The slide moves the whole picture (the viewport's canvas), so
# every position worked out from the screen stays right; the room, overlays and tips sit on their
# own layers and stay put.
const PANEL_SHIFT := 200.0  # how far the machine slides right when the panel is away (to the centre)
const PANEL_AWAY := 470.0   # how far the panel slides off to the right
## Any screen shape (phones are wider than 16:9, tablets squarer): the 1280 x 720 picture sits in the
## middle and the room fills the rest. `_off` is how far the picture is moved in from the top-left.
var _off := Vector2.ZERO
var _wipe_layer: CanvasLayer
## TOUCH (phones, tablets): no mouse to hover with, no keyboard. A tap is a click; a finger held still
## on anything shows its tip (instead of hovering) and that hold does NOT press it; hover effects are off;
## the text says "tap", not keys. Decided when the game opens (a phone build, or the test flag).
var _touch := false
var _finger_down := false
var _hold_t := 0.0
var _hold_fired := false
var _hold_from := Vector2.ZERO
var _swallow_release := false  # the finger lifts after a tip: that lift must not press the button
const HOLD_TIP := 0.45
var _menu: PanelContainer  # THE SERVICE PANEL (MENU): how to play, effects, notebook, log, walk away
var _fx_btn: Button
var _menu_btn: Button
## A SLOW PHONE: a few seconds in, a phone build checks its frame rate; below 50 fps it switches off
## the two biggest full-screen effects (the screen filter, the moving smoke wall). The reels keep their CRT.
var _perf_t := 0.0
var _perf_n := 0
var _perf_done := false
var _lite := false
var _room_bg: ColorRect
const FX_PAD := Vector2(PANEL_AWAY + 400.0, 400.0)  # full-screen effects in the machine's layer reach this far past it
var _side: VBoxContainer
var _sign: Control  # the sign on the wall the panel sits on
var _sign_x0 := 0.0
var _handle: Button  # the tab that folds the panel away / brings it back (Tab)
var _panel_folded := false
var _panel_t := 0.0  # 0 = panel shown, 1 = away
var _panel_tw: Tween
var _folds := {}  # card key -> {"v": VBoxContainer, "arrow": Label, "sum": Label, "user": bool (folded by you)}
var _peek_until := {}  # card key -> time it folds back after opening itself for a moment
var _feat_rows := {}  # trick key -> its row in THE MACHINE'S TRICKS
var _ui_layer: CanvasLayer  # the dim, the overlays: fixed to the screen
var _tip_layer: CanvasLayer  # hover tips: over everything but the screen filter
var _react_rows := {}  # event kind -> Control
var _rank_bar: ProgressBar
var _rank_next: Label
var _coach: RichTextLabel
# Hover tips (our own, not Godot's: styled like the sign, wrapped, kept on screen, live numbers).
var _tip_box: PanelContainer
var _tip_title: RichTextLabel
var _tip_body: RichTextLabel
var _tip_for: Control
var _tip_wait := 0.0
var _tip_block: Control  # clicked: no tip for this control until the mouse leaves it
var _tip_armed := false  # tips only after the mouse moves (playing with keys, a resting mouse shows nothing)
const TIP_DELAY := 0.45
const TIP_W := 300.0
# First-time explanations: the first time something tricky happens, a bubble points at it once.
var _seen := {}  # explanation keys already shown (saved)
var _explain_q: Array = []  # waiting: {"key", "text", "at": Callable -> Rect2}
var _explain_now := {}
var _explain_t := 0.0
var _coach_step := 0  # 0 spin, 1 hold, 2 double or poo, 3 done
var _coach_spins := 0
var _fx := 1.0  # effects level: 1 loud, 0.35 calm
var _tube_fx: Control  # big-win effects inside the screen (under the CRT glass: they bend and glow with it)
var _rays: ColorRect
var _fountain: CPUParticles2D
var _bags: CPUParticles2D
var _tube_tw: Tween
var _attract := false  # nobody is playing: the machine shows off by itself
var _attract_gen := 0
var _attract_grid: Array = []
var _still := 0.0  # seconds since any key, click or real mouse move
var _waver: TextureRect
const ATTRACT_AFTER := 30.0
const RAYS_SHADER := """
shader_type canvas_item;
render_mode blend_add;
// Gold light rays turning behind a big win, inside the tube.
uniform float amt = 0.0;
uniform vec4 col : source_color = vec4(1.0, 0.62, 0.1, 1.0);
void fragment() {
	vec2 p = UV - vec2(0.5, 0.55);
	float a = atan(p.y, p.x);
	float r = length(p);
	float rays = smoothstep(0.3, 0.7, 0.5 + 0.5 * sin(a * 12.0 + TIME * 1.6));
	float fall = smoothstep(0.75, 0.05, r);
	float core = smoothstep(0.35, 0.0, r) * 0.6;
	COLOR = vec4(col.rgb * (rays * fall + core) * amt, 1.0);
}
"""
var _game_btns := {}
var _pay_grid: GridContainer
var _react_grid: GridContainer
var _event_badge: Label
var _dark: ColorRect
var _crt: ColorRect  # the CRT glass over the reels
var _screen_fx: ColorRect  # the screen filter over everything
var _cell_mats: Array = []  # [c][r] ShaderMaterial: each symbol's idle sway and hover tilt
var _hover_cell := Vector2i(-1, -1)
var _punch_last := {}  # label -> the text it showed last frame (a change punches it)
var _score_step := 0  # wins counted this spin: each one ticks a little higher
# THE BALATRO FEEL (owner, 2026-12-11): borrow its techniques, not its look.
var _note := 0  # symbols scored this spin: each one plays the next note up
const NOTE_STEPS := [0, 2, 4, 7, 9, 12, 14, 16, 19]  # a pentatonic climb, in semitones
var _wave_mat: ShaderMaterial  # big words bob in a wave
var _stickers: Array[Label] = []  # they flap when the machine shakes hard
var _swirl_phase := 0.0
var _swirl_boost := 0.0  # big wins stir the wall's swirl
var _due_last := 0
const WAVE_SHADER := """
shader_type canvas_item;
uniform float amp = 3.0;
void vertex() {
	float wx = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
	VERTEX.y += sin(wx * 0.028 - TIME * 7.0) * amp;
}
"""
var _wipe: ColorRect  # the colour sweep when you change games
var _fire: CPUParticles2D  # the flames on the WIN display (one at a time)
var _room_mat: ShaderMaterial  # the wall behind the machine (its swirl takes the game's colour)
var _room_tint := Color(0, 0, 0)
const PAY_BLUE := Color("4aa8ff")  # a line's pay, in the count-up
const MULT_RED := Color("ff4d5e")  # the multiplier, in the count-up
## Every symbol on the glass sways a little (each at its own pace), leans toward the mouse when you
## point at it, and wiggles when you hold it. Done in the vertex shader, so it adds to the gags'
## tweens instead of fighting them.
const SWAY_SHADER := """
shader_type canvas_item;
uniform float phase = 0.0;
uniform float amt = 1.0;
uniform float hover = 0.0;
uniform vec2 aim = vec2(0.0);
uniform float held = 0.0;
uniform vec2 half_size = vec2(56.0);
uniform float burn = 0.0;  // 0..1: the symbol burns away from the edges in, with a glowing rim
// The quad is drawn PAD bigger on every side so the shadow and outline have room outside the icon.
const float PAD = 0.14;
uniform float shadow = 1.0;  // a soft shadow below-right of the symbol (top-left light)
uniform vec4 flash = vec4(1.0, 0.8, 0.2, 0.0);  // a coloured glow hugging the symbol (a = strength)
uniform float outline = 1.0;  // a dark outline + light rim, like a sticker: every symbol reads on the reel
varying vec4 vcol;
float alpha_at(sampler2D t, vec2 q) {
	if (q.x < 0.0 || q.y < 0.0 || q.x > 1.0 || q.y > 1.0) return 0.0;
	return texture(t, q).a;
}
vec4 over(vec4 a, vec4 b) {
	float o = a.a + b.a * (1.0 - a.a);
	if (o <= 0.0) return vec4(0.0);
	return vec4((a.rgb * a.a + b.rgb * b.a * (1.0 - a.a)) / o, o);
}
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 uv = (UV - 0.5) * (1.0 + 2.0 * PAD) + 0.5;
	vec4 base = alpha_at(TEXTURE, uv) > 0.0 ? texture(TEXTURE, uv) * vcol : vec4(0.0);
	// soft shadow: the icon's alpha, blurred, nudged down-right
	float sh = 0.0;
	vec2 so = uv - vec2(0.035, 0.065);  // the symbols float a little above the paper (owner, 2026-12-12)
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		vec2 d = vec2(cos(a), sin(a));
		sh += alpha_at(TEXTURE, so + d * 0.025) + alpha_at(TEXTURE, so + d * 0.055);
	}
	sh = sh / 24.0;
	vec4 under = vec4(0.25, 0.12, 0.04, sh * 0.72 * shadow * vcol.a);
	if (flash.a > 0.0) {
		// a halo in the flash colour: the icon's alpha, blurred wide, around (not behind) the symbol
		float g = 0.0;
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236;
			vec2 d = vec2(cos(a), sin(a));
			g += alpha_at(TEXTURE, uv + d * 0.035) + alpha_at(TEXTURE, uv + d * 0.07) + alpha_at(TEXTURE, uv + d * 0.11);
		}
		g = clamp(g / 36.0 * 3.0, 0.0, 1.0);
		under = over(vec4(min(flash.rgb * 1.25, vec3(1.0)), g * flash.a), under);
		base.rgb = mix(base.rgb, min(flash.rgb * 1.4, vec3(1.0)), 0.35 * flash.a * base.a);
	}
	if (outline > 0.0) {
		float o = 0.0;
		for (int i = 0; i < 12; i++) {
			float a = float(i) * 0.5236;
			o = max(o, alpha_at(TEXTURE, uv + vec2(cos(a), sin(a)) * 0.024));
		}
		float ring = clamp(o - base.a, 0.0, 1.0) * outline * vcol.a;
		under = over(vec4(0.2, 0.11, 0.08, ring), under);
		// the light rim: the top-left edge inside the icon catches the light
		float rim = base.a * (1.0 - alpha_at(TEXTURE, uv - vec2(0.02, 0.02))) * outline;
		base.rgb = mix(base.rgb, vec3(1.0, 0.98, 0.92), rim * 0.55);
	}
	COLOR = over(base, under);
	if (burn > 0.0) {
		float n = vnoise(uv * 7.0) * 0.6 + vnoise(uv * 17.0) * 0.4;
		n = n * 0.75 + (1.0 - length(uv - 0.5) * 1.4) * 0.25;  // the edges go first
		float e = n - burn * 1.2 + 0.1;
		if (e < 0.0) {
			COLOR.a = 0.0;
		} else if (e < 0.09) {
			COLOR.rgb = mix(vec3(2.0, 1.8, 1.0), vec3(1.8, 0.45, 0.08), e / 0.09);
		}
	}
}
void vertex() {
	vcol = COLOR;
	vec2 p = (VERTEX - half_size) * (1.0 + 2.0 * PAD);
	float t = TIME;
	float ang = sin(t * 1.1 + phase) * 0.035 * amt + aim.x * 0.12 * hover + sin(t * 30.0) * 0.12 * held;
	float sc = 1.0 + 0.09 * hover + sin(t * 1.6 + phase * 1.3) * 0.015 * amt;
	// a fake 3D lean: the side away from the mouse shrinks
	p.y *= 1.0 + p.x / half_size.x * aim.x * 0.08 * hover;
	p.x *= 1.0 + p.y / half_size.y * aim.y * 0.08 * hover;
	p = mat2(vec2(cos(ang), sin(ang)), vec2(-sin(ang), cos(ang))) * p * sc;
	p.y += sin(t * 1.4 + phase) * 2.5 * amt;
	VERTEX = p + half_size;
}
"""
var _focus: ColorRect  # dims everything but the screen while the reels or the wheel spin
var _focus_tw: Tween
var _glint_t := 0.0  # seconds until a glint runs over the screen glass
var _ghost: TextureRect  # someone's reflection in the screen glass, now and then
var _ghost_cool := 45.0
const FOCUS_SHADER := """
shader_type canvas_item;
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec4 hole = vec4(176.0, 200.0, 480.0, 480.0);
uniform float amt = 0.0;
float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = UV * px;
	float d = box(p - hole.xy - hole.zw * 0.5, hole.zw * 0.5, 18.0);
	COLOR = vec4(0.0, 0.0, 0.02, amt * smoothstep(0.0, 70.0, d));
}
"""
var _head := Vector2.ZERO  # where the player's head is (-1..1), smoothed from the mouse: the fake 3D
var _head_mats: Array[ShaderMaterial] = []  # everything that shifts or shines with the head
var _spill_mats: Array[ShaderMaterial] = []  # paint lit by the reel window
const SPILL_COL := Color("bcd4ff")  # the reels' own cold light
const SPILL_BASE := 0.10
var _granny: Control
var _granny_says: Label
var _wheel_box: Control
var _wheel: TLCabinet.Wheel
var _wheel_prompt: RichTextLabel
var _wheel_waiting := false
var _wheel_go := false
var _ms_prev := {}
var _session_start := 0
var _minutes_said := 0
## The reactions card: icons, what happens, the event kinds that light the row up.
const REACTIONS := [
	[[&"bean", &"bean"], "two touch: FART, the row is gone", ["fart"], "FART: the row is gone"],
	[[&"toilet"], "flushes what touches it", ["flush"], "flushes its neighbours"],
	[[&"dynamite", &"baby"], "boom! (a baby defuses it)", ["boom", "defused"], "BOOM (a baby defuses)"],
	[[&"cat", &"fish"], "fish becomes bones (pay more)", ["cat"], "fish turns to bones"],
	[[&"pigeon"], "eats a fruit, leaves poop", ["pigeon"], "eats fruit, drops poop"],
	[[&"poop", &"poop"], "two or more: poop spreads", ["spread"], "poop spreads"],
	[[&"clown", &"clown"], "two: the grid turns sideways", ["clown"], "grid turns sideways"],
	[[&"mirror"], "copies its neighbour", ["mirror"], "copies a neighbour"],
	[[&"grandma"], "wild, and nothing hurts her", [], "WILD, can't be hurt or held"],
	[[&"gift"], "presents all unwrap into the same thing", ["unwrap"], "all unwrap the same"],
	[[&"candle"], "burns neighbours (Grandma: wish, x3)", ["fire", "wish"], "burns neighbours"],
	[[&"tooth", &"grandma"], "teeth in: her lines pay x2", ["teeth"], "her lines pay x2"],
	[[&"croc", &"rat"], "croc eats rats (x2 each)", ["croc"], "eats rats, x2 each"],
	[[&"rat", &"rat"], "breed onto junk", ["breed"], "rats breed"],
	[[&"rat", &"ring"], "a rat steals the ring", ["steal"], "rat steals the ring"],
	[[&"tp", &"toilet"], "clogged: that toilet won't flush", ["clog"], "clog: no flush"],
]


const MASTER_VOLUME := 0.2


## Bake the sticker icons the reels' spin blur will need, one per frame, so the first spin doesn't
## stutter (each takes a few ms to bake, then it's cached).
func _prebake_stickers() -> void:
	var ids := {}
	for strip in m.strips:
		for id in strip:
			ids[String(id)] = true
	for g in ["lemon", "poop", "toilet", "coin", "moneybag", "grandma"]:
		ids[g] = true
	for id in ids:
		if id == "blank" or not is_inside_tree():
			continue
		TLArt.sticker(id, 112)
		await get_tree().process_frame


func _ready() -> void:
	if wallet != null:
		process_mode = Node.PROCESS_MODE_ALWAYS  # the host pauses its world while you play
		save_path = "user://three_lemons_wallet.save"  # progress only: the money lives in the wallet
	else:
		# master volume starts at 20% (owner, 2026-12-08); inside a host game the host owns the Master bus
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), linear_to_db(MASTER_VOLUME))
	_rng.randomize()
	_touch = OS.has_feature("mobile") or bool(Engine.get_meta("tl_touch", false))
	TLCabinet.touch = _touch
	get_tree().quit_on_go_back = false  # Android's Back opens the menu (see _notification)
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)  # either way up, never portrait
		# draw at the picture's size and let the phone scale it up: 2-3x fewer pixels for the shaders to fill
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		Engine.max_fps = 60  # a 120 Hz phone would draw everything twice as often for nothing (and eat the battery)
	sfx = TLSfx.new()
	add_child(sfx)
	_build()
	_new_game()
	_prebake_stickers()
	get_viewport().size_changed.connect(_fit)  # phones and tablets are other shapes; windows get resized
	_fit()


func _process(delta: float) -> void:
	_perf_watch(delta)
	_wallet_sync()
	m.book["seconds"] = float(m.book["seconds"]) + delta  # how long this machine has kept you company
	_pig_time += delta
	if _pig_icon != null and not _pig_busy and m.pig_left() <= 25 and not busy:
		_pig_icon.rotation = sin(_pig_time * 40.0) * 0.07 if fmod(_pig_time, 1.6) < 0.25 else 0.0
	_pop_watch()
	_tip_tick(delta)
	if not _explain_now.is_empty() and not busy and not _tip_box.visible:
		_explain_t -= delta
		if _explain_t <= 0.0:
			_explain_end()
	_coach_tick -= delta
	if _coach_tick <= 0.0:
		_coach_tick = 0.2
		_coach_update()  # a hint shows once the screen is quiet
	# (a new entry reports a wrong height until it has its width: trim once it has settled)
	# (measure what the lines NEED: the box itself never shrinks after one is dropped, so its size lies)
	if Engine.get_process_frames() - int(_feed.get_child(-1).get_meta("born", 0)) >= 2 if _feed.get_child_count() > 0 else false:
		while _feed.get_child_count() > 1 and _feed.get_combined_minimum_size().y > _feed_clip.size.y + 0.5:
			var old := _feed.get_child(0)
			_feed.remove_child(old)
			old.queue_free()
		var need := _feed.get_combined_minimum_size().y
		if absf(_feed.offset_top + need) > 0.5:
			_feed.offset_top = -need
			_feed.offset_bottom = 0.0
	var aim := Vector2.ZERO if _touch else ((get_viewport().get_mouse_position() / get_viewport_rect().size - Vector2(0.5, 0.5)) * 2.0).clamp(-Vector2.ONE, Vector2.ONE)
	if _head.distance_squared_to(aim) > 0.00001:
		_head = _head.lerp(aim, 1.0 - exp(-delta * 5.0))
		for mat in _head_mats:
			mat.set_shader_parameter("head", _head)
		_side_wall.head = _head
		_side_wall.queue_redraw()
	_screen_life(delta)
	_juice_tick()
	_peek_tick()
	if _over.visible:
		_grandma_tick -= delta
		if _grandma_tick <= 0.0:
			_grandma_tick = 1.0
			_grandma_offer()
	_pot_flip += delta
	if _pot_flip > 5.0:
		_pot_flip = 0.0
	_pot_title_update()
	if _dark.visible:
		var vp := get_viewport_rect().size
		(_dark.material as ShaderMaterial).set_shader_parameter("hole", get_viewport().get_mouse_position() / vp)
	_still += delta
	if busy or auto or _gamble.visible or _over.visible:
		_idle = 0.0
		_idle_said = false
		if _attract:
			_attract_stop()
	else:
		_idle += delta
		if _still > ATTRACT_AFTER and _idle > ATTRACT_AFTER and not _attract and not _wheel_box.visible and not _help.visible and not _history.visible and not _book.visible \
				and (not Engine.has_meta("tl_nosave") or Engine.has_meta("tl_attract")):
			_attract_start()
		if m.fever > 0 and _idle > FEVER_IDLE:
			m.cool_down()
			_popup(TLJokes.FEVER_LOST.pick_random(), _fever.get_global_rect().get_center() + Vector2(80, 0), Color("ff8a3d"), 22)
			sfx.play("slide", 0.6)
			_say("[color=#ff8a3d]The fever died.[/color] Spin faster next time.")
			_explain("fever_lost", "THE MULTIPLIER RESET: it only lasts while you keep spinning. %d seconds without a spin and it's back to x1." % int(FEVER_IDLE),
				func() -> Rect2: return _fever.get_global_rect())
			_refresh_gauges()
		if _idle > 14.0 and not _idle_said:
			_idle_said = true
			var line: String = TLJokes.IDLE.pick_random()
			_say(line % int(m.pot) if "%d" in line else line)
	var hurry := m.fever > 0 and _idle > FEVER_IDLE - 3.0 and not busy
	if hurry != _fever.blink:
		_fever.blink = hurry
		_refresh_gauges()
	if _ticker.size.x > _ticker_box.size.x:
		_ticker.position.x -= 90.0 * delta
		if _ticker.position.x < -_ticker.size.x:
			_ticker.position.x = _ticker_box.size.x
	else:
		_ticker.position.x = (_ticker_box.size.x - _ticker.size.x) * 0.5


func _new_game() -> void:
	if Engine.has_meta("tl_nosave"):
		save_path = ""
	m.setup(_rng.randi())
	m.lending = wallet == null
	_lit_lines.clear()
	_over.visible = false
	_log.clear()
	for ch in _feed.get_children():
		_feed.remove_child(ch)
		ch.queue_free()
	_nope_streak = 0
	_win_streak = 0
	_nopes = 0
	_sub_label.text = TLJokes.TAGLINES.pick_random()
	_say(TLJokes.OPENERS.pick_random())
	var saved := _load()
	if not saved.is_empty():
		m.load_save(saved)
		_nopes = int(saved.get("nopes", 0))
		_coach_step = int(saved.get("coach", 3))
		for k in saved.get("seen", []):
			_seen[String(k)] = true
		var folds: Dictionary = saved.get("folds", {})
		for k in folds:
			if _folds.has(k):
				_folds[k]["user"] = bool(folds[k])
				_fold_show(String(k), bool(folds[k]))
		if bool(saved.get("panel_away", false)):
			_panel_set(true, true)
		_welcome_back(Time.get_unix_time_from_system() - float(saved.get("saved_at", 0.0)))
	if int(m.book["since"]) == 0:
		m.book["since"] = int(Time.get_unix_time_from_system())  # the notebook's first page
	if wallet != null:
		m.lending = false
		m.ious = []
		m.at_stake = 0
		m.credits = maxi(0, int(wallet.get_money()))  # exactly the money you have
		_wallet_last = m.credits
	while m.bet_index > 0 and not m.can_spin():
		m.bet_index -= 1  # came back with less than the saved bet: offer the biggest bet you can pay
	if m.beginner():
		_say("[color=#c9b6ff]BEGINNER'S LUCK:[/color] for your first %d spins, just %d losses in a row fill the free spin meter (normally %d)." % [TLMachine.BEGINNER_SPINS, TLMachine.BEGINNER_PITY, TLMachine.PITY_FULL])
	shown_coins = m.credits
	_session_start = Time.get_ticks_msec()
	_marquee.set_title(TLMachine.GAMES[m.game]["title"], GAME_NEON[m.game])
	_fill_tables()
	_pig_refresh()
	_show_grid(m.grid)
	_set_mode(m.free_kind if m.free_spins > 0 else "")
	_event_visuals(m.event_kind if m.event_left > 0 else "")
	_refresh()
	if not m.can_spin():
		_show_broke.call_deferred()


func _welcome_back(away: float) -> void:
	if away < 120.0:
		_say("[color=#ffd23f]Welcome back.[/color] The machine kept your seat warm.")
		return
	_say("[color=#ffd23f]WELCOME BACK.[/color] While you were away, Grandma played %d spins on this machine. She won. She's not sharing." % clampi(int(away / 7.0), 17, 99999))
	if away >= 3600.0 and wallet == null:  # on a real wallet: no free money
		var gift := 25 * (m.rank() + 1)
		m.credits += gift
		_say("[color=#6ee7a0]THE MACHINE MISSED YOU: +%d free credits.[/color] (It does this to everyone.)" % gift)


# ---------------------------------------------------------------- save

func _save() -> void:
	if save_path == "":
		return
	var d := m.to_save()
	d["saved_at"] = Time.get_unix_time_from_system()
	d["nopes"] = _nopes
	d["coach"] = _coach_step
	d["seen"] = _seen.keys()
	d["panel_away"] = _panel_folded
	var folds := {}
	for k in _folds:
		folds[k] = bool(_folds[k]["user"])
	d["folds"] = folds
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_var(d)


func _load() -> Dictionary:
	if save_path == "" or not FileAccess.file_exists(save_path):
		return {}
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = f.get_var()
	return d if d is Dictionary else {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and m != null:  # Android's Back button: like Esc
		_escape()
		return
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and m != null and OS.has_feature("mobile"):
		_save()  # a phone can close a paused app without asking: keep everything
		_wallet_sync()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if m.landed_pending():
			m.spin_settle()  # quitting mid-nudge: the spin pays as it stands, nothing is lost
		_save()
		_wallet_sync()


# ---------------------------------------------------------------- input

## Anyone touching the machine wakes it from attract mode (before the key or click does its job).
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).index == 0:
		var st := event as InputEventScreenTouch
		_finger_down = st.pressed
		if st.pressed:
			_hold_t = 0.0
			_hold_fired = false
			_hold_from = st.position
			_tip_box.visible = false
			_tip_for = null
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == 0:
		if (event as InputEventScreenDrag).position.distance_to(_hold_from) > 14.0:
			_hold_t = -99.0  # a slide, not a hold
	if _touch and _swallow_release and event is InputEventMouseButton and not (event as InputEventMouseButton).pressed:
		# the finger lifts after its tip showed: whatever is under it was not tapped. Move the pointer off
		# it before letting go, so the button forgets the press without firing.
		_swallow_release = false
		get_viewport().set_input_as_handled()
		var away := InputEventMouseMotion.new()
		away.position = Vector2(1, 1)  # inside the window (outside it is ignored), off any button: the finger "slid away"
		away.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(away)
		var up := InputEventMouseButton.new()
		up.position = away.position
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		Input.parse_input_event(up)
		return
	if _touch and event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if not _explain_now.is_empty() and _explain_t < 8.0:
			_explain_end()
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 1.0:
		_tip_armed = true
	if event is InputEventKey and event.is_pressed():
		_tip_armed = false
		_tip_box.visible = false
		_tip_for = null
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_tip_box.visible = false  # a click puts the tip away until the mouse moves on
		_tip_block = _tip_for
		if not _explain_now.is_empty() and _explain_t < 8.0:
			_explain_end()
	if event is InputEventKey or event is InputEventMouseButton \
			or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 6.0):
		_still = 0.0
		if _attract:
			_attract_stop()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var kc := (event as InputEventKey).keycode
	if _bag_waiting and kc >= KEY_1 and kc <= KEY_9:
		var pocket := Vector2i((kc - KEY_1) % 3, (kc - KEY_1) / 3)
		if not _bag_open.has(pocket):
			_bag_pick = pocket
		get_viewport().set_input_as_handled()
		return
	if _nudge_waiting:
		if kc >= KEY_1 and kc <= KEY_3:
			_nudge_req = kc - KEY_1
		elif kc == KEY_SPACE or kc == KEY_ENTER:
			_nudge_done = true
		get_viewport().set_input_as_handled()
		return
	if _gamble.visible:
		match (event as InputEventKey).keycode:
			KEY_LEFT, KEY_1:
				_gamble_pick(0)
			KEY_RIGHT, KEY_2:
				_gamble_pick(1)
			KEY_C, KEY_SPACE, KEY_ENTER, KEY_ESCAPE:
				_gamble_collect()
		get_viewport().set_input_as_handled()
		return
	match (event as InputEventKey).keycode:
		KEY_SPACE, KEY_ENTER:
			_pull()
		KEY_UP, KEY_EQUAL, KEY_KP_ADD:
			_change_bet(1)
		KEY_DOWN, KEY_MINUS, KEY_KP_SUBTRACT:
			_change_bet(-1)
		KEY_A:
			_toggle_auto()
		KEY_M:
			_max_bet()
		KEY_G:
			_gamble_open()
		KEY_1, KEY_2, KEY_3, KEY_4:
			_switch_game(TLMachine.GAME_ORDER[(event as InputEventKey).keycode - KEY_1])
		KEY_E:
			_toggle_fx()
		KEY_F:
			_toggle_turbo()
		KEY_F1:
			_history.visible = false
			_book.visible = false
			_menu.visible = false
			_help.visible = not _help.visible
		KEY_TAB:
			_panel_set(not _panel_folded)
		KEY_L:
			_toggle_history()
		KEY_N:
			_toggle_book()
		KEY_C:
			if _over.visible:
				_insert_coin()
		KEY_ESCAPE:
			_escape()
		_:
			return
	if is_inside_tree():  # Esc may have just taken the machine off the screen
		get_viewport().set_input_as_handled()


func _perf_watch(delta: float) -> void:
	if _perf_done or not (OS.has_feature("mobile") or Engine.has_meta("tl_slow_fps")):
		return
	_perf_t += delta
	if _perf_t < 3.0:
		return  # the first seconds load things: don't judge them
	_perf_n += 1
	if _perf_t < 8.0:
		return
	_perf_done = true
	var fps := float(_perf_n) / (_perf_t - 3.0)
	if Engine.has_meta("tl_slow_fps"):
		fps = float(Engine.get_meta("tl_slow_fps"))
	if fps < 50.0:
		_go_lite()


func _go_lite() -> void:
	_lite = true
	_screen_fx.visible = false
	_room_bg.material = null
	_room_bg.color = BG.darkened(0.35)
	_say("[color=#c9b6ff]This phone is wheezing.[/color] The machine turned off its fancy screen filter and the smoke on the wall. The reels still glow. Priorities.")


## Esc (or Android's Back): close what's open, else open the menu (never straight out: you might not mean it).
func _escape() -> void:
	if _over.visible:
		_to_menu()  # the broke screen: Esc is its "Walk away" (its button says so)
		return
	if _gamble.visible:
		return  # it has its own buttons (COLLECT takes Esc there too)
	for o: Control in [_help, _history, _book]:
		if o.visible:
			o.visible = false
			return
	_menu_toggle()


## EFFECTS: LOUD or CALM (Grandma mode): less shake, flash and glow. E, or the menu.
func _toggle_fx() -> void:
	_fx = 0.35 if _fx > 0.5 else 1.0
	_crt_update()
	_popup("EFFECTS: %s" % ("LOUD" if _fx > 0.5 else "CALM (GRANDMA MODE)"), _cell_center(Vector2i(1, 1)), TEXT, 26)
	_refresh()
	if _fx_btn != null:
		_fx_btn.text = "EFFECTS: %s" % ("LOUD" if _fx > 0.5 else "CALM")


func _menu_toggle() -> void:
	if _menu.visible:
		_menu.visible = false
		return
	_help.visible = false
	_history.visible = false
	_book.visible = false
	if auto:
		_toggle_auto()  # the menu is the pause: the machine stops spinning by itself
	_fx_btn.text = "EFFECTS: %s" % ("LOUD" if _fx > 0.5 else "CALM")
	_menu.visible = true


## The machine's service panel: everything that isn't spinning, in big buttons a thumb can hit.
func _build_menu() -> void:
	_menu = _overlay(Vector2(440, 0))
	var box: VBoxContainer = _menu.get_child(0)
	box.add_theme_constant_override("separation", 10)
	var t := _label(box, "SERVICE PANEL", 26, GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _label(box, "staff only. you're staff now.", 13, DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var go := func(f: Callable) -> Callable:
		return func() -> void:
			_menu.visible = false
			f.call()
	_fx_btn = null
	for it in [["CONTINUE", func() -> void: pass, Color("1f9e45")],
			["HOW TO PLAY", func() -> void: _help.visible = true, Color("4a4560")],
			["EFFECTS", _toggle_fx, Color("6a4bb8")],
			["GRANDMA'S NOTEBOOK", _toggle_book, Color("4a4560")],
			["EVERYTHING THAT HAPPENED", _toggle_history, Color("4a4560")],
			["WALK AWAY  (it saves)", _to_menu, Color("c4282d")]]:
		var f: Callable = it[1] if it[0] == "EFFECTS" else go.call(it[1])
		var b := _button(box, it[0], f)
		b.custom_minimum_size = Vector2(400, 54)
		TLCabinet.style_button(b, it[2], 18)
		if it[0] == "EFFECTS":
			_fx_btn = b
	_menu.reset_size()
	_menu.position = (Vector2(1280, 720) - _menu.get_combined_minimum_size()) * 0.5


## Hovering a cell shows a ghost pin: "you can hold this". (Not on touch: a finger doesn't hover.)
func _on_cell_hover(cell: Vector2i, inside: bool) -> void:
	if _touch and not _bag_waiting and not _nudge_waiting:
		return
	_lean(cell, inside)
	if _bag_waiting and not _bag_open.has(cell):
		(_cell_bg[cell.x][cell.y] as ColorRect).color = BAG_HOVER if inside else BAG_LEATHER
		return
	if _nudge_waiting:
		_nudge_hover(cell.x if inside else -1)
		return
	var pin: TextureRect = _pins[cell.x][cell.y]
	if cell == _hold_cell():
		return
	var can: bool = inside and not busy and cell != m.last_hold and _shown[cell.x][cell.y] != &"blank" and _shown[cell.x][cell.y] != &"grandma"
	pin.visible = can
	pin.modulate = Color(1, 1, 1, 0.45)


func _on_cell_input(event: InputEvent, cell: Vector2i) -> void:
	if _bag_waiting and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _bag_open.has(cell):
			_bag_pick = cell
		return
	if _nudge_waiting and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_nudge_req = cell.x
		return
	var tap: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and \
		(event.pressed if not _touch else (not event.pressed and Rect2(Vector2.ZERO, (_cell_bg[cell.x][cell.y] as Control).size).has_point(event.position)))
	if tap and not busy:
		if m.toggle_hold(cell):
			var wig: ShaderMaterial = _cell_mats[cell.x][cell.y]
			create_tween().tween_method(func(v: float) -> void: wig.set_shader_parameter("held", v), 1.0, 0.0, 0.45)
			sfx.play("tick", 1.6)
			if _coach_step == 1:
				_coach_step = 2
		elif m.grid[cell.x][cell.y] == &"grandma":
			_popup(TLJokes.pick("hold_grandma"), _cell_center(cell), Color("c9b6ff"), 22)
			_explain("hold_grandma", "HOLD RULE: Grandma can't be held. She's wild (she counts as any symbol), and a wild you could keep every spin would break the machine.",
				func() -> Rect2: return Rect2(_cell_center(cell) - Vector2(CELL, CELL) * 0.5, Vector2(CELL, CELL)))
		elif cell == m.last_hold:
			_popup(TLJokes.pick("pin_twice"), _cell_center(cell), DIM, 22)
			_explain("hold_twice", "HOLD RULE: you can't hold the same spot two spins in a row. Pick another symbol.",
				func() -> Rect2: return Rect2(_cell_center(cell) - Vector2(CELL, CELL) * 0.5, Vector2(CELL, CELL)))
		_refresh()


# ---------------------------------------------------------------- the spin

func _pull() -> void:
	if busy:
		if _wheel_waiting:
			_wheel_go = true
			return
		if _bag_waiting:
			_bag_pick = _bag_any()
			return
		if _nudge_waiting:
			_nudge_done = true  # the lever or Space: done nudging
			return
		if _reels_spinning and not _skill_stop:
			_skill_stop = true  # Space while the reels spin stops them (the result was decided already)
			return
		if _rolling:
			_rollup_skip = true  # Space during the count-up finishes it, like a real machine
			return
		_spam += 1
		if _spam in [3, 6, 10, 15, 21]:
			_popup(TLJokes.pick("spam"), _pull_btn.position + _pull_btn.size * 0.5, RED, 24)
			sfx.play("honk", 0.6)
		return
	if not m.can_spin() or _over.visible or _gamble.visible:
		return
	busy = true
	_idle = 0.0
	if _coach_step == 0:
		_coach_step = 1
	elif _coach_step == 1:
		_coach_spins += 1
		if _coach_spins >= 3:
			_coach_step = 2
	elif _coach_step == 2 and _gamble_offer > 0:
		_coach_step = 3  # saw the offer, passed on it: fine
	_coach.visible = false
	_gamble_offer = 0
	_gamble_btn.visible = false
	_spam = 0
	_pop_live.clear()
	for p in _popups.get_children():
		p.queue_free()
	_stand_clear()
	_banner.text = ""
	_lit_lines.clear()
	_lines_layer.queue_redraw()
	_lever.yank()
	sfx.play("ratchet")
	sfx.play("coin", 0.7)
	_ms_prev = {}
	for ms in TLJokes.MILESTONES:
		_ms_prev[ms[0]] = int(m.get(ms[0]))
	_spin_no += 1
	_hold_spent = false
	_score_step = 0
	_note = 0
	_feed_dim()
	_explain_end()
	_tip_box.visible = false
	_pig_spins_before = m.pig_spins + 1
	var land := m.spin_land()
	var nudging: bool = land["nudges"] > 0
	var res: Dictionary = land if nudging else m.spin_settle()  # with nudges, the rest waits for them
	_pot_hold = res["pot_drop_full"] if not nudging and res["pot_drop"] > 0 else -1
	if res["event_start"] != "":
		await _event_begin(res["event_start"])
	_event_visuals(res["event"])
	if res["event"] == "granny":
		_granny_line(TLJokes.GRANNY_NEXT.pick_random())
	elif res["event"] == "flock":
		for i in 3:
			_deco_pigeon(i * 0.25)
	elif res["event"] == "inspector":
		_say("[color=#a99bbf]The inspector is watching. Everyone is behaving. It's unbearable.[/color]")
	if res["free"]:
		_set_mode(res["free_kind"])
		_say("[color=#6ec8ff]%s: free spin (%d left)%s[/color]" % ["FLUSH FRENZY" if res["free_kind"] == "frenzy" else "METER", res["free_left"], ", wins x2" if res["free_kind"] == "frenzy" else ""])
	else:
		_set_coins(shown_coins - res["bet"])
	_refresh_top()
	_refresh_gauges()
	if not nudging:
		_pig_feed(res)
	if not res["free"] and m.total_spins >= 6:
		if m.total_spins >= 40:
			_explain("panel", "TAB (or the little tab by the sign) hides the info panel and moves the machine to the centre. The cards on it fold too: click a card's title." if not _touch else "The little tab by the sign hides the info panel and moves the machine to the centre. The cards on it fold too: tap a card's title.",
				func() -> Rect2: return _handle.get_global_rect())
		_explain("pig", "GRANDMA'S PIGGY BANK: 4%% of every bet drops in. It MUST break within %d spins (the bar shows how close), and then all of it is yours." % TLMachine.PIG_MAX,
			func() -> Rect2: return _pig_box.get_global_rect())
	_win_label.text = "0"
	_banner_hide()
	var jackpot := false
	for l in res.get("lines", []):
		jackpot = jackpot or l["kind"] == "jackpot"
	await _spin_reels(res["landed"], res["hold"], _lemon_pair(res["landed"]) and not jackpot and not nudging)
	if nudging:
		await _nudge_play(land)
		res = m.spin_settle()
		_pot_hold = res["pot_drop_full"] if res["pot_drop"] > 0 else -1
		_pig_feed(res)
	_release_hold(res["hold"])
	var landed_coins := 0
	for col in res["landed"]:
		landed_coins += (col as Array).count(&"coin")
	if landed_coins == TLMachine.BAG_TRIGGER:
		_popup(TLJokes.pick("bag_tease"), _cell_center(Vector2i(1, 2)) + Vector2(0, 40), GOLD, 26)
		sfx.play("coin", 1.3)
	var running := 0  # the win so far (the WIN meter)
	var start_credits := shown_coins
	_chain_pace = 1.0
	_mult_parts = res.get("mult_parts", [])
	running = await _play_step(res["events"], res["lines"], res["mult"], 1, running)
	for st in res["tumbles"]:
		running = await _tumble_show(st, running)
		running = await _play_step(st["events"], st["lines"], res["mult"], st["chain"], running)
	if res["tumbles"].size() >= 3:
		_popup(TLJokes.pick("chain_end"), _cell_center(Vector2i(1, 1)), GOLD, 34)
	_chain_pace = 1.0
	if res["pot_win"] > 0:
		_trick("pot")
		await _wait(0.5)
		running += res["pot_win"]
		_win_label.text = str(running)
		_popup("THE SOUR POT: +%d" % res["pot_win"], _pot_at(-26.0), GOLD, 40, true)
		sfx.play("jackpot", 0.7)
		_rain("moneybag", 30)
		_marquee.party(5.0)
		var pct := int(round(res["pot_share"] * 100.0))
		if pct < 100:
			_popup("(YOUR SHARE: %d%%. BET MORE, COWARD)" % pct, _pot_at(34.0), TEXT, 20, true)
			_say("[color=#ffd23f]THE SOUR POT![/color] +%d. You got %d%% of it because you bet small. The rest stays in the pot for the next idiot." % [res["pot_win"], pct])
		else:
			_say("[color=#ffd23f]THE SOUR POT! ALL OF IT![/color] +%d" % res["pot_win"])
		_refresh_top()
	if res["pot_drop"] > 0:
		_trick("pot")
		await _wait(0.4)
		_pot_hold = -1
		running += res["pot_drop"]
		_win_label.text = str(running)
		sfx.play("jackpot", 0.6)
		sfx.play("stack")
		_rain("moneybag", 40)
		_marquee.party(6.0)
		_shake(12.0)
		await _announce("THE SOUR POT DROPPED! %d" % res["pot_drop_full"], GOLD)
		var dpct := int(round(res["pot_share"] * 100.0))
		if dpct < 100:
			_explain("pot_share", "YOUR SHARE: at your max bet you win the whole jackpot, smaller bets win a slice. You bet %d of a possible %d, so you got %d%%. The rest stays in for next time." % [res["bet"], TLMachine.BETS[m.max_bet_index()], dpct],
				func() -> Rect2: return _pot_label.get_parent().get_global_rect())
			_popup("YOUR SHARE %d%%: +%d" % [dpct, res["pot_drop"]], _pot_at(-26.0), GOLD, 38, true)
			_popup(TLJokes.pick("pot_rest"), _pot_at(34.0), TEXT, 20, true)
			_say("[color=#ffd23f]THE SOUR POT DROPPED[/color] at %d. Your share (%d%%, because of your bet): [color=#6ee7a0]+%d[/color]. %s" % [res["pot_drop_full"], dpct, res["pot_drop"], TLJokes.pick("pot_rest_say")])
		else:
			_popup("ALL OF IT: +%d" % res["pot_drop"], _pot_at(-26.0), GOLD, 40, true)
			_say("[color=#ffd23f]THE SOUR POT DROPPED[/color] and you bet the max: [color=#6ee7a0]+%d[/color], all of it." % res["pot_drop"])
		_refresh_top()
	if res["pig"] > 0:
		await _pig_break(res["pig"], res["bet"])
		running += res["pig"]
		_win_label.text = str(running)
	if res["mystery"] > 0:
		await _pigeon_flyby(res["mystery"])
		running += res["mystery"]
		_win_label.text = str(running)
	if not res["wheel"].is_empty():
		await _wheel_play(res)
		running += res["wheel_win"]
		_win_label.text = str(running)
	if not res["purse"].is_empty():
		running += await _purse_play(res)
		_win_label.text = str(running)
	if not res["bag"].is_empty():
		running += await _bag_play(res)
		_win_label.text = str(running)
	if res["granny_tip"] > 0:
		running += res["granny_tip"]
		_win_label.text = str(running)
	if m.game == "vip" and res["total"] > 0 and _rng.randf() < 0.5:
		_say("[color=#ffd23f]Butler:[/color] " + TLJokes.VIP_BUTLER.pick_random())
	await _wait(0.25)
	_celebrate(res["total"], res["bet"], res["free"])
	await _rollup(start_credits, m.credits - res["rank_bonus"], res["total"] / maxi(res["bet"], 1), res["bet"])
	if res["grandma_cut"] > 0:
		_explain("grandma_cut", "GRANDMA'S CUT: she took half of that win. She does that until you've paid back what she lent you. Left to pay: %d." % m.owed(),
			func() -> Rect2: return _win_label.get_parent().get_global_rect())
		_popup("GRANDMA'S CUT -%d" % res["grandma_cut"], _win_label.get_global_rect().get_center() + Vector2(0, 46), Color("c9b6ff"), 22)
		sfx.play("chip", 0.8)
		if res["ious_paid"] > 0:
			_say("[color=#c9b6ff]Grandma took %d (half).[/color] [color=#ffd23f]IOU paid off![/color] She trusts you a bit more: her next loan is %d.%s" % [res["grandma_cut"], m.loan_size(), "" if m.owed() == 0 else " You still owe %d." % m.owed()])
		else:
			_say("[color=#c9b6ff]Grandma took %d (half). You still owe her %d.[/color]" % [res["grandma_cut"], m.owed()])
	if res["frenzy"] > 0:
		var again: bool = res["free"] and res["free_kind"] == "frenzy"
		sfx.play("flush", 0.8)
		_rain("toilet", 18)
		_marquee.party(4.0)
		_set_mode("frenzy")
		await _announce(("RE-FLUSH! +%d FREE SPINS" if again else "FLUSH FRENZY! %d FREE SPINS, WINS x2") % res["frenzy"], Color("6ec8ff"))
		_say("[color=#6ec8ff]A toilet on every reel: FLUSH FRENZY.[/color] %d free spins at bet %d, every win doubled." % [res["frenzy"], m.free_bet])
	if res["pity_spins"] > 0:
		_trick("pity")
		sfx.play("cry", 1.3)
		_set_mode("pity")
		await _announce("METER FULL: %d FREE SPINS. THE MACHINE PITIES YOU" % res["pity_spins"], Color("c9b6ff"))
		_say("[color=#c9b6ff]The free spin meter is full: %d FREE SPINS.[/color] (This is how they get you.)" % res["pity_spins"])
	if res["rank_up"] >= 0:
		_punch(_rank_label, 1.5)
		_handle_nudge()
		_explain("rank_up", "NEW RANK: you can bet up to %d now. Ranks go up with everything you BET, not what you win. A promotion pays nothing; it opens bigger bets and, at some ranks, a new game (top right)." % TLMachine.BETS[m.max_bet_index()],
			func() -> Rect2: return _rank_label.get_global_rect())
		sfx.play("jackpot", 1.2)
		_marquee.party(3.0)
		_rain("sparkles", 20)
		await _announce("PROMOTED: %s! MAX BET %d" % [String(TLMachine.RANKS[res["rank_up"]][1]).to_upper(), TLMachine.BETS[m.max_bet_index()]], GOLD)
		_say("[color=#ffd23f]PROMOTED to %s.[/color] Max bet is now %d.%s The machine respects you now. (It doesn't.)" % [TLMachine.RANKS[res["rank_up"]][1], TLMachine.BETS[m.max_bet_index()], _opens_text(res["rank_up"])])
	if res["event"] != "" and res["event_left"] == 0:
		await _event_end(res["event"], res["granny_tip"])
	_milestones()
	if m.fever > 0:
		_explain("fever", "THE MULTIPLIER: every spin you make without stopping adds +0.05 to your line wins, up to x1.5. Stop for %d seconds and it resets." % int(FEVER_IDLE),
			func() -> Rect2: return _fever.get_global_rect())
	if m.pity > 0 and m.free_spins == 0:
		_explain("due", "THE FREE SPIN METER: every losing spin in a row fills it (%d of %d). Fill it and you get 3 free spins. A win empties it." % [m.pity, m.pity_full()],
			func() -> Rect2: return _due.get_global_rect())
	if m.total_spins == TLMachine.BEGINNER_SPINS and not res["free"]:
		_say("[color=#c9b6ff]Beginner's luck is over.[/color] The free spin meter needs %d losses now. Welcome to the real thing." % TLMachine.PITY_FULL)
	if m.free_spins == 0:
		_set_mode("")
	_refresh()
	_save()
	busy = false
	_bet_btns_update()  # _refresh() above ran while still busy and switched them off (owner: "it doesn't let me bet more than 1", on the phone)
	if res["total"] > 0 and not auto and m.free_spins == 0 and m.credits >= res["total"]:
		_gamble_offer = res["total"]
		_gamble_btn.text = "GAMBLE\n%d\nx2 or 0" % _gamble_offer
		_gamble_btn.visible = true
	_coach_update()
	if not m.can_spin():
		if m.bet_index > 0 and m.credits > 0:
			while m.bet_index > 0 and not m.can_spin():
				m.change_bet(-1)
			_say("[color=#ffd23f]Bet lowered to %d. You're poor now.[/color]" % m.bet())
			_refresh()
		else:
			auto = false
			await _wait(0.6)
			_show_broke()
			return
	if auto or m.free_spins > 0:
		await _wait(0.5)
		if (auto or m.free_spins > 0) and not busy and not _gamble.visible:
			_pull()


## One stage of a spin: the reactions replay, then the lines pay. Returns the WIN meter.
func _play_step(events: Array, lines: Array, mult: float, chain: int, running: int) -> int:
	for e in events:
		if e["kind"] == "refill":
			await _refill_show(e)
			continue
		await _wait(0.42)
		var changed := _changed_cells(e["grid"])
		var said := _event_text(e)  # before the grid changes: it names what got eaten
		sfx.play(SOUND.get(e["kind"], "ding"), _rng.randf_range(0.6, 1.5) if e["kind"] == "fart" else _rng.randf_range(0.9, 1.1))
		if AFTER_SOUND.has(e["kind"]):
			get_tree().create_timer(0.35).timeout.connect(sfx.play.bind(AFTER_SOUND[e["kind"]], 1.3))
		await _gag(e, changed)
		if _react_rows.has(e["kind"]):
			_fold_peek("react")
		_light(_react_rows.get(e["kind"]))
		_show_grid(e["grid"])
		_boing(changed)
		_flash(e["cells"], RED if e["kind"] == "boom" else (Color("8a5a2b") if e["kind"] in ["spread", "pigeon"] else GOLD))
		var text := TLJokes.pick(e["kind"])
		if e["kind"] == "mirror":
			text = "COPY: " + TLSymbols.title(e["extra"]).to_upper()
		_popup(text, _cell_center(e["cells"][0]), TEXT, 40 if e["kind"] in ["fart", "boom"] else 30)
		if e["kind"] in ["fart", "boom"]:
			_shake(14.0 if e["kind"] == "boom" else 9.0)
		if e["kind"] in ["fart", "boom", "flush"]:
			_grandma_check(e)
		if e["coins"] > 0:
			running += e["coins"]
			_popup("+%d" % e["coins"], _cell_center(e["cells"][0]) + Vector2(0, 46), GREEN, 26)
		_say(said)
		_win_label.text = str(running)
	# THE PILE-UP (owner, 2026-12-11, option A, Balatro's way): all of this tumble's paying lines
	# light up; then every symbol that makes them dings in turn (faster and higher as it goes) and
	# adds its share to ONE pile on the MULTIPLIER card; the multiplier lands once, and the total
	# slams into WIN. Each tumble's slam is bigger than the last.
	var paying: Array = []
	for l in lines:
		if l["kind"] == "lemon2":
			await _wait(0.4)
			_lit_lines.append(l)
			_lines_layer.queue_redraw()
			var lm: Vector2i = TLMachine.LINES[l["line"]][1]
			_popup(TLJokes.pick("lemon2"), _cell_center(lm), Color("fff176"), 34)
			sfx.play("lemon")
			sfx.play("squirt", 1.2)
			_screen_flash(Color("fff176"), 0.45)
			_shake(5.0)
			_say("Two lemons. They pay [b]nothing[/b]. Loudly. Some juice got in your eye.")
			continue
		paying.append(l)
	if paying.is_empty():
		return running
	await _wait(0.3)
	for l in paying:
		_lit_lines.append(l)
		_pulse_line(l["line"])
	_lines_layer.queue_redraw()
	sfx.play("tick", 0.9 + 0.1 * chain)
	var boost_x := mult * chain
	var pile := _pile_open(chain)
	var total := 0
	var big_hit := false
	for l in paying:
		var multiplied: bool = boost_x > 1.001 and l.has("x")
		var base := int(round(l["coins"] / boost_x)) if multiplied else int(l["coins"])
		total += int(l["coins"])
		if _pay_rows.has(l["symbol"]):
			_fold_peek("pay")
			_light(_pay_rows[l["symbol"]]["box"])
		await _score_symbols(l, base, pile)
		_score_step += 1
		var mid: Vector2i = TLMachine.LINES[l["line"]][1]
		if l["kind"] == "jackpot":
			big_hit = true
			await _hit_stop()
			_popup(TLJokes.pick("lemon3") + " +%d" % l["coins"], _cell_center(mid), GOLD, 50)
			sfx.play("jackpot")
			_shake(22.0)
			_screen_flash(Color("fff176"), 0.6)
			_rain("lemon", 40)
		elif l["symbol"] == &"poop":
			_popup("GOLDEN POOP", _cell_center(mid) + Vector2(0, -50), Color("c8a04a"), 36)
			sfx.play("fart", 0.5)
		var boost := ""
		if mult > 1.0:
			boost = " [color=#ffb03b](x%.2f MULTIPLIER)[/color]" % mult
		if chain > 1:
			boost += " [color=#ffd23f](CHAIN x%d)[/color]" % chain
		_say("Line %d: %s %s, [color=#6ee7a0]+%d[/color]%s" % [l["line"] + 1, "two" if l.get("pair", false) else "three", TLSymbols.title(l["symbol"]), l["coins"], boost])
	var x := float(total) / maxi(m.bet(), 1)
	if x >= 25.0 and not big_hit:
		await _hit_stop()
	await _pile_close(pile, total)
	running += total
	_win_label.text = str(running)
	# the slam: it grows with the win and with every tumble of the chain
	_shake(clampf(3.0 + 3.0 * (chain - 1) + x * 0.2, 3.0, 24.0))
	sfx.play("jackpot" if x >= 25.0 or big_hit else "win", minf(1.0 + 0.1 * (chain - 1), 1.7))
	if chain >= 2:
		_screen_flash(GOLD, minf(0.1 * chain, 0.4))
	return running


## GRANDMA'S PURSE (hold and spin): replays the bonus the rules already decided. Returns its win.
func _purse_play(res: Dictionary) -> int:
	var pu: Dictionary = res["purse"]
	var b: int = res["bet"]
	_stand_clear()
	await _wait(0.3)
	sfx.play("stack")
	_marquee.party(3.0)
	await _announce("HOLD & SPIN: GRANDMA'S PURSE!", GOLD)
	_banner_hide()
	_say("[color=#ffd23f]GRANDMA'S PURSE:[/color] the coins stick. %d respins; every new coin resets them. Fill all 9 for the GRAND." % TLMachine.PURSE_RESPINS)
	var bar := ColorRect.new()
	bar.color = Color("1a1200")
	bar.position = Vector2(66, 166)
	bar.size = Vector2(672, 34)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bar)
	_purse_bits.append(bar)
	var lab := _label(bar, "", 20, GOLD)
	lab.size = bar.size
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var held := {}
	for c in 3:
		for r in 3:
			_set_cell(Vector2i(c, r), &"blank")
	for cv in pu["start"]:
		_purse_coin(cv[0], cv[1], b)
		held[cv[0]] = true
		sfx.play("coin", 1.0 + 0.05 * held.size())
		await _wait(0.15)
	var left := TLMachine.PURSE_RESPINS
	lab.text = "RESPINS LEFT: %d   ·   COINS: %d / 9" % [left, held.size()]
	var junk: Array[StringName] = [&"coin", &"lemon", &"poop", &"cherry", &"blank", &"grandma"]
	for rd in pu["rounds"]:
		left -= 1
		await _wait(0.35)
		for k in 4:
			for c in 3:
				for r in 3:
					if not held.has(Vector2i(c, r)):
						_set_cell(Vector2i(c, r), junk.pick_random())
			sfx.play("tick", _rng.randf_range(1.1, 1.5))
			await _wait(0.07)
		for c in 3:
			for r in 3:
				if not held.has(Vector2i(c, r)):
					_set_cell(Vector2i(c, r), &"blank")
		sfx.play("clunk")
		if rd.is_empty():
			if left == 1:
				_popup(TLJokes.pick("purse_last"), _cell_center(Vector2i(1, 1)), TEXT, 26)
		else:
			for cv in rd:
				_purse_coin(cv[0], cv[1], b)
				held[cv[0]] = true
				sfx.play("stack", _rng.randf_range(0.95, 1.1))
			left = TLMachine.PURSE_RESPINS
			_popup("RESET! %d RESPINS" % left, _cell_center(Vector2i(1, 0)) + Vector2(0, -30), GOLD, 30)
		lab.text = "RESPINS LEFT: %d   ·   COINS: %d / 9" % [left, held.size()]
	await _wait(0.4)
	if pu["grand"]:
		sfx.play("jackpot", 0.8)
		_rain("coin", 60)
		_shake(16.0)
		await _announce("THE GRAND! FULL PURSE +%d" % (TLMachine.PURSE_GRAND * b), GOLD)
	_popup("GRANDMA'S PURSE +%d" % pu["total"], _cell_center(Vector2i(1, 1)), GOLD, 44)
	sfx.play("jackpot" if pu["total"] >= 25 * b else "win")
	_say("[color=#ffd23f]GRANDMA'S PURSE[/color]: %d coins, [color=#6ee7a0]+%d[/color]%s. %s" % [held.size(), pu["total"], " (THE GRAND!)" if pu["grand"] else "", TLJokes.pick("purse_end")])
	await _wait(0.9)
	for n in _purse_bits:
		if is_instance_valid(n):
			n.queue_free()
	_purse_bits.clear()
	_show_grid(m.grid)
	return pu["total"]


## One coin in the purse: the icon and its value at your bet.
func _purse_coin(cell: Vector2i, v: int, b: int) -> void:
	_set_cell(cell, &"coin")
	_boing([cell])
	_flash([cell], GOLD)
	var l := _label(_stage, ("MINI %d" if v >= 25 else "%d") % (v * b), 24 if v < 25 else 20, GOLD if v < 10 else RED)
	_stage.move_child(l, _crt.get_index())  # under the CRT glass, so it bends with its coin
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.size = Vector2(CELL, 30)
	l.position = GRID_POS + Vector2(cell) * CELL + Vector2(0, CELL - 36)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_purse_bits.append(l)


## GRANDMA'S HANDBAG (a pick bonus): 9 pockets; pick until a set of her teeth turns up. The rules
## decided what comes out, in order: whatever pocket you open shows the next thing. Returns its win.
const BAG_LEATHER := Color("6b3f24")
const BAG_HOVER := Color("8f5a34")


func _bag_play(res: Dictionary) -> int:
	var bag: Dictionary = res["bag"]
	var b: int = res["bet"]
	_stand_clear()
	await _wait(0.3)
	sfx.play("thunk", 0.6)  # the bag lands on the counter
	sfx.play("cups", 0.9)
	_marquee.party(2.0)
	await _announce("3 COINS: GRANDMA'S HANDBAG!", Color("ff8fb1"))
	_banner_hide()
	_say("[color=#ff8fb1]GRANDMA'S HANDBAG:[/color] one coin short of her purse, so she opens her handbag. Pick a pocket: what you find is yours, until you find her teeth (2 of the 9 pockets). The first pick is always safe.")
	var bar := ColorRect.new()
	bar.color = Color("1a0d06")
	bar.position = Vector2(66, 166)
	bar.size = Vector2(672, 34)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bar)
	_bag_bits.append(bar)
	var lab := _rich(bar, "", 18, Color("ff8fb1"))  # rich: its keys show as keycaps
	lab.autowrap_mode = TextServer.AUTOWRAP_OFF
	lab.fit_content = false
	lab.size = bar.size
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bag_open = {}
	for c in 3:
		for r in 3:
			var cell := Vector2i(c, r)
			_set_cell(cell, &"blank")
			(_cell_bg[c][r] as ColorRect).color = BAG_LEATHER
			_bag_text(cell, "?", 72, Color("f6eedb"), Vector2(0, -4))
			_bag_text(cell, str(r * 3 + c + 1), 14, Color(1, 1, 1, 0.45), Vector2(-52, -56))
	var found := 0
	var said: Array = []
	var shown := 0
	for i in bag["opened"]:
		lab.text = "[center]%s[/center]" % _keys(("PICK A POCKET: CLICK, (1-9) OR SPACE" if not _touch else "PICK A POCKET: TAP ONE") + "   ·   FOUND: %d" % found)
		var cell := await _bag_wait_pick()
		var it: Array = bag["items"][i]
		_bag_open[cell] = true
		shown += 1
		await _bag_rummage(cell, shown)
		_bag_reveal(cell, it, b, true)
		if it[0] == "tooth":
			sfx.play("thunk", 1.5)  # teeth on the table
			sfx.play("crunch", 0.8)
			sfx.play("slide", 1.2)
			_screen_flash(RED, 0.25)
			_shake(9.0)
			_popup(TLJokes.pick("bag_teeth"), _cell_center(cell), RED, 34)
			said.append("then [color=#ff4d6d]her teeth[/color]")
			break
		found += int(it[1]) * b
		said.append(String(it[2]))
		_win_label.text = str(int(_win_label.text) + int(it[1]) * b)
		var up := 0.9 + 0.08 * shown  # every safe pick a little higher: the tension climbs
		var x := int(it[1])
		if x <= 1:
			sfx.play("chip", up)
		elif x < 5:
			sfx.play("coin", up)
		else:
			sfx.play("stack", up)
			sfx.play("coin", up)
		if x >= 10:
			sfx.play("bigbell", 1.0)
			sfx.play("jackpot", 1.1)
			_shake(6.0)
			_rain("coin", 20)
		if x >= 10:  # small finds are named inside their own pocket; only the big ones get a shout
			_popup("%s +%d" % [String(it[2]).to_upper(), int(it[1]) * b], _cell_center(cell), GOLD, 32)
	lab.text = "[center]HANDBAG CLOSED   ·   FOUND: %d[/center]" % found
	sfx.play("thunk", 0.8)  # snapped shut
	await _wait(0.6)
	# what else was in there (the rest, in the pockets you didn't open)
	var k: int = bag["opened"]
	for r in 3:
		for c in 3:
			var cell := Vector2i(c, r)
			if not _bag_open.has(cell) and k < 9:
				_bag_reveal(cell, bag["items"][k], b, false)
				k += 1
	sfx.play("slide", 0.8)
	await _wait(0.5)
	_popup("GRANDMA'S HANDBAG +%d" % bag["total"], _cell_center(Vector2i(1, 1)), Color("ff8fb1"), 40)
	sfx.play("jackpot" if bag["total"] >= 10 * b else "win")
	_say("[color=#ff8fb1]GRANDMA'S HANDBAG:[/color] %s. [color=#6ee7a0]+%d[/color]. %s" % [", ".join(said), bag["total"], TLJokes.pick("bag_end")])
	_explain("bag", "GRANDMA'S HANDBAG: exactly 3 coins open it (4 or more open her PURSE). Every pocket pays until you find her teeth; 2 of the 9 are teeth. Your first pick is always safe, and no way of picking is luckier than another.",
		func() -> Rect2: return Rect2(GRID_POS, Vector2(CELL * 3, CELL * 3)))
	await _wait(1.2)
	for n in _bag_bits:
		if is_instance_valid(n):
			n.queue_free()
	_bag_bits.clear()
	_bag_open = {}
	for c in 3:
		for r in 3:
			(_cell_bg[c][r] as ColorRect).color = REEL
	_show_grid(m.grid)
	return bag["total"]


## A hand in the pocket: it wobbles and rustles before it gives anything up (a beat longer as
## the safe picks pile up). Faster on TURBO.
func _bag_rummage(cell: Vector2i, shown: int) -> void:
	sfx.play("cups", 0.95 + 0.07 * shown, -3.0)
	var bg: ColorRect = _cell_bg[cell.x][cell.y]
	bg.color = BAG_HOVER
	for n in _bag_bits:
		if is_instance_valid(n) and n is Label and n.has_meta("cell") and n.get_meta("cell") == cell:
			var l := n as Label
			l.pivot_offset = l.size * 0.5
			var tw := l.create_tween()
			tw.tween_property(l, "scale", Vector2(1.25, 0.85), 0.06)
			tw.tween_property(l, "scale", Vector2(0.9, 1.15), 0.06)
			tw.tween_property(l, "scale", Vector2.ONE, 0.06)
	await _wait((0.12 if turbo else 0.2) + (0.0 if turbo else 0.04 * mini(shown, 5)))


## Wait for a pocket: a click, a key (1-9), Space or the lever (any pocket). On AUTO or TURBO, or
## after 30 s, the machine picks for you.
func _bag_wait_pick() -> Vector2i:
	_bag_pick = TLMachine.NO_CELL
	_bag_waiting = true
	var t := 0.0
	var limit := 0.6 if auto or turbo else 30.0
	while _bag_pick == TLMachine.NO_CELL and t < limit:
		t += get_process_delta_time()
		await get_tree().process_frame
	_bag_waiting = false
	return _bag_pick if _bag_pick != TLMachine.NO_CELL else _bag_any()


## A pocket nobody has opened yet, at random.
func _bag_any() -> Vector2i:
	var closed: Array = []
	for c in 3:
		for r in 3:
			if not _bag_open.has(Vector2i(c, r)):
				closed.append(Vector2i(c, r))
	return closed.pick_random()


## Open a pocket: what was in it and what it paid. `mine` = you opened it; otherwise it's what you missed (dim).
func _bag_reveal(cell: Vector2i, it: Array, b: int, mine: bool) -> void:
	for n in _bag_bits:  # the pocket's "?" and number go
		if is_instance_valid(n) and n.has_meta("cell") and n.get_meta("cell") == cell:
			n.queue_free()
	var bg: ColorRect = _cell_bg[cell.x][cell.y]
	var tooth: bool = it[0] == "tooth"
	# an opened pocket shows the reel's own parchment (teeth: a sore pink), not a glowing white box
	# (owner, 2026-12-11: no boxes that shout behind the icon); missed: still in the bag
	bg.color = (Color("d9a99c") if tooth else REEL) if mine else BAG_LEATHER.darkened(0.15)
	var tr: TextureRect = _cells[cell.x][cell.y]
	_shown[cell.x][cell.y] = &"blank"
	tr.texture = TLArt.tex(String(it[0]), 112)
	tr.modulate = Color.WHITE if mine else Color(1, 1, 1, 0.6)
	tr.position = ICON_POS
	tr.scale = Vector2.ONE
	if mine:
		_boing([cell])
	var v := "TEETH" if tooth else "+%d" % (int(it[1]) * b)
	_bag_text(cell, v, 24 if mine else 18, (RED if tooth else GOLD) if mine else Color("e0cdb8"), Vector2(0, CELL * 0.5 - 18))
	if mine and not tooth:  # what it is, written in its own pocket (not floating over the others)
		_bag_text(cell, String(it[2]).to_upper(), 12, TEXT, Vector2(0, -CELL * 0.5 + 14))


## A label on a pocket, under the CRT glass (it bends with the reels).
func _bag_text(cell: Vector2i, text: String, size: int, col: Color, off: Vector2) -> void:
	var l := _label(_stage, text, size, col)
	_stage.move_child(l, _crt.get_index())
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(CELL, size + 12)
	l.position = _cell_center(cell) - l.size * 0.5 + off
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("cell", cell)
	_bag_bits.append(l)


## THE BUTLER'S NUDGES (LEMONS VIP): the reels landed with no win and the butler offers nudges.
## Click a reel (or 1, 2, 3) to move it down one notch; Space or the lever when you're done. Above
## each reel: what comes in if you nudge it. On AUTO or TURBO, or after 30 s, the butler nudges.
func _nudge_play(land: Dictionary) -> void:
	_trick("nudge")
	var n: int = land["nudges"]
	await _wait(0.2)
	sfx.play("ding", 1.0)
	sfx.play("ding", 1.5, -4.0)
	_say("[color=#ffd23f]Butler:[/color] %s [color=#ffd23f]%s:[/color] %s" % [TLJokes.pick("nudge_offer"), _many(n, "nudge").to_upper(),
		"click a reel (or 1, 2, 3) to move it down one. Space when you're done." if not _touch else "tap a reel to move it down one. SPIN (or the lever) when you're done."])
	var bar := ColorRect.new()
	bar.color = Color("1c1608")
	bar.position = Vector2(66, 166)
	bar.size = Vector2(672, 34)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(bar)
	_nudge_bits.append(bar)
	# the offer is announced on the bar itself (never over the reels: you need to see them)
	bar.color = GOLD
	bar.create_tween().tween_property(bar, "color", Color("1c1608"), 0.5)
	var left := _label(bar, "", 18, GOLD)
	left.position = Vector2(10, 0)
	left.size = Vector2(118, 34)
	left.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var right := _rich(bar, "[right]%s[/right]" % _keys("SPACE: DONE" if not _touch else "SPIN: DONE"), 15, Color(1, 1, 1, 0.7))
	right.autowrap_mode = TextServer.AUTOWRAP_OFF
	right.fit_content = false
	right.position = Vector2(552, 0)
	right.size = Vector2(112, 34)
	right.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_nudge_peeks = []
	for c in 3:
		var x := GRID_POS.x - bar.position.x + c * CELL + CELL * 0.5
		var key := _rich(bar, "[right]%s[/right]" % _keys("(key %d) ▼" % (c + 1) if not _touch else "▼"), 15, Color(1, 1, 1, 0.75))  # the reel's key, as a keycap
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
		key.fit_content = false
		key.position = Vector2(x - 58, 0)
		key.size = Vector2(40, 34)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var peek := TextureRect.new()
		peek.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		peek.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		peek.size = Vector2(28, 28)
		peek.position = Vector2(x - 12, 3)
		peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var blank := ColorRect.new()  # a blank comes in: an empty bit of reel paper
		blank.color = REEL
		blank.size = Vector2(24, 24)
		blank.position = Vector2(x - 10, 5)
		blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(blank)
		bar.add_child(peek)
		var held := _label(bar, "", 12, Color(1, 1, 1, 0.6))
		held.position = Vector2(x + 20, 0)
		held.size = Vector2(50, 34)
		held.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_nudge_peeks.append([peek, key, held, blank])
	var bot := auto or turbo
	var pick: Array = m.butler_pick() if bot else []
	var t := 0.0
	while m.nudges_left > 0:
		left.text = "NUDGES: %d" % m.nudges_left
		_nudge_peek_refresh()
		_nudge_req = -1
		_nudge_done = false
		_nudge_waiting = true
		while _nudge_req < 0 and not _nudge_done and not bot and t < 30.0:
			t += get_process_delta_time()
			await get_tree().process_frame
		_nudge_waiting = false
		if bot or t >= 30.0:
			if t >= 30.0 and pick.is_empty() and not bot:
				pick = m.butler_pick()
				bot = true
				_say("[color=#ffd23f]Butler:[/color] %s" % TLJokes.pick("nudge_bored"))
			if pick.is_empty():
				break
			_nudge_req = pick.pop_front()
			await _wait(0.3 if turbo else 0.45)
		elif _nudge_done:
			break
		var c := _nudge_req
		if not m.nudge(c):
			sfx.play("honk", 1.3, -6.0)
			_popup("HELD: THAT REEL STAYS PUT", _cell_center(Vector2i(c, 0)), DIM, 22)
			continue
		await _nudge_reel(c)
	_nudge_hover(-1)
	left.text = "NUDGES: 0"
	for b in _nudge_bits:
		if is_instance_valid(b):
			b.queue_free()
	_nudge_bits.clear()
	_nudge_peeks = []
	_explain("nudge", "THE BUTLER'S NUDGES (LEMONS VIP only): now and then, after a spin that landed with no win, the butler offers 1 or 2 nudges. A nudge moves one reel down one symbol: the one shown above it comes in. You pick the reels, so here playing well pays a little. A held reel can't be nudged.",
		func() -> Rect2: return Rect2(Vector2(66, 166), Vector2(672, 34)))
	await _wait(0.15)


## One nudge: the reel drops one notch, the new symbol comes in at the top.
func _nudge_reel(c: int) -> void:
	sfx.play("clunk", 1.25)
	sfx.play("press", 0.8, -4.0)
	for r in 3:
		var cell := Vector2i(c, r)
		_set_cell(cell, m.grid[c][r])
		var tr: TextureRect = _cells[c][r]
		tr.position.y = ICON_POS.y - 46
		tr.create_tween().tween_property(tr, "position:y", ICON_POS.y, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shake(2.0)
	_nudge_peek_refresh()
	await _wait(0.22)


## What each reel would bring in, and which reels can't move.
func _nudge_peek_refresh() -> void:
	var can: Array = m.nudge_reels()
	for c in _nudge_peeks.size():
		var bits: Array = _nudge_peeks[c]
		var held := m.landed_pending() and not can.has(c) and m.nudges_left > 0
		var nothing := m.peek_above(c) == &"blank"
		(bits[0] as TextureRect).texture = null if nothing else TLArt.tex(String(m.peek_above(c)), 32)
		(bits[3] as ColorRect).visible = nothing
		for k in [0, 1, 3]:
			(bits[k] as CanvasItem).modulate.a = 0.35 if held else 1.0
		(bits[2] as Label).text = "HELD" if held else ""


## Hovering a reel while nudging lights it up.
func _nudge_hover(col: int) -> void:
	for c in 3:
		for r in 3:
			var cell := Vector2i(c, r)
			if cell == m.hold and busy:
				continue
			(_cell_bg[c][r] as ColorRect).color = REEL.lerp(GOLD, 0.5) if c == col and m.nudge_reels().has(c) else REEL


## FILLED REELS: junk drops into every hole the reactions left (the machine hates a hole).
func _refill_show(e: Dictionary) -> void:
	await _wait(0.25)
	_show_grid(e["grid"])
	var i := 0
	for cell in e["cells"]:
		var tr: TextureRect = _cells[cell.x][cell.y]
		tr.position = ICON_POS - Vector2(0, CELL * 0.45)
		tr.modulate.a = 0.0
		var tw := tr.create_tween().set_parallel()
		tw.tween_property(tr, "position", ICON_POS, 0.24).set_delay(0.05 * i).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_property(tr, "modulate:a", 1.0, 0.1).set_delay(0.05 * i)
		i += 1
	sfx.play("plop", 0.8)
	if not _refill_told:
		_refill_told = true
		_say("[color=#c9b6ff]JUNK REFILL:[/color] the machine hates a hole, so junk drops in. 3 of the same junk on a line pay x1.")
	await _wait(0.3)


## A TUMBLE: the winners pop, the columns drop, the reel refills from above. Chains climb.
func _tumble_show(st: Dictionary, running: int) -> int:
	_chain_pace = maxf(0.45, _chain_pace * 0.8)
	await _wait(0.3)
	_lit_lines.clear()
	_lines_layer.queue_redraw()
	var removed: Array = st["removed"]
	for cell in removed:
		var tr: TextureRect = _cells[cell.x][cell.y]
		var tw := tr.create_tween().set_parallel()
		tw.tween_property(tr, "scale", Vector2(1.35, 1.35), 0.12 * _chain_pace)
		tw.chain().tween_property(tr, "scale", Vector2.ZERO, 0.14 * _chain_pace)
		_emoji_fly("sparkles", _cell_center(cell), Vector2(_rng.randf_range(-60, 60), -120), Color.WHITE, 0.6)
	sfx.play("plop", 1.0 + 0.1 * st["chain"])
	await _wait(0.3)
	var drop := {}  # column -> how many fell into it
	for cell in removed:
		drop[cell.x] = drop.get(cell.x, 0) + 1
	var lowest := {}
	for cell in removed:
		lowest[cell.x] = maxi(lowest.get(cell.x, -1), cell.y)
	_show_grid(st["grid"])
	for c in drop:
		for r in range(0, lowest[c] + 1):
			var tr: TextureRect = _cells[c][r]
			tr.position = ICON_POS - Vector2(0, CELL * 0.55)
			tr.modulate.a = 0.0
			var tw := tr.create_tween().set_parallel()
			tw.tween_property(tr, "position", ICON_POS, 0.22 * _chain_pace).set_delay(0.04 * r).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_property(tr, "modulate:a", 1.0, 0.1 * _chain_pace).set_delay(0.04 * r)
	sfx.play("clunk", 0.9 + 0.08 * st["chain"])
	var chain: int = st["chain"]
	if chain >= 2:
		sfx.play("ding", 0.9 + 0.12 * chain)
		_popup("CHAIN x%d" % chain, _cell_center(Vector2i(1, 0)) + Vector2(0, -36), GOLD, mini(30 + 5 * chain, 60))
		if chain >= 3:
			_shake(3.0 + chain)
	else:
		_popup(TLJokes.pick("tumble"), _cell_center(Vector2i(1, 0)) + Vector2(0, -36), TEXT, 26)
	if not _tumble_told:
		_tumble_told = true
		_say("[color=#ffd23f]TUMBLE:[/color] the winners pop, the column drops, the reel refills. New lines pay again, and each tumble pays more: x1, x2, x3...")
	else:
		_say("[color=#ffd23f]Tumble %d[/color] (lines pay x%d)" % [chain, chain])
	await _wait(0.3)
	return running


## The reels really scroll: each column shows a strip moving down, then stops one by one with a
## clunk and a bounce. If the first two reels line up something big, the last reel teases.
func _spin_reels(landed: Array, held: Vector2i, near_miss := false) -> void:
	_reels_spinning = true
	_focus_to(0.4 * _fx)
	_skill_stop = false
	var skilled := false
	var k := 0.35 if turbo else 1.0
	var stop_at := [0.55 * k, 0.85 * k, 1.15 * k]
	var tease := _is_tease(landed)
	if tease:
		stop_at[2] += 1.4 * k
	var offsets := [0.0, 0.0, 0.0]
	var stopped := [false, false, false]
	for c in 3:
		_spin_layers[c].visible = true
		for r in 3:
			_cell_bg[c][r].visible = Vector2i(c, r) == held
			if Vector2i(c, r) == held:
				(_cell_bg[c][r] as ColorRect).color.a = 0.0  # the reel spins on behind the held symbol
		for icon in _spin_icons[c]:
			_set_spin_icon(icon, c)
	var t := 0.0
	var tick := 0.0
	var teased := false
	while not (stopped[0] and stopped[1] and stopped[2]):
		var dt := get_process_delta_time()
		t += dt
		tick -= dt
		if _skill_stop and not skilled:
			skilled = true
			for c in 3:
				stop_at[c] = minf(stop_at[c], t + 0.07 * c)
			if _rng.randf() < 0.4:
				_popup(TLJokes.SKILL_STOP.pick_random(), _cell_center(Vector2i(1, 0)), TEXT, 26)
				_say("Skill stop! (Your skill had nothing to do with it. The result was picked before the reels moved.)")
		for c in 3:
			if stopped[c]:
				continue
			var speed := minf(1.0, t / 0.15) * 2600.0  # spin up, then full speed
			if c == 2 and tease and stopped[1]:
				speed *= 0.55  # the slow, cruel tease
			offsets[c] += speed * dt
			var icons: Array = _spin_icons[c]
			while offsets[c] >= CELL:
				offsets[c] -= CELL
				var last: TextureRect = icons.pop_back()
				_set_spin_icon(last, c)
				icons.push_front(last)
			for i in 4:
				(icons[i] as TextureRect).position.y = (i - 1) * CELL + offsets[c] + ICON_POS.y
			if t >= stop_at[c]:
				stopped[c] = true
				_spin_layers[c].visible = false
				for r in 3:
					var cbg: ColorRect = _cell_bg[c][r]
					cbg.visible = true
					cbg.color = REEL
					_set_cell(Vector2i(c, r), landed[c][r])
					if Vector2i(c, r) != held:
						var tr: TextureRect = _cells[c][r]
						tr.position.y = ICON_POS.y - 34
						tr.create_tween().tween_property(tr, "position:y", ICON_POS.y, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				sfx.play("clunk", 1.0 + 0.08 * c)
				_shake(2.0 + c)
				if c == 2 and near_miss:
					_peek_lemon()
				if c == 1 and tease and not teased:
					teased = true
					sfx.play("tease")
					_tease_frame.visible = true
					_tease_frame.modulate.a = 1.0
					var tw := _tease_frame.create_tween().set_loops(6)
					tw.tween_property(_tease_frame, "modulate:a", 0.3, 0.1)
					tw.tween_property(_tease_frame, "modulate:a", 1.0, 0.1)
		if tick <= 0.0:
			tick = 0.06
			sfx.play("tick", _rng.randf_range(1.2, 1.5))
		await get_tree().process_frame
	_tease_frame.visible = false
	_reels_spinning = false
	_focus_to(0.0)


## Dim the rest of the machine so the eye goes to the screen (`amt` 0 = off).
func _focus_to(amt: float) -> void:
	if _focus_tw:
		_focus_tw.kill()
	_focus_tw = create_tween()
	var mat: ShaderMaterial = _focus.material
	_focus_tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("amt", v), float(mat.get_shader_parameter("amt")), amt, 0.25 if amt > 0.0 else 0.5)


## The screen is the only thing that moves when nothing happens: the symbols breathe, a glint
## runs over the glass now and then, and very rarely someone is reflected in it.
func _screen_life(delta: float) -> void:
	var idle := not busy and not _reels_spinning and not _wheel_box.visible
	var t := Time.get_ticks_msec() / 1000.0
	for c in 3:
		for r in 3:
			var tr: TextureRect = _cells[c][r]
			if idle:
				tr.scale = Vector2.ONE * (1.0 + 0.03 * _fx * sin(t * 2.1 + c * 1.7 + r * 0.9))
			elif tr.scale != Vector2.ONE and not busy:
				tr.scale = Vector2.ONE
	_glint_t -= delta
	if idle and _glint_t <= 0.0:
		_glint_t = _rng.randf_range(5.0, 9.0)
		var mat: ShaderMaterial = _crt.material
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("sweep", v), 0.0, 1.0, 0.9)
		tw.tween_callback(func() -> void: mat.set_shader_parameter("sweep", -1.0))
	_ghost_cool -= delta
	if idle and _idle > 8.0 and _ghost_cool <= 0.0:
		_ghost_cool = _rng.randf_range(70.0, 140.0)
		var gt := create_tween()
		gt.tween_property(_ghost, "modulate:a", 0.16, 2.5)
		gt.tween_interval(2.5)
		gt.tween_property(_ghost, "modulate:a", 0.0, 0.25)
		gt.tween_callback(func() -> void: _say("[color=#a99bbf](Was someone standing behind you?)[/color]"))


## Do reels 1 and 2 line up two lemons (Grandma counts) on some line?
func _lemon_pair(landed: Array) -> bool:
	for line in TLMachine.LINES:
		var a: StringName = landed[line[0].x][line[0].y]
		var b: StringName = landed[line[1].x][line[1].y]
		if a in [&"lemon", &"grandma"] and b in [&"lemon", &"grandma"] and not (a == &"grandma" and b == &"grandma"):
			return true
	return false


## The near-miss: a lemon peeks in under reel 3, one notch too low, then slides away.
func _peek_lemon() -> void:
	var lemon: TextureRect = _peek.get_child(0)
	lemon.position.y = 0.0
	_peek.visible = true
	_popup(TLJokes.NEAR_MISS.pick_random(), _cell_center(Vector2i(2, 2)) + Vector2(0, 30), Color("fff176"), 26)
	sfx.play("trombone", 1.4)
	_say("The third lemon stopped [i]one notch[/i] short. (That's called a near-miss. Real machines aren't allowed to fake it. This one does.)")
	var tw := lemon.create_tween()
	tw.tween_interval(0.9)
	tw.tween_property(lemon, "position:y", 40.0, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _peek.visible = false)


func _set_spin_icon(icon: TextureRect, c: int) -> void:
	var strip: Array = m.strips[c]
	var id: StringName = strip[_rng.randi_range(0, strip.size() - 1)]
	icon.texture = TLArt.sticker(String(id), 112) if id != &"blank" else null


## Do reels 1 and 2 already show two of a big symbol on some line (Grandma counts)?
func _is_tease(landed: Array) -> bool:
	for line in TLMachine.LINES:
		var a: StringName = landed[line[0].x][line[0].y]
		var b: StringName = landed[line[1].x][line[1].y]
		for big in TEASE:
			if (a == big or a == &"grandma") and (b == big or b == &"grandma") and not (a == &"grandma" and b == &"grandma" and big != &"grandma"):
				return true
	return false


## Credits count up from the old amount with coin ticks (Space skips it).
func _rollup(from: int, to: int, x: int, bet := 1) -> void:
	if to <= from:
		_set_coins(to)
		return
	var rung := -1
	_rolling = true
	_rollup_skip = false
	var dur := clampf(0.3 + x * 0.05, 0.35, 4.0) * (0.35 if turbo else 1.0)
	if x >= 10:
		_win_fire(dur + 1.2, x)
	if x >= 5:
		for i in mini(x, 14):
			get_tree().create_timer(i * 0.06).timeout.connect(_coin_to_meter)
	var t := 0.0
	var tick := 0.0
	while t < dur and not _rollup_skip:
		var dt := get_process_delta_time()
		t += dt
		tick -= dt
		_set_coins(int(lerpf(from, to, t / dur)))
		if _ladder:
			rung = _climb(rung, (shown_coins - from) / maxi(bet, 1), shown_coins - from)
		if tick <= 0.0:
			tick = 0.05
			sfx.play("coin", 0.9 + 0.6 * t / dur + _rng.randf_range(-0.03, 0.03))
		await get_tree().process_frame
	_set_coins(to)
	if _ladder:
		_ladder = false
		_climb(rung, x, to - from)
		_banner_tw = _banner.create_tween()
		_banner_tw.tween_interval(1.6)
		_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.35)
	_rolling = false


## The win ladder: BIG WIN -> MEGA WIN -> ... while the meter counts. Returns the rung reached.
func _climb(rung: int, x: int, won: int) -> int:
	var r := -1
	for i in TLJokes.LADDER.size():
		if x >= TLJokes.LADDER[i][0]:
			r = i
	if r > rung:
		sfx.play("bell", 1.0 + 0.15 * r)
		sfx.play("bigbell", 0.9 + 0.1 * r)
		_shake(8.0 + 6.0 * r)
		_marquee.party(2.0)
		_banner.pivot_offset = _banner.size * 0.5
		_banner.scale = Vector2(1.25, 1.25)
		_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.2)
	var text := ("%s  %d" % [TLJokes.LADDER[r][1], won]) if r >= 0 else "WIN %d" % won
	_banner.text = text
	_banner.add_theme_font_size_override("font_size", mini(46, int((CELL * 3 + 80) * 1.75 / maxi(text.length(), 1))))
	return maxi(r, rung)

func _coin_to_meter() -> void:
	var from := GRID_POS + Vector2(CELL * 1.5, CELL * 1.5) + Vector2(_rng.randf_range(-80, 80), _rng.randf_range(-60, 60))
	var to := _coins_label.get_global_rect().get_center()
	_emoji_fly("coin", from, to - from, Color.WHITE)


## A fountain of `icon`s from under the reels, inside the tube.
func _coin_emitter(icon: String, amount: int, px: int) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = TLArt.sticker(icon, px)
	p.amount = amount
	p.lifetime = 1.7
	p.emitting = false
	p.position = Vector2(CELL * 1.5, CELL * 3 + 30)
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(CELL * 1.2, 4)
	p.direction = Vector2(0, -1)
	p.spread = 22.0
	p.initial_velocity_min = 560.0
	p.initial_velocity_max = 820.0
	p.gravity = Vector2(0, 980)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.1
	_tube_fx.add_child(p)
	return p


## A big win inside the screen: coins shoot up from under the reels and fall back, gold rays turn
## behind them, and the tube itself glows harder (more bloom). level 0 (x5+), 1 (x15+), 2 (x40+).
func _tube_party(level: int, secs: float) -> void:
	if _tube_tw:
		_tube_tw.kill()
	_fountain.amount = int([20, 45, 70][level] * maxf(_fx, 0.4))
	_fountain.emitting = true
	_bags.emitting = level >= 2
	_tube_tw = create_tween()
	_tube_tw.tween_method(_tube_set.bind(level), 0.0, 1.0, 0.25)
	_tube_tw.tween_interval(secs)
	_tube_tw.tween_callback(func() -> void:
		_fountain.emitting = false
		_bags.emitting = false)
	_tube_tw.tween_method(_tube_set.bind(level), 1.0, 0.0, 1.2)


func _tube_set(k: float, level: int) -> void:
	(_rays.material as ShaderMaterial).set_shader_parameter("amt", k * [0.08, 0.13, 0.18][level] * _fx)
	var crt := _crt.material as ShaderMaterial
	crt.set_shader_parameter("bloom", 0.12 + k * [0.04, 0.08, 0.12][level] * _fx)
	crt.set_shader_parameter("boost", 1.0 + k * [0.0, 0.02, 0.04][level] * _fx)


func _tube_stop() -> void:
	if _tube_tw:
		_tube_tw.kill()
	_fountain.emitting = false
	_bags.emitting = false
	_tube_set(0.0, 0)


## ATTRACT MODE: after 30 s with nobody touching it, the machine plays by itself like a real one in
## a casino: the reels roll and stop, a fake jackpot (THIS COULD BE YOU), Grandma waves from inside
## the screen. Any key, click or mouse move ends it and puts the real reels back.
func _attract_start() -> void:
	_attract = true
	_coach.visible = false  # the hint is for a player; attract mode is for passers-by
	_attract_gen += 1
	_attract_grid = _shown.duplicate(true)
	_stand_clear()
	_ticker.text = "INSERT COIN   ·   OR DON'T   ·   THREE LEMONS   ·   SOMEONE ALWAYS WINS (GRANDMA)"
	_ticker.reset_size()
	_ticker.position.x = _ticker_box.size.x
	_attract_loop(_attract_gen)


func _attract_stop() -> void:
	_attract = false
	_attract_gen += 1
	_still = 0.0
	_idle = 0.0
	_tube_stop()
	_banner.visible = false
	_banner.position.y = GRID_POS.y + CELL * 1.5 - 42
	_waver.visible = false
	if not _attract_grid.is_empty():
		_show_grid(_attract_grid)
		_attract_grid = []


func _demo_sym(c: int) -> StringName:
	var strip: Array = m.strips[c]
	for i in 12:
		var id: StringName = strip.pick_random()
		if id != &"blank":
			return id
	return &"cherry"


func _attract_loop(gen: int) -> void:
	var demo := 0
	while gen == _attract_gen:
		demo += 1
		_marquee.party(2.5)
		var final: Array = []
		for c in 3:
			final.append([_demo_sym(c), _demo_sym(c), _demo_sym(c)])
		var jackpot := demo % 2 == 1
		if jackpot:
			for c in 3:
				final[c][1] = &"lemon"
		for k in 18:  # the reels roll, then stop one by one
			var g: Array = []
			for c in 3:
				g.append(final[c] if k >= 8 + c * 4 else [_demo_sym(c), _demo_sym(c), _demo_sym(c)])
			_show_grid(g)
			if k in [8, 12, 16]:
				sfx.play("clunk", 1.0, -12.0)
			await get_tree().create_timer(0.08).timeout
			if gen != _attract_gen:
				return
		if jackpot:
			_flash([Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)], GOLD)
			_banner.text = "JACKPOT!!  (THIS COULD BE YOU)"
			_banner.add_theme_color_override("font_color", GOLD)
			_banner.add_theme_font_size_override("font_size", 30)
			_banner.modulate.a = 1.0
			_banner.scale = Vector2.ONE
			_banner.position.y = GRID_POS.y + 8
			_banner.visible = true
			_tube_party(1, 1.8)
			_spill(GOLD, 0.8, 2.5)
			sfx.play("fanfare", 1.0, -14.0)
			await get_tree().create_timer(3.4).timeout
			if gen != _attract_gen:
				return
			_banner.visible = false
			_banner.position.y = GRID_POS.y + CELL * 1.5 - 42
		else:  # Grandma pops up inside the screen and waves
			_waver.visible = true
			_waver.rotation = 0.0
			_waver.position.y = CELL * 3
			var tw := _waver.create_tween()
			tw.tween_property(_waver, "position:y", CELL * 3 - 165.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			for i in 4:
				tw.tween_property(_waver, "rotation", 0.22, 0.18).set_trans(Tween.TRANS_SINE)
				tw.tween_property(_waver, "rotation", -0.22, 0.18).set_trans(Tween.TRANS_SINE)
			tw.tween_property(_waver, "rotation", 0.0, 0.12)
			tw.tween_interval(0.6)
			tw.tween_property(_waver, "position:y", float(CELL * 3), 0.35).set_ease(Tween.EASE_IN)
			_popup(["Come play, dear.", "Just one spin. For me.", "I'm not lonely. YOU'RE lonely.", "The lemons miss you."].pick_random(),
				_cell_center(Vector2i(1, 0)), Color("c9b6ff"), 22)
			await get_tree().create_timer(3.4).timeout
			if gen != _attract_gen:
				return
			_waver.visible = false
		await get_tree().create_timer(1.6).timeout


## Winning symbols jump up and down a few times.
func _pulse_line(li: int) -> void:
	for cell in TLMachine.LINES[li]:
		var tr: TextureRect = _cells[cell.x][cell.y]
		var tw := tr.create_tween().set_loops(3)
		tw.tween_property(tr, "scale", Vector2(1.22, 1.22), 0.12)
		tw.tween_property(tr, "scale", Vector2.ONE, 0.12)


## The result: a ribbon across the reels, bulbs, bells.
## The reels' light on the cabinet paint: flare to `col` at `amt`, then fade back over `secs`.
func _spill(col: Color, amt: float, secs: float) -> void:
	amt *= _fx
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: _spill_set(SPILL_COL.lerp(col, k), lerpf(SPILL_BASE, amt, k)), 1.0, 0.0, secs).set_ease(Tween.EASE_IN)


func _spill_set(col: Color, amt: float) -> void:
	for mat in _spill_mats:
		mat.set_shader_parameter("glow_col", col)
		mat.set_shader_parameter("glow_amt", amt)


func _celebrate(total: int, bet: int, free := false) -> void:
	var x := total / maxi(bet, 1)  # the win as a multiple of the bet
	var text := "WIN %d" % total
	_win_label.text = str(total)
	var col := GREEN
	var size := 34
	if total == 0:
		_nope_streak += 1
		_nopes += 1
		_win_streak = 0
		text = TLJokes.nope(_nope_streak)
		col = RED
		# The trombone gets sadder (lower and slower) every loss in a row.
		if _nope_streak >= 3 or _rng.randf() < 0.5:
			sfx.play("trombone", maxf(0.45, 1.0 - 0.06 * (_nope_streak - 1)))
		_spill(RED, 0.3, 0.9)
		_say("[color=#ff4d6d]Nothing.%s[/color]" % ("" if _nope_streak < 3 else " (%d in a row)" % _nope_streak))
	elif total < bet:
		# A "win" smaller than the bet: lights and bells anyway. Real machines do this too.
		_nope_streak = 0
		text = TLJokes.LDW.pick_random()
		_marquee.party(1.2)
		_spill(GOLD, 0.5, 1.2)
		sfx.play("bell", 1.2)
		_say("[color=#ffd23f]*You won %d on a %d bet: a loss of %d.[/color] The lights don't care." % [total, bet, bet - total])
	elif total == bet and not free:
		# Your own bet back: the machine celebrates it anyway. So do real ones.
		_nope_streak = 0
		text = TLJokes.PUSH.pick_random()
		_marquee.party(1.0)
		_spill(GOLD, 0.45, 1.1)
		sfx.play("bell", 1.25)
		_say("[color=#ffd23f]*You won %d on a %d bet: your own money back.[/color] The machine threw a party anyway." % [total, bet])
	else:
		_nope_streak = 0
		_win_streak += 1
		var title := TLJokes.win_title(x)
		if title != "":
			text = "%s  %d" % [title, total]
		_marquee.party(1.2 if x < 15 else 4.0)
		_spill(GOLD, 0.6 + 0.9 * minf(x, 40.0) / 40.0, 1.4 if x < 15 else 4.0)
		if x >= 5:
			sfx.play("bell")
		if x >= 40:
			col = GOLD
			size = 46
			_shake(30.0)
			sfx.play("bigfanfare")
			_tube_party(2, 3.5)
			_screen_flash(GOLD, 0.5)
			_rain("moneybag", 25)
			_rain("coin", 50)
		elif x >= 15:
			col = GOLD
			size = 42
			_shake(16.0)
			sfx.play("fanfare")
			_tube_party(1, 2.2)
		elif x >= 5:
			size = 38
			_tube_party(0, 0.7)
		if x >= 2 and x < 15:
			_shake(clampf(2.0 + x * 0.8, 2.0, 12.0))  # the shake grows with the win
		_swirl_boost = maxf(_swirl_boost, clampf(x / 6.0, 0.0, 6.0))
		var ws: Array = TLJokes.POPUPS["win_streak"]
		if _win_streak >= 2:
			_popup(ws[mini(_win_streak, ws.size() - 1)], _pull_btn.position + Vector2(_pull_btn.size.x * 0.5, -20), GOLD, 26)
	_refresh_stats()
	size = mini(size, int((CELL * 3 + 80) * 1.75 / maxi(text.length(), 1)))  # long titles shrink to fit
	_banner.text = text
	_banner.add_theme_color_override("font_color", col)
	_banner.add_theme_font_size_override("font_size", size)
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(1.0, 0.1)
	if _banner_tw:
		_banner_tw.kill()
	_banner_tw = _banner.create_tween()
	_banner_tw.tween_property(_banner, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ladder = x >= TLJokes.LADDER[0][0]
	if _ladder:
		_banner.text = "WIN 0"  # the ladder takes over while the credits count up
		return
	_banner_tw.tween_interval(1.3)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.35)


## A big message on the ribbon for a moment (free spins, promotions).
func _announce(text: String, col: Color) -> void:
	if _banner_tw:
		_banner_tw.kill()
	_banner.text = text
	_banner.add_theme_color_override("font_color", col)
	_banner.add_theme_font_size_override("font_size", mini(40, int((CELL * 3 + 80) * 1.75 / maxi(text.length(), 1))))
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner.pivot_offset = _banner.size * 0.5
	_banner.scale = Vector2(1.0, 0.1)
	_banner_tw = _banner.create_tween()
	_banner_tw.tween_property(_banner, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(1.4)
	_banner_tw.tween_property(_banner, "modulate:a", 0.0, 0.3)
	await _wait(1.6)


## The mystery pigeon flies over the reels and poops coins on you.
func _pigeon_flyby(amount: int) -> void:
	_trick("pigeon")
	var p := TextureRect.new()
	p.texture = TLArt.sticker("pigeon", 96)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size = Vector2(96, 96)
	p.flip_h = true
	p.position = Vector2(-120, GRID_POS.y - 60)
	_popups.add_child(p)
	sfx.play("plop", 0.7)
	var k := 0.5 if turbo else 1.0
	var tw := p.create_tween()
	tw.tween_property(p, "position:x", 900.0, 1.6 * k)
	tw.tween_callback(p.queue_free)
	await _wait(0.75)
	var at := Vector2(GRID_POS.x + CELL * 1.5, GRID_POS.y + 10)
	sfx.play("splat")
	sfx.play("stack", 0.95)
	for i in 10:
		_emoji_fly("coin", at, Vector2(_rng.randf_range(-90, 90), _rng.randf_range(160, 340)), Color.WHITE)
	_popup("MYSTERY PIGEON! +%d" % amount, _cell_center(Vector2i(1, 1)), Color("c8a04a"), 36)
	_say("[color=#c8a04a]MYSTERY PIGEON.[/color] It flew over and pooped %d credits on you. Don't ask." % amount)
	await _wait(0.7)


func _banner_hide() -> void:
	_banner.visible = false


func _event_text(e: Dictionary) -> String:
	var kind: String = e["kind"]
	if kind == "mirror":
		return "The mirror became a %s. Identity crisis." % TLSymbols.title(e["extra"])
	if kind == "unwrap":
		return "Every present unwrapped into... [b]%s[/b]." % TLSymbols.title(e["extra"]).to_upper()
	var simple := {
		"fire": "The candle set fire to %d symbols. Happy birthday." % (e["cells"].size() - 1),
		"wish": "Grandma blew the candle out and made a wish. [color=#6ee7a0]The wish was money.[/color]",
		"teeth": "Grandma put her teeth in. [color=#6ee7a0]Lines through her pay double.[/color]",
		"croc": "The croc ate %d rat(s). They're bones now." % (e["cells"].size() - 1),
		"steal": "A rat stole the ring. He's engaged now.",
		"breed": "Two rats made a third rat. Nature is beautiful and disgusting.",
		"clog": "Toilet paper clogged the toilet. It flushes nothing.",
		"sneeze": "ACHOO. The machine sneezed a symbol off. A coin fell out of its nose.",
		"stand": "Grandma stood up to stretch her back. [color=#ffd23f]Her whole reel is WILD[/color] for this spin.",
	}
	if simple.has(kind):
		var line0: String = simple[kind]
		if e["coins"] > 0:
			line0 += " [color=#6ee7a0]+%d[/color]" % e["coins"]
		return line0
	if not TLJokes.LOG.has(kind):
		return kind
	var line: String = TLJokes.LOG[kind].pick_random()
	var n: int = e["cells"].size() - {"fart": 2, "flush": 1}.get(kind, 0)
	if kind in ["pigeon", "spread"]:
		var eaten: Vector2i = e["cells"][1]
		line = line % TLSymbols.title(_shown[eaten.x][eaten.y]).to_lower()
	elif "%d" in line:
		line = line % n
		if n == 1:
			line = line.replace("symbols", "symbol").replace("things", "thing").replace("casualties", "casualty")
	if e["coins"] > 0:
		line += ", [color=#6ee7a0]+%d[/color]" % e["coins"]
	return line


# ---------------------------------------------------------------- bet, auto, broke

func _change_bet(step: int) -> void:
	if busy:
		return
	if m.free_spins > 0:
		_popup("FREE SPINS KEEP THEIR BET", _bet_label.get_global_rect().get_center() + Vector2(0, 50), DIM, 20)
		return
	if step > 0 and m.bet_index == m.max_bet_index() and m.bet_index < TLMachine.BETS.size() - 1:
		_popup("LOCKED. RANK UP TO BET MORE", _bet_label.get_global_rect().get_center() + Vector2(0, 50), DIM, 20)
		sfx.play("honk", 1.4)
		return
	m.change_bet(step)
	sfx.play("chip", 0.9 + 0.05 * m.bet_index)
	_refresh()


func _max_bet() -> void:
	if busy:
		return
	if m.free_spins > 0:
		return
	while m.bet_index < m.max_bet_index() and m.credits >= TLMachine.BETS[m.bet_index + 1]:
		m.change_bet(1)
	sfx.play("ratchet", 1.3)
	_popup("ALL IN, BABY", _bet_label.get_global_rect().get_center() + Vector2(0, 50), GOLD, 22)
	_refresh()


func _toggle_auto() -> void:
	auto = not auto
	_refresh()
	if auto and not busy:
		_pull()


## Broke: ask Grandma. A loan (an IOU) while the book has room; with 3 open, her pension if it's in.
func _insert_coin() -> void:
	if wallet != null:
		return  # real money: nobody lends
	var a := m.insert_coin()
	if a > 0:
		var lines: Array = TLJokes.GRANDMA_LOANS
		var line: String = lines[mini(m.grandma_loans - 1, lines.size() - 1)]
		_say("[color=#ffd23f]%s[/color] You owe her %d. She takes half of every win until it's paid." % [line.format({"a": a, "n": m.grandma_loans}), m.owed()])
	else:
		a = m.collect_pension(int(Time.get_unix_time_from_system()))
		if a == 0:
			_say("[color=#c9b6ff]%s[/color]" % TLJokes.GRANDMA_NO.pick_random())
			sfx.play("honk", 0.8)
			return
		_say("[color=#ffd23f]%s[/color]" % TLJokes.GRANDMA_PENSION.pick_random())
	shown_coins = m.credits
	_over.visible = false
	sfx.play("stack")
	sfx.play("win")
	_refresh()
	_save()


## "2h 14m" (or "40s").
func _clock(secs: int) -> String:
	if secs >= 3600:
		return "%dh %02dm" % [secs / 3600, (secs % 3600) / 60]
	if secs >= 60:
		return "%dm %02ds" % [secs / 60, secs % 60]
	return "%ds" % secs


## The broke screen's Grandma line and button, kept current (her pension counts down).
func _grandma_offer() -> void:
	if _grandma_btn == null or not is_instance_valid(_grandma_btn):
		return
	var wait := m.pension_wait(int(Time.get_unix_time_from_system()))
	if m.can_borrow():
		_grandma_btn.text = "Borrow %d from Grandma" % m.loan_size()
		_grandma_btn.disabled = false
		_grandma_note.text = "IOU %d of %d. She takes half of every win until it's paid back." % [m.ious.size() + 1, TLMachine.MAX_IOUS]
	elif wait == 0:
		_grandma_btn.text = "Grandma's pension: take 100"
		_grandma_btn.disabled = false
		_grandma_note.text = "Her IOU book is full (3). But her pension is in: 100, no IOU."
	else:
		_grandma_btn.text = "Pension in %s" % _clock(wait)
		_grandma_btn.disabled = true
		_grandma_note.text = "Her IOU book is full (3). Her pension comes every 4 hours: 100, no IOU."


func _show_broke() -> void:
	var box: VBoxContainer = _over.get_child(0)
	for ch in box.get_children():
		ch.queue_free()
	if wallet != null and _spin_no == 0:  # walked up with empty pockets: nothing to sum up
		_label(box, "NO MONEY, NO SPINS", 44, RED)
		_label(box, "You have %d %s. The machine only takes real money, and it can smell an empty pocket." % [m.credits, _currency().to_lower()], 18, TEXT, 600)
		_label(box, "Come back when you have some. It will wait. It always waits.", 15, DIM, 600)
		_broke_leave(box)
		return
	sfx.play("trombone", 0.7)
	_label(box, TLJokes.OVER_TITLES.pick_random(), 44, RED)
	_label(box, "Out of %s after %d spins. Biggest win: %d." % ["money" if wallet != null else "credits", m.total_spins, m.best_win], 18, TEXT)
	_label(box, "Farts: %d   ·   explosions: %d   ·   poops made: %d   ·   nothings: %d" % [m.farts, m.explosions, m.poops_made, _nopes], 16, DIM)
	_label(box, "Your style: %s" % TLJokes.verdict(m.farts, m.explosions, m.poops_made, _nopes, m.total_spins), 22, GOLD)
	if m.owed() > 0:
		_label(box, "You owe Grandma %d (%d IOU%s). She has a notebook." % [m.owed(), m.ious.size(), "" if m.ious.size() == 1 else "s"], 16, Color("c9b6ff"))
	if wallet != null:
		_label(box, "That was your real money. Grandma doesn't lend at work. Come back when you have some: the machine will wait. It always waits.", 15, DIM, 600)
		_broke_leave(box)
		return
	_grandma_note = _label(box, "", 14, DIM)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	_grandma_btn = _button(row, "", _insert_coin)
	_grandma_btn.custom_minimum_size = Vector2(330, 50)
	TLCabinet.style_button(_grandma_btn, Color("1f9e45"), 17)
	_keycap(_grandma_btn, "C")
	var quit := _button(row, "Quit", _to_menu)
	quit.custom_minimum_size = Vector2(150, 50)
	TLCabinet.style_button(quit, Color("4a4560"), 17)
	_keycap(quit, "ESC")
	_grandma_offer()
	_over.visible = true
	_over_fit()


## The only way out when the money is real.
func _broke_leave(box: VBoxContainer) -> void:
	var leave := _button(box, "Walk away", _to_menu)
	leave.custom_minimum_size = Vector2(240, 50)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	TLCabinet.style_button(leave, Color("4a4560"), 17)
	_keycap(leave, "ESC")
	_over.visible = true
	_over_fit()


## Shrink the broke screen to its words and centre it (old lines leave at the end of this frame).
func _over_fit() -> void:
	await get_tree().process_frame
	_over.reset_size()
	_over.position = ((Vector2(1280, 720) - _over.size) * 0.5).round()


# ---------------------------------------------------------------- DOUBLE OR POO

func _gamble_open() -> void:
	if busy or _gamble_offer <= 0 or not m.gamble_start(_gamble_offer):
		return
	if _coach_step == 2:
		_coach_step = 3
	_coach.visible = false
	_gamble_offer = 0
	_gamble_btn.visible = false
	_trick("gamble")
	shown_coins = m.credits
	_refresh()
	sfx.play("ratchet", 0.8)
	_gamble_round("Two toilets. One hides a LEMON (double it). One hides a POO (lose it all).")
	_gamble.visible = true


func _gamble_round(msg: String, reveal := -1, won := false) -> void:
	var box: VBoxContainer = _gamble.get_child(0)
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	_label(box, "GAMBLE: DOUBLE OR POO", 40, GOLD).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, "50/50: double your win, or lose it. Collect any time.", 16, DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if reveal < 0 and m.at_stake > 0:
		sfx.play("cups", _rng.randf_range(0.95, 1.1))
	var stake := _label(box, "AT STAKE: %d" % m.at_stake, 28, GREEN if m.at_stake > 0 else RED)
	stake.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(box, msg, 16, TEXT, 600).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	box.add_child(row)
	for side in 2:
		var b := _button(row, "LID %d" % (side + 1), _gamble_pick.bind(side))
		_keycap(b, "← 1" if side == 0 else "→ 2")
		var icon := "toilet"
		if reveal >= 0:
			icon = "lemon" if (side == reveal) == won else "poop"
		b.icon = TLArt.sticker(icon, 96)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(170, 150)
		TLCabinet.style_button(b, Color("2e6fd8"), 16)
		b.disabled = reveal >= 0
	if m.at_stake > 0:
		var c := _button(box, "COLLECT %d" % m.at_stake, _gamble_collect)
		TLCabinet.style_button(c, Color("1f9e45"), 20)
		c.custom_minimum_size = Vector2(0, 50)
		c.disabled = reveal >= 0
		_keycap(c, "C · SPACE")


func _gamble_pick(side: int) -> void:
	if _gamble_wait or m.at_stake <= 0:
		return
	_gamble_wait = true
	var r := m.gamble_pick(side)
	sfx.play("thunk", 0.9)
	if r["won"]:
		sfx.play("win")
		sfx.play("lemon", 1.2)
		_marquee.party(1.5)
		var more := "Again? (the greed is free)" if r["can_go_on"] else "That's 5 in a row. The machine is scared of you. Collecting."
		_gamble_round("%s  %s" % [TLJokes.DOUBLE_WIN.pick_random(), more], side, true)
		_say("[color=#6ee7a0]DOUBLE OR POO: lemon![/color] %d at stake." % r["at_stake"])
		await _wait(0.9)
		_gamble_wait = false
		if r["can_go_on"]:
			_gamble_round("Lemon or poo? %d at stake. Or collect, coward." % m.at_stake)
		else:
			_gamble_collect()
	else:
		sfx.play("fart", 0.7)
		sfx.play("trombone", 0.8)
		_shake(10.0)
		_gamble_round(TLJokes.POO_LOSE.pick_random(), side, false)
		_say("[color=#ff4d6d]DOUBLE OR POO: poo.[/color] It's all gone. You knew the risks. (You didn't read them.)")
		await _wait(1.3)
		_gamble_wait = false
		_gamble.visible = false
		_refresh()
		_save()


func _gamble_collect() -> void:
	if _gamble_wait:
		return
	var from := shown_coins
	var got := m.gamble_collect()
	_gamble.visible = false
	if got > 0:
		_say("[color=#6ee7a0]Collected %d.[/color] Coward. (Smart.)" % got)
		await _rollup(from, m.credits, 6)
	_refresh()
	_save()


# ---------------------------------------------------------------- modes and meters

## The cabinet changes colour in free spins: toilet blue for the frenzy, sad purple for pity.
func _set_mode(mode: String) -> void:
	var c: Color = GAME_COL[m.game]
	if MODE_COL.has(mode):
		c = MODE_COL[mode]
	elif m.event_left > 0 and EVENT_COL.has(m.event_kind):
		c = EVENT_COL[m.event_kind]
	_cab_mat.set_shader_parameter("base", c)
	_side_wall.col = c
	_side_wall.queue_redraw()


# ---------------------------------------------------------------- games, wheel, events, milestones

## Switch the cabinet to another game: the reels whirr, the sign changes, the tables change.
func _switch_game(id: String) -> void:
	if busy or _gamble.visible or _over.visible or id == m.game:
		return
	if not m.game_unlocked(id):
		_popup(TLJokes.GAME_TEASE.get(id, "LOCKED"), _tab_at(id), TEXT, 20, true)
		sfx.play("honk", 1.4)
		_say("[color=#a99bbf]Locked.[/color] Reach rank [b]%s[/b] to play it." % TLMachine.RANKS[TLMachine.GAMES[id]["rank"]][1])
		return
	if m.free_spins > 0:
		_popup("FINISH YOUR FREE SPINS FIRST", _tab_at(id), TEXT, 20, true)
		return
	if not m.set_game(id):
		return
	busy = true
	_banner_hide()
	_stand_clear()
	sfx.play("ratchet", 0.7)
	sfx.play("slide")
	_marquee.set_title(TLMachine.GAMES[id]["title"], GAME_NEON[id])
	_marquee.party(1.5)
	_wipe_show(GAME_COL[id], GAME_NEON[id])
	_prebake_stickers()  # the new game's reels
	_set_mode("")
	_fill_tables()
	_refresh()
	await _spin_reels(m.grid, TLMachine.NO_CELL)
	_show_grid(m.grid)
	_say(TLJokes.GAME_INTROS[id])
	busy = false
	_refresh()
	_save()


## The paytable and reactions cards show only what this game's reels can show.
func _fill_tables() -> void:
	var have := m.symbols()
	if _lines_chip != null:
		var vip := TLMachine.NUDGE_GAMES.has(m.game)
		(_lines_chip.get_child(_lines_chip.get_child_count() - 1) as Label).text = "  5 LINES · NUDGES" if vip else "  5 PAYLINES"
		_tip(_lines_chip, ["5 PAYLINES + NUDGES" if vip else "5 PAYLINES", "%s%s" % [LINES_TIP,
			" LEMONS VIP: after a spin with no win, the butler sometimes offers 1 or 2 NUDGES: %s The symbol shown above it comes in." % ("click a reel (or 1, 2, 3) to move it down one." if not _touch else "tap a reel to move it down one.") if vip else ""]])
	for ch in _pay_grid.get_children():
		_pay_grid.remove_child(ch)
		ch.queue_free()
	_pay_rows.clear()
	var ids: Array = have.filter(func(id: StringName) -> bool: return TLSymbols.pay3(id) > 0 and not TLSymbols.is_junk(id))
	if _junk_chip != null:
		var junk: Array = TLMachine.FILLER["classic" if m.game == "vip" else m.game]
		for i in junk.size():
			(_junk_chip.get_child(3 + i) as TextureRect).texture = TLArt.tex(String(junk[i]), 16)  # after 2 cherries and "x1"
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return TLSymbols.pay3(a) > TLSymbols.pay3(b))
	for id in ids:
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(72, 0)
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_icon(row, id, 24)
		var coins := _label(row, "", 16, GOLD if id == &"lemon" else TEXT)
		_tip(row, _pay_tip.bind(id))
		_pay_grid.add_child(row)
		_pay_rows[id] = {"box": row, "coins": coins}
	for ch in _react_grid.get_children():
		_react_grid.remove_child(ch)
		ch.queue_free()
	_react_rows.clear()
	for rx in REACTIONS:
		var ok := true
		for id in rx[0]:
			ok = ok and have.has(id)
		if not ok:
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(185, 0)
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_tip(row, [" + ".join(rx[0].map(func(i: StringName) -> String: return TLSymbols.title(i))).to_upper(),
			REACT_TIP.get(rx[3], rx[1]) + " Reactions happen right after the reels stop, before the lines pay."])
		for id in rx[0]:
			_icon(row, id, 18).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var t := _label(row, " " + rx[3], 12, TEXT, 0)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		t.clip_text = true
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_react_grid.add_child(row)
		for kind in rx[2]:
			_react_rows[kind] = row


## THE WHEEL OF MISFORTUNE: press Space, it spins, it lands where the rules already decided.
func _wheel_play(res: Dictionary) -> void:
	_wheel.labels = TLMachine.WHEEL.map(func(w: Array) -> String: return w[1])
	_wheel_box.visible = true
	_focus_to(0.55)
	sfx.play("bell")
	sfx.play("jackpot", 1.3)
	_marquee.party(4.0)
	_say("[color=#ffd23f]A bell on every reel: BONUS WHEEL (of misfortune).[/color] (The bell finally did something.)")
	for seg in res["wheel"]:
		_wheel_prompt.text = "[center]%s[/center]" % _keys("SPACE OR CLICK: SPIN THE WHEEL" if not _touch else "TAP: SPIN THE WHEEL", true)
		_wheel_waiting = true
		_wheel_go = false
		var t := 0.0
		while not _wheel_go and t < (1.0 if auto or turbo else 30.0):
			t += get_process_delta_time()
			await get_tree().process_frame
		_wheel_waiting = false
		_wheel_prompt.text = "[center]%s[/center]" % TLJokes.WHEEL_SPINNING.pick_random()
		await _wheel.spin_to(seg, 2.0 if turbo else 3.8, _wheel_ending(seg))
		var x: int = TLMachine.WHEEL[seg][0]
		var at := _wheel_box.get_global_rect().get_center()
		_shake(7.0)
		_spill(RED if x == 0 else GOLD, 0.35 if x == 0 else 0.6 + 0.6 * minf(x, 50.0) / 50.0, 2.0)
		match x:
			-2:
				_wheel_prompt.text = "[center]%s[/center]" % "SPIN AGAIN!"
				sfx.play("bell", 1.3)
				_popup("SPIN AGAIN!", at, GOLD, 40)
			-1:
				_wheel_prompt.text = "[center]%s[/center]" % "FREE SPINS!"
				sfx.play("flush")
				_popup("5 FREE SPINS, WINS x2!", at, Color("6ec8ff"), 36)
				_say("[color=#6ec8ff]The wheel gave you 5 free spins (wins x2).[/color]")
			0:
				_wheel_prompt.text = "[center]%s[/center]" % "GRANDMA TAKES IT"
				sfx.play("trombone", 0.8)
				_emoji_fly("grandma", at, Vector2(0, -160), Color.WHITE, 2.0)
				_popup("GRANDMA TAKES IT", at, Color("c9b6ff"), 36)
				_say("[color=#c9b6ff]%s[/color]" % TLJokes.GRANDMA_TAKES.pick_random())
			_:
				_wheel_prompt.text = "[center]%s[/center]" % "x%d!" % x
				sfx.play("jackpot")
				_rain("coin", 20 + x)
				_popup("+%d" % (x * res["bet"]), at, GOLD, 54)
				_say("[color=#ffd23f]The wheel says x%d: +%d.[/color]" % [x, x * res["bet"]])
		await _wait(1.3)
	_wheel_box.visible = false
	_focus_to(0.0)


## How the wheel stops: the prize is already decided, this only picks the show (view-side randomness,
## never the rules' rng). About 40% tip over, 30% nearly reach the next slot and roll back, 30% just stop
## (near misses work when you can't predict them; Kassinove & Schare 2001 found ~30% kept people
## playing longest). "Rolls back" is likelier when the next slot is the better prize: you nearly had it.
var wheel_ending_force := ""  # tests


func _wheel_ending(seg: int) -> String:
	if wheel_ending_force != "":
		return wheel_ending_force
	var nxt := (seg + 1) % TLMachine.WHEEL.size()
	var better := _wheel_worth(nxt) > _wheel_worth(seg)
	var r := _rng.randf()
	if better:
		return "back" if r < 0.45 else ("tip" if r < 0.75 else "clean")
	return "tip" if r < 0.45 else ("clean" if r < 0.8 else "back")


## What a wheel slot is worth to the eye: a multiplier, or about that much for free spins / spin again.
func _wheel_worth(seg: int) -> int:
	var x: int = TLMachine.WHEEL[seg][0]
	return 12 if x == -1 else (10 if x == -2 else x)


func _on_wheel_click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and _wheel_waiting:
		_wheel_go = true


## An event starts: a banner, a sound, the cabinet changes.
func _event_begin(kind: String) -> void:
	var info: Array = TLJokes.EVENT_INFO[kind]
	sfx.play({"happy": "bell", "dark": "boom", "flock": "plop", "cold": "honk", "granny": "cry", "inspector": "slide"}[kind], 0.8)
	_marquee.party(2.5)
	_set_mode("")
	_say("[color=#ffd23f]%s[/color] %s" % [info[0], info[1]])
	_emoji_fly(info[2], _cell_center(Vector2i(1, 1)), Vector2(0, -120), Color.WHITE, 2.5)
	await _announce(info[0], GOLD)


func _event_end(kind: String, tip: int) -> void:
	_event_visuals("")
	_set_mode("")
	if kind == "granny" and tip > 0:
		_granny.visible = true
		_granny_line("Grandma: \"Here, for the bus.\" +%d" % tip)
		sfx.play("win")
		_popup("GRANDMA TIPS YOU +%d" % tip, _cell_center(Vector2i(2, 1)), GREEN, 30)
		get_tree().create_timer(2.0).timeout.connect(func() -> void: _granny.visible = false)
	_say("[color=#a99bbf]%s[/color]" % TLJokes.EVENT_END[kind])
	await _announce(TLJokes.EVENT_END[kind], DIM)


## The ticker scrolls in the space the event badge leaves free (the badge never covers it).
func _ticker_fit() -> void:
	var used := 0.0
	if _event_badge.visible:
		_event_badge.reset_size()
		used = _event_badge.size.x + 6.0
	_ticker_box.position.x = 66.0 + used
	_ticker_box.size.x = 672.0 - used


## What the cabinet looks like during an event (or "" for none).
func _event_visuals(kind: String) -> void:
	_dark.visible = kind == "dark"
	_granny.visible = kind == "granny"
	if kind == "":
		_event_badge.visible = false
		_ticker_fit()
		if _marquee.title != TLMachine.GAMES[m.game]["title"]:
			_marquee.set_title(TLMachine.GAMES[m.game]["title"], GAME_NEON[m.game])
		return
	var info: Array = TLJokes.EVENT_INFO[kind]
	_explain("event", "THE MACHINE IS HAVING A DAY: now and then something happens for a few spins. Now: %s %s. %s" % [info[0].to_lower().capitalize(), info[1],
		"Hover the badge any time to see what it does." if not _touch else "Hold a finger on the badge any time to see what it does."],
		func() -> Rect2: return _event_badge.get_global_rect())
	_event_badge.visible = true
	_trick("happen")
	_event_badge.text = "  %s  ·  %s  " % [info[0], "LAST SPIN" if m.event_left == 0 else ("1 MORE SPIN" if m.event_left == 1 else "%d MORE SPINS" % m.event_left)]
	_ticker_fit()
	if kind == "inspector" and _marquee.title != "VENDING MACHINE":
		_marquee.set_title("VENDING MACHINE", Color("bfbfbf"))


func _granny_line(text: String) -> void:
	_granny_says.text = text
	_granny_says.reset_size()
	_granny_says.position = Vector2(-_granny_says.size.x + 70, -_granny_says.size.y - 6)


## Pigeons flying past for no reason (the flock).
func _deco_pigeon(delay: float) -> void:
	var p := TextureRect.new()
	p.texture = TLArt.tex("pigeon", 48)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.flip_h = true
	p.size = Vector2(48, 48)
	p.position = Vector2(-60, _rng.randf_range(120, 600))
	_popups.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(p, "position", Vector2(880, p.position.y + _rng.randf_range(-120, 120)), _rng.randf_range(1.2, 2.0))
	tw.tween_callback(p.queue_free)


## The game notices: 100th spin, first fart, minutes played...
func _milestones() -> void:
	for ms in TLJokes.MILESTONES:
		var now := int(m.get(ms[0]))
		if int(_ms_prev.get(ms[0], now)) < int(ms[1]) and now >= int(ms[1]):
			_say("[color=#ff7ac8]%s[/color]" % ms[2])
			var lg := _happened.get_global_rect()
			_popup("MILESTONE!", Vector2(lg.get_center().x, lg.position.y + 24), Color("ff7ac8"), 26, true)
			sfx.play("bell", 1.5)
	var minutes := int((Time.get_ticks_msec() - _session_start) / 60000.0)
	for at in TLJokes.MINUTES:
		if minutes >= at and _minutes_said < at:
			_minutes_said = at
			_say("[color=#ff7ac8]%s[/color]" % TLJokes.MINUTES[at])


func _refresh_gauges() -> void:
	_fever.value = float(m.fever) / TLMachine.FEVER_MAX
	_fever.note = ("x%.2f\nON WINS" % m.fever_mult()) if m.fever > 0 else "x1.00\nspin fast!"
	if _fever.blink:
		_fever.note = "HURRY!\nx%.2f" % m.fever_mult()
	var full := m.pity_full()
	_due.value = float(m.pity) / full
	if m.pity > _due_last:
		_punch(_due, 0.35)  # a jolt: one more losing spin in the meter
	_due_last = m.pity
	_due.note = "%d / %d\n%s" % [m.pity, full, "IT'S DUE!!" if m.pity >= full - 2 else ("beginner luck" if m.beginner() else "losing spins")]
	_due.blink = m.pity >= full - 2


# ---------------------------------------------------------------- drawing helpers

func _show_grid(g: Array) -> void:
	for c in 3:
		for r in 3:
			_set_cell(Vector2i(c, r), g[c][r])


func _set_cell(cell: Vector2i, id: StringName) -> void:
	var tr: TextureRect = _cells[cell.x][cell.y]
	_shown[cell.x][cell.y] = id
	tr.position = ICON_POS
	tr.rotation = 0.0
	tr.scale = Vector2.ONE
	tr.modulate = Color.WHITE
	if tr.material is ShaderMaterial:
		(tr.material as ShaderMaterial).set_shader_parameter("burn", 0.0)
	tr.texture = TLArt.tex(String(id), 112) if id != &"blank" else null
	_tip(tr, [TLSymbols.title(id).to_upper(), TLSymbols.desc(id)])


## The cell shown as held: the player's pick, until the reels have landed with it (it's used up then).
func _hold_cell() -> Vector2i:
	return TLMachine.NO_CELL if _hold_spent and busy else m.hold


## The held symbol stayed put for this spin; now it lets go (the pin lifts off, the gold fades), so it
## doesn't look held for the next spin too.
func _release_hold(cell: Vector2i) -> void:
	_hold_spent = true
	if cell == TLMachine.NO_CELL:
		return
	var pin: TextureRect = _pins[cell.x][cell.y]
	var bg: ColorRect = _cell_bg[cell.x][cell.y]
	var y0 := pin.position.y
	var tw := create_tween().set_parallel()
	tw.tween_property(pin, "position:y", y0 - 18.0, 0.3)
	tw.tween_property(pin, "modulate:a", 0.0, 0.3)
	var frame: Panel = _frames[cell.x][cell.y]
	tw.tween_property(bg, "color", REEL, 0.3)
	tw.tween_property(frame, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(func() -> void:
		frame.visible = false
		frame.modulate.a = 1.0
		pin.visible = false
		pin.modulate = Color.WHITE
		pin.position.y = y0)


func _cell_center(cell: Vector2i) -> Vector2:
	return GRID_POS + Vector2(cell) * CELL + Vector2(CELL, CELL) * 0.5


## A symbol lights up in `col`: a glow around the symbol itself, never its box (owner, 2026-12-11:
## no coloured squares behind the icons).
func _flash(cells: Array, col: Color) -> void:
	for cell in cells:
		var mat := (_cells[cell.x][cell.y] as TextureRect).material as ShaderMaterial
		if mat == null:
			continue
		var tw := create_tween()
		tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("flash", Color(col, v)), 1.0, 0.0, 0.7 * (0.35 if turbo else 1.0))


const POP_LANES: Array[float] = [0.16, 0.5, 0.84]  # caption lanes, as a share of the glass height


## The lane for a new caption: the nearest one to where it wants to be that has room (no caption
## overlapping it there, and not under the banner). If none has room, the nearest one's old caption
## makes way.
func _lane_y(lane: int) -> float:
	return GRID_POS.y + CELL * 3 * POP_LANES[lane]


func _pop_prune() -> void:
	_pop_live = _pop_live.filter(func(p: Dictionary) -> bool:
		return is_instance_valid(p["l"]) and not p["l"].is_queued_for_deletion() and p["l"].visible)


## Is this lane under the banner right now?
func _lane_banned(lane: int) -> bool:
	if not (_banner.visible and _banner.modulate.a > 0.05):
		return false
	var band := _banner.get_global_rect().grow(10)
	return band.has_point(Vector2(band.get_center().x, _lane_y(lane)))


func _lane_free(lane: int, x0: float, x1: float, skip: Variant = null) -> bool:
	for p in _pop_live:
		if p["l"] != skip and p["lane"] == lane and x0 < p["x1"] + 8 and p["x0"] < x1 + 8:
			return false
	return true


## The banner came up over a caption: the caption moves to a free lane (or makes way).
func _pop_watch() -> void:
	if _pop_live.is_empty():
		return
	_pop_prune()
	for p in _pop_live:
		if not _lane_banned(p["lane"]):
			continue
		var moved := false
		for lane in [2, 0, 1]:
			if not _lane_banned(lane) and _lane_free(lane, p["x0"], p["x1"], p["l"]):
				p["lane"] = lane
				p["l"].position.y = _lane_y(lane) - p["h"] * 0.5
				moved = true
				break
		if not moved:
			p["l"].visible = false


func _pop_lane(want_y: float, x0: float, x1: float) -> int:
	_pop_prune()
	var order: Array = [0, 1, 2]
	order.sort_custom(func(a: int, b: int) -> bool:
		return absf(GRID_POS.y + CELL * 3 * POP_LANES[a] - want_y) < absf(GRID_POS.y + CELL * 3 * POP_LANES[b] - want_y))
	var open: Array = []
	for lane in order:
		if not _lane_banned(lane):
			open.append(lane)
	if open.is_empty():
		open = order
	for lane in open:
		if _lane_free(lane, x0, x1):
			return lane
	var take: int = open[0]
	for p in _pop_live:  # every lane is busy: the oldest caption in the nearest one makes way at once
		if p["lane"] == take and x0 < p["x1"] + 8 and p["x0"] < x1 + 8:
			p["l"].visible = false
	return take


## `by_source`: the caption belongs to something off the reels (a display, a tab, the piggy): it
## stays at `at`, wherever that is, never pulled onto the glass.
func _popup(text: String, at: Vector2, col: Color, size: int, by_source := false) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.add_child(holder)
	holder.add_child(l)
	l.reset_size()
	var glass := Rect2(GRID_POS, Vector2(CELL * 3, CELL * 3))
	if not by_source and glass.grow_individual(130, 40, 130, 40).has_point(at):
		# A caption about the reels: it stays on the glass, in one of 3 lanes, never on another
		# caption or on the banner. Too wide? It shrinks to fit.
		while l.size.x > glass.size.x - 16 and size > 14:
			size -= 2
			l.add_theme_font_size_override("font_size", size)
			l.reset_size()
		var x := clampf(at.x - l.size.x * 0.5, glass.position.x + 8, glass.end.x - 8 - l.size.x)
		var lane := _pop_lane(at.y, x, x + l.size.x)
		holder.position = Vector2(x, _lane_y(lane) - l.size.y * 0.5)
		_pop_live.append({"l": holder, "lane": lane, "x0": x, "x1": x + l.size.x, "h": l.size.y})
	else:
		# a caption by a button or a display: kept on the cabinet, never off the screen
		holder.position = at - l.size * 0.5
		var shift := PANEL_SHIFT * _panel_t  # the screen's edges, in the machine's terms
		var right := get_viewport_rect().size.x - _off.x - 12.0 - shift if by_source else 768.0
		holder.position.x = clampf(holder.position.x, 36.0 if not by_source else 12.0 - shift - _off.x, right - l.size.x)
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.4, 0.4)
	l.rotation = _rng.randf_range(-0.12, 0.12)
	var k := 0.5 if turbo else 1.0
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.12 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5 * k)
	tw.parallel().tween_property(l, "position:y", -40.0, 0.9 * k)
	tw.tween_property(l, "modulate:a", 0.0, 0.3 * k)
	tw.tween_callback(holder.queue_free)


func _shake(power: float) -> void:
	power *= _fx * _fx
	if power >= 10.0:  # the stickers flap (taped at the top)
		for st in _stickers:
			if not st.has_meta("rot0"):
				st.set_meta("rot0", st.rotation)
			st.pivot_offset = Vector2(st.size.x * 0.5, 0.0)
			var r0: float = st.get_meta("rot0")
			var ft := st.create_tween()
			ft.tween_property(st, "rotation", r0 + _rng.randf_range(-0.22, 0.22) * minf(power / 20.0, 1.5), 0.06)
			ft.tween_property(st, "rotation", r0, 0.9).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	var tw := create_tween()
	for i in 6:
		var p := power * (1.0 - i / 6.0)
		tw.tween_property(_stage, "position", Vector2(_rng.randf_range(-p, p), _rng.randf_range(-p, p)), 0.03)
	tw.tween_property(_stage, "position", Vector2.ZERO, 0.04)


# ---------------------------------------------------------------- slapstick

## Cells whose symbol is about to change.
func _changed_cells(g: Array) -> Array:
	var out: Array = []
	for c in 3:
		for r in 3:
			if g[c][r] != _shown[c][r]:
				out.append(Vector2i(c, r))
	return out


## The physical comedy before a reaction lands: flushed things swirl into the toilet, farted things
## fly off the screen, blown-up things burst, the clowns turn the whole grid a quarter turn.
func _gag(e: Dictionary, changed: Array) -> void:
	var k := 0.35 if turbo else 1.0
	var kind: String = e["kind"]
	var src: Vector2i = e["cells"][0]
	if kind == "stand":
		await _stand_up(e)
		return
	if kind == "clown":
		_stand_clear()  # the grid turns: her reel isn't a reel any more
		# Every cell slides to where the quarter turn puts it, (c, r) -> (2 - r, c), spinning as it goes.
		# Only the symbols travel: the cells' boxes go see-through for the turn (owner, 2026-12-11: the
		# sliding parchment boxes overlapped and cut the symbols off), then get their colours back.
		var tw := create_tween().set_parallel()
		var cols := {}
		for c in 3:
			for r in 3:
				var bg: ColorRect = _cell_bg[c][r]
				cols[bg] = bg.color
				bg.color.a = 0.0
				tw.tween_property(bg, "position", GRID_POS + Vector2((2 - r) * CELL + 3, c * CELL), 0.5 * k).set_trans(Tween.TRANS_BACK)
				var tr: TextureRect = _cells[c][r]
				tw.tween_property(tr, "rotation", TAU, 0.5 * k)
		await tw.finished
		for c in 3:
			for r in 3:
				_cell_bg[c][r].position = GRID_POS + Vector2(c * CELL + 3, r * CELL)
				_cell_bg[c][r].color = cols[_cell_bg[c][r]]
		return
	if kind == "fart":
		_screen_flash(Color("7fbf3f"), 0.35)
		for cell in e["cells"].slice(0, 2):
			for i in 4:
				_emoji_fly("dash", _cell_center(cell), Vector2(_rng.randf_range(-160, 160), _rng.randf_range(-140, -40)), Color("a8e06a"))
	elif kind == "fire":
		_screen_flash(Color("ff8a3d"), 0.45)
		for i in 3:
			_emoji_fly("boom", _cell_center(src), Vector2(_rng.randf_range(-90, 90), _rng.randf_range(-160, -60)), Color(1, 0.7, 0.3))
	elif kind == "sneeze":
		_emoji_fly("sneeze", _cell_center(src) + Vector2(0, -80), Vector2(0, -40), Color.WHITE, 1.8)
	elif kind == "boom":
		_screen_flash(Color.WHITE, 0.8)
		_emoji_fly("boom", _cell_center(src), Vector2.ZERO, Color.WHITE, 3.0)
		for i in 3:
			_emoji_fly("skull", _cell_center(src), Vector2(_rng.randf_range(-260, 260), _rng.randf_range(-260, -80)), Color.WHITE)
	var gone: Array = []
	for cell in changed:
		if kind in ["fart", "boom", "flush", "fire", "sneeze"]:
			gone.append(cell)
	if gone.is_empty():
		return
	var tw := create_tween().set_parallel()
	for cell in gone:
		var tr: TextureRect = _cells[cell.x][cell.y]
		match kind:
			"flush":
				tw.tween_property(tr, "position", tr.position + Vector2(src - cell) * CELL, 0.4 * k).set_ease(Tween.EASE_IN)
				tw.tween_property(tr, "rotation", TAU * 3, 0.4 * k)
				tw.tween_property(tr, "scale", Vector2(0.05, 0.05), 0.4 * k).set_ease(Tween.EASE_IN)
			"fart", "sneeze":
				# blown OUT of the screen: lift it above the CRT glass first, or the glass draws the part
				# still inside bent and shifted and the symbol shows a hard cut at the screen's edge
				tr.reparent(_popups)
				tw.tween_property(tr, "position", tr.position + Vector2(_rng.randf_range(-200, 200), -420), 0.45 * k).set_ease(Tween.EASE_IN)
				tw.tween_property(tr, "rotation", _rng.randf_range(-8.0, 8.0), 0.45 * k)
			"boom", "fire":
				# burns away from the edges in, with a glowing rim (calm mode: a quick fade)
				var mat := tr.material as ShaderMaterial
				tw.tween_property(tr, "scale", Vector2(1.15, 1.15), 0.45 * k)
				if mat != null and _fx > 0.5:
					tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("burn", v), 0.0, 1.0, 0.45 * k)
				else:
					tw.tween_property(tr, "modulate:a", 0.0, 0.25 * k)
	await tw.finished
	for cell in gone:
		var tr: TextureRect = _cells[cell.x][cell.y]
		if tr.get_parent() != _cell_bg[cell.x][cell.y]:
			tr.modulate.a = 0.0  # gone: junk refills the hole and resets it
			tr.reparent(_cell_bg[cell.x][cell.y])
			tr.position = ICON_POS


## GRANDMA STANDS UP: she stretches to the height of her reel (her back cracks), then the whole reel
## is Grandma, framed in gold until the next spin.
func _stand_up(e: Dictionary) -> void:
	var k := 0.35 if turbo else 1.0
	var at: Vector2i = e["cells"][0]
	var c := at.x
	var tall := TextureRect.new()
	tall.texture = TLArt.sticker("grandma", 160)
	tall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tall.stretch_mode = TextureRect.STRETCH_SCALE  # stretched, not scaled: she's taller, not bigger
	tall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tall.position = GRID_POS + Vector2(c * CELL, at.y * CELL) + ICON_POS
	tall.size = Vector2(ICON, ICON)
	_stage.add_child(tall)
	_stage.move_child(tall, _crt.get_index())  # under the CRT glass, with the reels
	(_cells[c][at.y] as TextureRect).modulate.a = 0.0
	sfx.play("slide", 0.75)  # the long stretch up
	var tw := tall.create_tween().set_parallel()
	tw.tween_property(tall, "position:y", GRID_POS.y + 10.0, 0.5 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tall, "size:y", CELL * 3 - 20.0, 0.5 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for r in 3:
		if r != at.y:
			tw.tween_property(_cells[c][r], "modulate:a", 0.0, 0.25 * k)
	await tw.finished
	sfx.play("bigbell", 1.1)  # she's up
	sfx.play("crunch", 0.7, -4.0)  # her back
	_shake(7.0)
	_screen_flash(GOLD, 0.3)
	_spill(GOLD, 0.7, 1.2)
	await _wait(0.5)
	var out := tall.create_tween()
	out.tween_property(tall, "modulate:a", 0.0, 0.25 * k)
	out.tween_callback(tall.queue_free)
	var fr := _stand_frames[c] as Control
	fr.visible = true
	fr.modulate.a = 1.0
	var pulse := fr.create_tween().set_loops(3)
	pulse.tween_property(fr, "modulate:a", 0.35, 0.09)
	pulse.tween_property(fr, "modulate:a", 1.0, 0.09)
	_explain("stand", "EXPANDING WILD: now and then a Grandma who lands stands up and fills her whole reel. All 3 are wild for this spin, tumbles included. (She's stretching her back.)",
		func() -> Rect2: return (_stand_frames[c] as Control).get_global_rect())


func _stand_clear() -> void:
	for f in _stand_frames:
		(f as Control).visible = false


## A cartoon squash on cells that just turned into something else.
func _boing(cells: Array) -> void:
	for cell in cells:
		var tr: TextureRect = _cells[cell.x][cell.y]
		tr.scale = Vector2(1.5, 0.6)
		tr.create_tween().tween_property(tr, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _grandma_check(e: Dictionary) -> void:
	var g: Array = e["grid"]
	for c in 3:
		for r in 3:
			if g[c][r] != &"grandma":
				continue
			var cell := Vector2i(c, r)
			for hit in e["cells"]:
				var d: Vector2i = hit - cell
				if absi(d.x) + absi(d.y) == 1 or (e["kind"] == "fart" and d.y == 0):
					_popup(TLJokes.pick("grandma"), _cell_center(cell), Color("c9b6ff"), 22)
					return


func _screen_flash(col: Color, alpha: float) -> void:
	_flash_rect.color = Color(col, alpha * _fx)
	_flash_rect.create_tween().tween_property(_flash_rect, "color:a", 0.0, 0.45)


## An emoji that pops out and flies along `vel` (pixels over its life), fading.
func _emoji_fly(icon: String, at: Vector2, vel: Vector2, tint: Color, grow := 1.0) -> void:
	var t := TextureRect.new()
	t.texture = TLArt.tex(icon, 64) if EFFECT_GLYPHS.has(icon) else TLArt.sticker(icon, 64)
	t.modulate = tint
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size = Vector2(64, 64)
	t.pivot_offset = Vector2(32, 32)
	t.position = at - Vector2(32, 32)
	_popups.add_child(t)
	var tw := t.create_tween().set_parallel()
	tw.tween_property(t, "position", t.position + vel, 0.8).set_ease(Tween.EASE_OUT)
	tw.tween_property(t, "scale", Vector2(grow, grow), 0.8)
	tw.tween_property(t, "rotation", _rng.randf_range(-3.0, 3.0), 0.8)
	tw.tween_property(t, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(t.queue_free)


## Things falling from the top of the screen (lemons, coins, money bags).
func _rain(icon: String, count: int) -> void:
	for i in int(count * _fx * _fx):
		var t := TextureRect.new()
		var px := _rng.randi_range(6, 12) * 6  # a few sizes only: each sticker size is baked once
		t.texture = TLArt.tex(icon, px) if EFFECT_GLYPHS.has(icon) else TLArt.sticker(icon, px)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.size = Vector2(px, px)
		t.pivot_offset = Vector2(px, px) * 0.5
		t.position = Vector2(_rng.randf_range(0, 1240), _rng.randf_range(-500, -60))
		_popups.add_child(t)
		var dur := _rng.randf_range(1.2, 2.2)
		var tw := t.create_tween().set_parallel()
		tw.tween_property(t, "position:y", 760.0, dur).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(t, "rotation", _rng.randf_range(-6.0, 6.0), dur)
		tw.chain().tween_callback(t.queue_free)


func _refresh_stats() -> void:
	_stats_label.text = "farts %d  ·  booms %d  ·  poops made %d  ·  nothings %d" % [m.farts, m.explosions, m.poops_made, _nopes]


func _set_coins(v: int) -> void:
	shown_coins = v
	_refresh_top()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds * (0.35 if turbo else 1.0) * (0.75 if auto else 1.0) * _chain_pace).timeout


func _say(bbcode: String) -> void:
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(bbcode, "", true)  # (the ticker: no keycaps)
	bbcode = _keys(bbcode)
	_log.append_text(bbcode + "\n")
	var e := RichTextLabel.new()
	e.bbcode_enabled = true
	e.fit_content = true
	e.scroll_active = false
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for f in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		e.add_theme_font_size_override(f, 14)
	_cap_pad(e)
	e.set_meta("spin", _spin_no)
	e.set_meta("born", Engine.get_process_frames())
	e.append_text(bbcode)
	_feed.add_child(e)
	e.self_modulate = Color(1.7, 1.55, 1.0)  # a new line arrives bright, then settles
	e.create_tween().tween_property(e, "self_modulate", Color.WHITE, 0.6)
	_feed_trim.call_deferred()
	_ticker.text = plain.to_upper()
	_ticker.reset_size()
	_ticker.position.x = _ticker_box.size.x


func _draw_lines() -> void:
	# The numbered payline markers on both sides of the reel window; lit when that line pays.
	var lit := {}
	for l in _lit_lines:
		lit[l["line"]] = l["kind"] != "lemon2"
	var font := ThemeDB.fallback_font
	var cols := [Color("ff4d6d"), Color("4dc3ff"), Color("7dff6e"), Color("ffb03b"), Color("d47bff")]
	var ends := {0: [CELL * 0.5, CELL * 0.5], 1: [CELL * 1.5, CELL * 1.5], 2: [CELL * 2.5, CELL * 2.5], 3: [6.0, CELL * 3 - 6], 4: [CELL * 3 - 6, 6.0]}
	for li in 5:
		for side in 2:
			var p := Vector2(-28.0 if side == 0 else CELL * 3 + 28.0, ends[li][side])
			var on: bool = lit.get(li, false)
			var col: Color = cols[li]
			draw_marker(p, col if on else col.darkened(0.55), on, font, li + 1)
	for l in _lit_lines:
		var pts: Array = TLMachine.LINES[l["line"]]
		var col := Color("fff176") if l["kind"] == "lemon2" else (GOLD if l["kind"] == "jackpot" else GREEN)
		var a := _cell_center(pts[0]) - GRID_POS
		var b := _cell_center(pts[2]) - GRID_POS
		var dir := (b - a).normalized()
		_lines_layer.draw_line(a - dir * 61, b + dir * 61, Color(0.12, 0.06, 0.05, 0.8), 13.0)  # dark edge: reads on bright paper
		_lines_layer.draw_line(a - dir * 60, b + dir * 60, Color(col, 0.9), 8.0)


func draw_marker(p: Vector2, col: Color, on: bool, font: Font, n: int) -> void:
	if on:
		TLCabinet.soft_circle(_lines_layer, p, 26.0, Color(col, 0.6))
	_lines_layer.draw_circle(p, 13.0, col)
	_lines_layer.draw_circle(p, 13.0, Color.BLACK, false, 2.0)
	_lines_layer.draw_string(font, p + Vector2(-5, 6), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.BLACK)


func _refresh() -> void:
	_refresh_top()
	_refresh_stats()
	for c in 3:
		for r in 3:
			var cell := Vector2i(c, r)
			(_pins[c][r] as TextureRect).visible = cell == _hold_cell()
			(_pins[c][r] as TextureRect).modulate = Color.WHITE
			var bg: ColorRect = _cell_bg[c][r]
			if not busy:
				bg.color = REEL
			(_frames[c][r] as Panel).visible = cell == _hold_cell()
	_pull_btn.disabled = not m.can_spin()
	_pull_btn.text = "FREE SPIN" if m.free_spins > 0 else "SPIN"
	_refresh_gauges()
	var r := m.rank()
	_rank_label.text = "RANK: " + m.rank_title().to_upper()
	for gid in _game_btns:
		var gb: Button = _game_btns[gid]
		var open := m.game_unlocked(gid)
		gb.set_pressed_no_signal(gid == m.game)
		gb.text = GAME_SHORT[gid] if open else "LOCKED"
		gb.modulate = Color.WHITE if open else Color(0.6, 0.6, 0.6)
		_tip(gb, _game_tip.bind(gid))
	if r < TLMachine.RANKS.size() - 1:
		var lo: int = TLMachine.RANKS[r][0]
		var hi: int = TLMachine.RANKS[r + 1][0]
		var want := 100.0 * (m.total_wagered - lo) / float(hi - lo)
		if want > _rank_bar.value and want - _rank_bar.value < 60.0:
			_rank_bar.create_tween().tween_property(_rank_bar, "value", want, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_rank_bar.value = want
		var opens := ""
		for gid in TLMachine.GAMES:
			if int(TLMachine.GAMES[gid]["rank"]) == r + 1:
				opens = " + " + String(TLMachine.GAMES[gid]["title"])
		_rank_next.text = "bet %d more to unlock bet %d%s" % [hi - m.total_wagered, TLMachine.BETS[TLMachine.RANKS[r + 1][2]], opens]
	else:
		_rank_bar.value = 100.0
		_rank_next.text = "top rank. the machine fears you."
	var pay_bet := m.free_bet if m.free_spins > 0 else m.bet()
	for id in _pay_rows:
		(_pay_rows[id]["coins"] as Label).text = str(TLSymbols.pay3(id) * pay_bet)
	if _feat_rows.has("nudge"):
		(_feat_rows["nudge"] as Control).visible = m.game in TLMachine.NUDGE_GAMES
	_coach_update()
	_auto_btn.text = "AUTO: ON" if auto else "AUTO"
	if _turbo_btn:
		_turbo_btn.set_pressed_no_signal(turbo)  # on = pushed in and lit
	_bet_btns_update()


## BET -, BET + and MAX BET work whenever the machine is idle and you're not on free spins.
func _bet_btns_update() -> void:
	for b in _bet_btns:
		(b as Button).disabled = busy or m.free_spins > 0


func _refresh_top() -> void:
	_coins_label.text = "%d" % shown_coins
	(_win_label.get_parent().get_child(0) as Label).text = "WIN · HALF TO GRANDMA" if m.owed() > 0 else "WIN"
	_bet_label.text = ("F%d" % m.free_spins) if m.free_spins > 0 else "%d" % m.bet()
	var shown_pot: float = m.pot if _pot_hold < 0 else float(_pot_hold)
	_pot_label.text = "%d" % int(shown_pot)
	var k := clampf((shown_pot - m.pot_seed()) / (m.pot_cap() - m.pot_seed()), 0.0, 1.0)
	_pot_bar.size.x = 180.0 * k
	_pot_bar.color = GOLD.lerp(RED, clampf((k - 0.6) / 0.4, 0.0, 1.0))
	_pot_title_update()


## The pot's title alternates (like a real LED sign): your share, then MUST DROP BY.
func _pot_title_update() -> void:
	if _pot_title == null:
		return
	var b := m.free_bet if m.free_spins > 0 else m.bet()
	if _pot_flip < 2.5:
		_pot_title.text = "JACKPOT · YOUR SHARE %d%%" % int(round(100.0 * minf(1.0, float(b) / TLMachine.BETS[m.max_bet_index()])))
	else:
		_pot_title.text = "JACKPOT · MUST DROP BY %d" % int(m.pot_cap())


## The wallet always holds what the rules say you have (a gamble's stake counts as yours: leaving
## mid-gamble collects it, like the save does).
func _wallet_sync() -> void:
	if wallet == null:
		return
	var v := m.credits + m.at_stake
	if v != _wallet_last:
		_wallet_last = v
		wallet.set_money(v)


## " New game: X." when this rank opens one.
func _opens_text(r: int) -> String:
	for gid in TLMachine.GAMES:
		if int(TLMachine.GAMES[gid]["rank"]) == r:
			return " New game: %s (key %d)." % [TLMachine.GAMES[gid]["title"], TLMachine.GAME_ORDER.find(gid) + 1]
	return ""


func _currency() -> String:
	if wallet != null and wallet.has_method("currency_name"):
		return String(wallet.currency_name()).to_upper()
	return "MONEY" if wallet != null else "CREDITS"


## Give a control a hover tip: [title, body], a plain string, or a Callable returning either (live numbers).
func _tip(c: Control, t: Variant) -> void:
	c.set_meta("tip", t)
	c.tooltip_text = ""
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS


func _tip_owner() -> Control:
	var c := get_viewport().gui_get_hovered_control()
	while c != null:
		if c.has_meta("tip") and c.is_visible_in_tree():
			return c
		c = c.get_parent() as Control
	return null


func _tip_tick(delta: float) -> void:
	if Engine.has_meta("tl_no_hover"):
		return  # a test that mustn't depend on where the real mouse happens to be
	if _touch:  # a finger held still shows the tip of what's under it
		if _finger_down and not _hold_fired:
			_hold_t += delta
			if _hold_t >= HOLD_TIP:
				_hold_fired = true
				var o := _tip_owner()
				for ov: Control in [_help, _history, _over, _gamble, _book, _menu]:
					if ov != null and ov.visible and o != null and not ov.is_ancestor_of(o):
						o = null
				if o != null and not busy:
					_tip_show(o)
					_tip_for = o
					_swallow_release = true
					var held := get_viewport().gui_get_hovered_control()
					while held != null and not held is BaseButton and held != o:
						held = held.get_parent() as Control
					if held is BaseButton and not (held as BaseButton).disabled:
						(held as BaseButton).disabled = true  # a button forgets a press when switched off...
						(held as BaseButton).disabled = false  # ...so lifting the finger presses nothing
		return
	var c := _tip_owner() if _tip_armed and not busy else null  # no tips while the reels run (a symbol's tip would go stale)
	for o: Control in [_help, _history, _over, _gamble, _book]:  # an open screen covers the tips under it
		if o != null and o.visible and c != null and not o.is_ancestor_of(c):
			c = null
	if c != _tip_block:
		_tip_block = null
	if c != _tip_for:
		_tip_wait = 0.1 if (_tip_box.visible and c != null) else TIP_DELAY  # moving along a row: quick
		_tip_for = c
		_tip_box.visible = false
	if c == null or c == _tip_block or _tip_box.visible:
		return
	_tip_wait -= delta
	if _tip_wait <= 0.0:
		_tip_show(c)


func _tip_show(c: Control) -> void:
	var t: Variant = c.get_meta("tip")
	if t is Callable:
		t = (t as Callable).call()
	var title := ""
	var body := ""
	if t is Array:
		title = t[0]
		body = t[1]
	else:
		body = String(t)
	if body == "" and title == "":
		return
	_tip_title.text = _keys(title)
	_tip_title.visible = title != ""
	_coach.visible = false
	_tip_body.text = _keys(body)
	var font := _tip_body.get_theme_font("normal_font")
	var caps := 14.0 * (_keys(body + title).count("[bgcolor") as float)  # each keycap is a little wider than its letters
	var w := maxf(font.get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x,
		font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x) + caps
	_tip_body.custom_minimum_size.x = clampf(w + 2.0, 120.0, TIP_W)
	_tip_body.size = Vector2(_tip_body.custom_minimum_size.x, 0)
	_tip_box.modulate.a = 0.0
	_tip_box.visible = true
	_tip_place(c)
	_tip_place.call_deferred(c)  # again once the wrapped text has its real height
	_tip_box.create_tween().tween_property(_tip_box, "modulate:a", 1.0, 0.1)


func _tip_place(c: Control) -> void:
	if not is_instance_valid(c):
		return
	_tip_box.size = Vector2.ZERO
	_tip_box.reset_size()
	var xf := c.get_global_transform_with_canvas()  # where it is on the SCREEN (the machine may have slid)
	var r := Rect2(xf.origin, c.size * xf.get_scale())
	var sz := _tip_box.get_combined_minimum_size()
	var pos := Vector2(r.get_center().x - sz.x * 0.5, r.end.y + 8)
	var vp := get_viewport_rect().size
	if pos.y + sz.y > vp.y - 8.0:
		pos.y = r.position.y - sz.y - 8  # no room below: above
	pos.x = clampf(pos.x, 8.0, vp.x - 8.0 - sz.x)
	pos.y = clampf(pos.y, 8.0, vp.y - 8.0 - sz.y)
	_tip_box.position = pos - _off  # its layer sits with the picture


func _pot_pct() -> int:
	var b := m.free_bet if m.free_spins > 0 else m.bet()
	return int(round(100.0 * minf(1.0, float(b) / TLMachine.BETS[m.max_bet_index()])))


func _pay_tip(id: StringName) -> Array:
	return ["3 x " + TLSymbols.title(id).to_upper(), "Three in a line pay %d x your bet: %d at your bet now. The lines are the 3 rows and the 2 diagonals." % [TLSymbols.pay3(id), TLSymbols.pay3(id) * m.bet()]]


func _rank_tip() -> Array:
	var r := m.rank()
	var nxt := "" if r >= TLMachine.RANKS.size() - 1 else " Next: %s, after %d more bet." % [TLMachine.RANKS[r + 1][1], int(TLMachine.RANKS[r + 1][0]) - m.total_wagered]
	return ["RANK: " + m.rank_title().to_upper(), "It goes up with everything you BET (wins don't count). Each rank lets you bet more; some open a new game. It pays no money." + nxt]


## The reactions in plain words ("touching" = side by side or above / below, not diagonal).
const REACT_TIP := {
	"FART: the row is gone": "Two beans touching fart: their whole row is blown away, so that row can't pay.",
	"flushes its neighbours": "A toilet flushes every symbol touching it. Gone, for this spin.",
	"BOOM (a baby defuses)": "Dynamite blows up itself and everything touching it. A baby touching it defuses it.",
	"fish turns to bones": "A cat touching a fish eats it. The fish becomes bones, and bones pay more (somehow).",
	"eats fruit, drops poop": "A pigeon eats a fruit touching it and leaves a poop in its place.",
	"poop spreads": "With 2 or more poops on the screen, poop spreads to the symbols next to it.",
	"grid turns sideways": "Two clowns: the whole grid turns a quarter turn, so different symbols land on the lines.",
	"copies a neighbour": "A mirror becomes a copy of a symbol touching it.",
	"WILD, can't be hurt or held": "Grandma is WILD: she counts as any symbol in a line. No reaction can hurt her, and you can't HOLD her (a wild you keep every spin would break the machine). Now and then she stands up and fills her whole reel.",
	"all unwrap the same": "All the presents on the screen unwrap into the same random symbol.",
	"burns neighbours": "A candle burns what touches it. If it touches Grandma, she blows it out and makes a wish: x3.",
	"her lines pay x2": "Teeth touching Grandma: she puts them in, and every line through her pays x2.",
	"eats rats, x2 each": "A croc eats every rat touching it, and each rat eaten pays x2. The rats become bones.",
	"rats breed": "Two rats touching breed a third rat onto a piece of junk next to them.",
	"rat steals the ring": "A rat touching the ring steals it.",
	"clog: no flush": "Toilet paper touching a toilet clogs it: that toilet can't flush.",
}


const GAME_ABOUT := {
	"classic": "The original. Beans fart, toilets flush, a baby defuses the dynamite, Grandma is wild.",
	"birthday": "Grandma's party: presents unwrap into mystery symbols, candles burn things, her teeth double her lines.",
	"sewer": "Where everything you flushed ended up. Rats breed, the croc eats rats, a rat steals the ring.",
	"vip": "Gold cabinet, velvet rope, a butler. The same payouts as LEMONS, plus the butler's NUDGES: after a spin with no win he sometimes lets you move a reel down one. Very Important Pushing.",
}


func _game_tip(gid: String) -> Array:
	var title: String = TLMachine.GAMES[gid]["title"]
	var key := TLMachine.GAME_ORDER.find(gid) + 1
	if m.game_unlocked(gid):
		return ["%s (key %d)" % [title, key], GAME_ABOUT.get(gid, "") + (" You're playing this one." if gid == m.game else " Each game has its own reels, symbols and reactions.")]
	var need: int = int(TLMachine.GAMES[gid]["rank"])
	return ["LOCKED: " + title, "Opens at rank %s: bet %d more in total. %s" % [TLMachine.RANKS[need][1], maxi(0, int(TLMachine.RANKS[need][0]) - m.total_wagered), TLJokes.GAME_TEASE.get(gid, "")]]


## The first time something tricky happens, explain it once, pointing at it (when the screen is quiet).
func _explain(key: String, text: String, at: Callable) -> void:
	if _seen.has(key) or _explain_now.get("key", "") == key:
		return
	for e in _explain_q:
		if e["key"] == key:
			return
	_explain_q.append({"key": key, "text": text, "at": at})


## A spin started (or the player clicked): the explanation on screen has done its job.
func _explain_end() -> void:
	_explain_now = {}


## The feed shows only whole entries: the oldest drop off the top until the rest fit. No scrollbar,
## no half lines. Everything is still in the history (L).
func _feed_trim() -> void:
	_feed_dim()
	while _feed.get_child_count() > 8:  # the height check is in _process
		var old := _feed.get_child(0)
		_feed.remove_child(old)
		old.queue_free()


## This spin's entries are bright; older ones step back.
func _feed_dim() -> void:
	for e in _feed.get_children():
		e.modulate.a = 1.0 if int(e.get_meta("spin", -1)) == _spin_no else 0.5


func _toggle_history() -> void:
	_help.visible = false
	_book.visible = false
	_history.visible = not _history.visible


## GRANDMA'S NOTEBOOK (N): your records at this machine, written plainly. No money changes hands.
func _toggle_book() -> void:
	_help.visible = false
	_history.visible = false
	if not _book.visible:
		_book_fill()
	_book.visible = not _book.visible


const INK := Color("2a2140")
const INK_FAINT := Color("6d6280")
const MONTHS := ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


func _book_fill() -> void:
	var box: VBoxContainer = _book.get_child(0)
	for ch in box.get_children():
		box.remove_child(ch)
		ch.queue_free()
	var bk := m.book
	_label(box, "GRANDMA'S NOTEBOOK", 30, Color("7a1422"))
	_rich(box, _keys("Everything you've done at this machine, written down plainly. She never forgets. " + ("(N) closes." if not _touch else "Tap outside to close."), true), 14, INK_FAINT)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	box.add_child(cols)
	var bet := m.total_wagered - int(bk["since_wagered"])
	var won := int(bk["won"])
	var lost := bet - won
	var secs := float(bk["seconds"])
	var d := Time.get_date_dict_from_unix_time(int(bk["since"]))
	var money := _book_col(cols, "TIME AND MONEY" + ("" if wallet == null else " (%s)" % _currency()))
	_book_row(money, "Notebook started", "%d %s %d" % [d["day"], MONTHS[d["month"]], d["year"]])
	_book_row(money, "Kept you company", _clock(int(secs)))
	_book_row(money, "Spins", _num(int(bk["spins"])))
	_book_row(money, "Bet, in total", _num(bet))
	_book_row(money, "Won back", _num(won))
	if lost >= 0:
		_book_row(money, "Lost, all told", _num(lost), Color("b3122e"))
	else:
		_book_row(money, "Ahead, somehow", _num(-lost), Color("1d7a3e"))
	if lost > 0 and secs >= 600.0:
		_book_row(money, "That's about", "%s an hour" % _num(int(lost / (secs / 3600.0))), Color("b3122e"))
	_book_row(money, "Biggest win", _num(m.best_win))
	_book_row(money, "Best win for the bet", "x%d" % int(bk["best_x"]))
	if wallet == null and m.owed() > 0:
		_book_row(money, "You owe Grandma", _num(m.owed()), Color("6b3fa0"))
	var life := _book_col(cols, "WHAT HAPPENED TO YOU")
	_book_row(life, "Longest losing streak", _many(int(bk["dry_best"]), "spin") + " in a row")
	_book_row(life, "Longest tumble chain", _many(int(bk["chain_best"]), "tumble"))
	_book_row(life, "Grandma stood up", _many(int(bk["stood"]), "time"))
	_book_row(life, "Her handbag", "%d (best %s)" % [int(bk["bags"]), _num(int(bk["bag_best"]))])
	_book_row(life, "Her purse", "%d (the GRAND: %d)" % [int(bk["purses"]), int(bk["grands"])])
	_book_row(life, "Piggy banks broken", str(int(bk["pigs"])))
	_book_row(life, "Jackpots", str(int(bk["pots"])))
	_book_row(life, "Bonus wheels, frenzies", "%d, %d" % [int(bk["wheels"]), int(bk["frenzies"])])
	if int(bk["nudges"]) > 0 or m.rank() >= int(TLMachine.GAMES["vip"]["rank"]):  # not before LEMONS VIP is open
		_book_row(life, "The butler's nudges", "%d (%s won)" % [int(bk["nudges"]), _many(int(bk["nudge_wins"]), "spin")])
	_book_row(life, "Double or poo", "%s, %s" % [_many(int(bk["lemons"]), "lemon"), _many(int(bk["poos"]), "poo")])
	_book_row(life, "Farts, booms, poops", "%d, %d, %d" % [m.farts, m.explosions, m.poops_made])
	var mood := "new" if bet == 0 else ("up" if lost < 0 else "down")
	var say := _label(box, TLJokes.BOOK_SAYS[mood].pick_random(), 17, Color("7a1422"))
	say.size_flags_vertical = Control.SIZE_EXPAND_FILL
	say.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_book_fit()


## Shrink the page to its lines and centre it (old lines leave at the end of this frame).
func _book_fit() -> void:
	await get_tree().process_frame
	_book.reset_size()
	_book.position = ((Vector2(1280, 720) - _book.size) * 0.5).round()


func _book_col(parent: Node, title: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size.x = 380
	parent.add_child(v)
	var t := _label(v, title, 15, Color("7a1422"))
	t.custom_minimum_size.y = 26
	return v


## One ruled line of the notebook: what, and the number.
func _book_row(parent: Node, what: String, value: String, col := INK) -> void:
	var line := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = Color("a9bfdc")  # the blue rule of a school notebook
	st.border_width_bottom = 1
	st.content_margin_top = 3
	st.content_margin_bottom = 2
	line.add_theme_stylebox_override("panel", st)
	parent.add_child(line)
	var row := HBoxContainer.new()
	line.add_child(row)
	var a := _label(row, what, 15, INK_FAINT)
	a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := _label(row, value, 16, col)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


## "1 time", "3 times".
func _many(n: int, what: String) -> String:
	return "%s %s" % [_num(n), what if n == 1 else what + "s"]


## 12345 -> "12,345".
func _num(v: int) -> String:
	var digits := str(absi(v))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.right(3) + out
		digits = digits.left(digits.length() - 3)
	return ("-" if v < 0 else "") + digits + out


## GRANDMA'S PIGGY BANK: a little LED box with the pig, what's inside, and how soon it MUST break.
func _build_pig() -> void:
	var r := Rect2(40, 558, 104, 82)  # clear of the payline markers (x 150+)
	TLCabinet.well(_stage, r)
	_pig_box = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color("050307")
	st.border_color = Color("6b5a2a")
	st.set_border_width_all(2)
	st.set_corner_radius_all(6)
	_pig_box.add_theme_stylebox_override("panel", st)
	_pig_box.position = r.position
	_pig_box.size = r.size
	_stage.add_child(_pig_box)
	_tip(_pig_box, func() -> Array:
		return ["GRANDMA'S PIGGY BANK", "4%% of every bet you make drops into it (%d inside). It MUST break within %d more spins, maybe sooner, and then all of it is yours. Bigger bets fill it faster. It keeps between visits." % [int(m.pig), m.pig_left()]])
	_pig_icon = TextureRect.new()
	_pig_icon.texture = TLArt.tex("pig", 48)
	_pig_icon.position = Vector2(3, 5)
	_pig_icon.size = Vector2(44, 44)
	_pig_icon.pivot_offset = Vector2(23, 30)
	_pig_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pig_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pig_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(_pig_icon)
	var t := Label.new()
	t.text = "PIGGY"
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Color("b9a46a"))
	t.position = Vector2(52, 3)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(t)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Lucida Console", "Courier New", "monospace"])
	font.font_weight = 700
	_pig_label = Label.new()
	_pig_label.add_theme_font_override("font", font)
	_pig_label.add_theme_font_size_override("font_size", 20)
	_pig_label.add_theme_color_override("font_color", Color("ff8fb1"))
	_pig_label.add_theme_color_override("font_shadow_color", Color(Color("ff8fb1"), 0.35))
	_pig_label.add_theme_constant_override("shadow_outline_size", 4)
	_pig_label.add_theme_constant_override("shadow_offset_x", 0)
	_pig_label.add_theme_constant_override("shadow_offset_y", 0)
	_pig_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pig_label.position = Vector2(46, 18)
	_pig_label.size = Vector2(52, 28)
	_pig_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(_pig_label)
	_pig_note = Label.new()
	_pig_note.add_theme_font_size_override("font_size", 10)
	_pig_note.add_theme_color_override("font_color", Color("b9a46a"))
	_pig_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pig_note.position = Vector2(2, 50)
	_pig_note.size = Vector2(100, 14)
	_pig_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(_pig_note)
	var bar_bg := ColorRect.new()
	bar_bg.color = Color("1c1622")
	bar_bg.position = Vector2(8, 68)
	bar_bg.size = Vector2(88, 6)
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(bar_bg)
	_pig_bar = ColorRect.new()
	_pig_bar.position = bar_bg.position
	_pig_bar.size = Vector2(0, 6)
	_pig_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pig_box.add_child(_pig_bar)


## Show the pig: what's inside (the full amount while a break is still to be shown) and the
## countdown to the spin it MUST break by.
func _pig_refresh(inside := -1, spins := -1) -> void:
	if _pig_label == null:
		return
	var v := int(m.pig) if inside < 0 else inside
	var n := m.pig_spins if spins < 0 else spins
	_pig_label.text = str(v)
	var left := maxi(0, TLMachine.PIG_MAX - n)
	_pig_note.text = "BREAKS NOW" if left == 0 else "MUST BREAK IN %d" % left
	var k := clampf(float(n) / TLMachine.PIG_MAX, 0.0, 1.0)
	_pig_bar.size.x = 88.0 * k
	_pig_bar.color = Color("ff8fb1").lerp(RED, clampf((k - 0.6) / 0.4, 0.0, 1.0))
	_pig_note.add_theme_color_override("font_color", RED if left <= 25 else Color("b9a46a"))


## A paid spin: a coin drops into the pig, which wobbles.
func _pig_feed(res: Dictionary) -> void:
	if res["free"] or _pig_icon == null:
		return
	var full: bool = res["pig"] > 0
	_pig_refresh(res["pig"] + int(m.pig) if full else -1, _pig_spins_before if full else -1)
	if _fx < 0.5 or turbo:
		return
	var c := TextureRect.new()
	c.texture = TLArt.tex("coin", 24)
	c.size = Vector2(18, 18)
	c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var a := (_bet_label.get_parent() as Control).get_global_rect().get_center() - _stage.global_position
	var b := _pig_box.position + Vector2(26, 6)
	var top := Vector2(lerpf(a.x, b.x, 0.5), minf(a.y, b.y) - 90.0)
	c.position = a
	_stage.add_child(c)
	var tw := c.create_tween()  # 4% of the bet arcs over into the pig
	tw.tween_method(func(t: float) -> void: c.position = a.lerp(top, t).lerp(top.lerp(b, t), t), 0.0, 1.0, 0.45).set_ease(Tween.EASE_IN)
	tw.tween_callback(c.queue_free)
	tw.tween_callback(func() -> void: _punch(_pig_label, 0.5))
	if not _pig_busy:
		var w := _pig_icon.create_tween()
		w.tween_interval(0.2)
		w.tween_property(_pig_icon, "rotation", 0.18, 0.06)
		w.tween_property(_pig_icon, "rotation", -0.12, 0.08)
		w.tween_property(_pig_icon, "rotation", 0.0, 0.1)


## The pig MUST break: it shakes, cracks, and everything in it flies out. Then Grandma buys a new one.
func _pig_break(amount: int, bet: int) -> void:
	_pig_busy = true
	_trick("pig")
	var at := _pig_box.get_global_rect().get_center() + Vector2(-26, -10)
	_pig_note.text = "CRACK..."
	var sh := _pig_icon.create_tween()
	for i in 6:
		sh.tween_property(_pig_icon, "rotation", 0.22 if i % 2 == 0 else -0.22, 0.05)
	sh.tween_property(_pig_icon, "rotation", 0.0, 0.05)
	sfx.play("tease", 1.4)
	await _wait(0.4)
	sfx.play("crunch")
	sfx.play("stack")
	sfx.play("coin", 1.1)
	_emoji_fly("boom", at, Vector2(0, -20), Color.WHITE, 1.6)
	for i in (18 if _fx > 0.5 else 8):
		_emoji_fly("coin", at, Vector2(_rng.randf_range(40, 260), _rng.randf_range(-260, -40)), Color.WHITE)
	_pig_icon.modulate.a = 0.0
	_pig_label.text = "0"
	_pig_bar.size.x = 0.0
	var big := amount >= bet * 10
	if big:
		_shake(6.0)
		_marquee.party(2.5)
	var pig_top := _pig_box.get_global_rect()
	_popup("PIGGY BANK +%d" % amount, Vector2(pig_top.get_center().x + 60, pig_top.position.y - 54), Color("ff8fb1"), 34 if big else 30, true)
	_popup(TLJokes.pick("pig_break"), Vector2(pig_top.get_center().x + 60, pig_top.position.y - 20), TEXT, 20, true)
	_say("[color=#ff8fb1]GRANDMA'S PIGGY BANK BROKE:[/color] [color=#6ee7a0]+%d[/color], everything 4%% of your bets put in since the last one. %s" % [amount, TLJokes.pick("pig_say")])
	_explain("pig_break", "THE PIGGY BANK: 4%% of every bet goes in, and it must break within %d spins. When it does, you get all of it. Then a new pig starts from zero." % TLMachine.PIG_MAX,
		func() -> Rect2: return _pig_box.get_global_rect())
	await _wait(0.7)
	# a new pig
	_pig_icon.scale = Vector2(0.2, 0.2)
	_pig_icon.modulate.a = 1.0
	var pop := _pig_icon.create_tween()
	pop.tween_property(_pig_icon, "scale", Vector2(1.15, 1.15), 0.18).set_ease(Tween.EASE_OUT)
	pop.tween_property(_pig_icon, "scale", Vector2.ONE, 0.12)
	sfx.play("plop", 1.2)
	_pig_refresh()
	_pig_busy = false


## A rounded card on the side panel with a gold heading; returns its content box.
func _card(parent: Node, title: String, note := "") -> VBoxContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PANEL
	st.set_corner_radius_all(10)
	st.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", st)
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	_label(head, title, 15, GOLD)
	if note != "":
		var n := _label(head, note, 12, DIM)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return v


func _icon(parent: Node, id: StringName, px: int) -> TextureRect:
	var ic := TextureRect.new()
	ic.texture = TLArt.tex(String(id), px)
	ic.custom_minimum_size = Vector2(px + 2, px + 2)
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_tip(ic, [TLSymbols.title(id).to_upper(), TLSymbols.desc(id)])
	parent.add_child(ic)
	return ic


## The paytable: what 3 on a line pay at your bet (the multiplier is in the tooltip), then the
## special rules as icon chips (the full sentence is in each chip's tooltip).
func _build_paytable(parent: Node) -> void:
	var card := _card(parent, "PAYTABLE", "3 in a line, at your bet")
	_make_foldable(card, "pay", "what pays  ·  " + ("click" if not _touch else "tap"))
	_pay_grid = GridContainer.new()
	_pay_grid.columns = 5
	_pay_grid.add_theme_constant_override("h_separation", 4)
	_pay_grid.add_theme_constant_override("v_separation", 0)
	card.add_child(_pay_grid)
	var sep := HSeparator.new()
	sep.modulate = Color(1, 1, 1, 0.3)
	card.add_child(sep)
	var chips := GridContainer.new()
	chips.columns = 2
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 1)
	card.add_child(chips)
	var lines_chip := _chip(chips, [], "5 PAYLINES", LINES_TIP)
	var lines := Control.new()
	lines.custom_minimum_size = Vector2(46, 22)
	lines.draw.connect(_draw_mini_lines.bind(lines))
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines_chip.add_child(lines)
	lines_chip.move_child(lines, 0)
	_lines_chip = lines_chip
	_chip(chips, [&"grandma"], "WILD, EXPANDS", "GRANDMA is WILD: she counts as any symbol. Now and then she stands up and fills her whole reel (an EXPANDING WILD).")
	_chip(chips, [&"lemon", &"lemon", &"lemon"], "JACKPOT", "3 lemons in a line win the JACKPOT (your share of it).")
	_junk_chip = _chip(chips, TLMachine.FILLER["classic"], "x1", JUNK_TIP)
	var cherries := _chip(chips, [&"cherry", &"cherry"], "x1 ", "")
	# one chip, two ways to get your bet back: 2 cherries, or 3 of the same junk
	var at := 0
	for ch in cherries.get_children():
		cherries.remove_child(ch)
		_junk_chip.add_child(ch)
		_junk_chip.move_child(ch, at)
		at += 1
	cherries.queue_free()
	_tip(_junk_chip, ["YOUR BET BACK (x1)", "2 cherries in a line pay x1. " + JUNK_TIP])
	_chip(chips, [&"bell", &"bell", &"bell"], "BONUS WHEEL", "A bell on each reel: spin the BONUS WHEEL.")
	_chip(chips, [&"coin"], "3 PICK · 4+ HOLD&SPIN", "Exactly 3 COINS: GRANDMA'S HANDBAG, a pick bonus. 4 or more: HOLD & SPIN (Grandma's Purse).")
	_chip(chips, [&"toilet", &"toilet", &"toilet"], "7 FREE x2", "A toilet on each reel: 7 FREE SPINS, all wins x2.")
	_chip(chips, [&"sparkles"], "TUMBLES x1 x2 x3", "TUMBLES: winners pop, new symbols drop in, and each new win pays more: x1, x2, x3...")


## A paytable rule: small icons and a few words; the whole sentence on hover.
func _chip(parent: Node, ids: Array, text: String, tip: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.custom_minimum_size = Vector2(185, 22)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	_tip(row, [text, tip])
	for id in ids:
		var ic := TextureRect.new()
		ic.texture = TLArt.tex(String(id), 16)
		ic.custom_minimum_size = Vector2(18, 18)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ic)
	var l := _label(row, "  " + text, 13, TEXT)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


## A tiny 3x3 with the 5 paylines, in the same colours as the markers on the reels.
func _draw_mini_lines(c: Control) -> void:
	var cols := [Color("ff4d6d"), Color("4dc3ff"), Color("7dff6e"), Color("ffb03b"), Color("d47bff")]
	var at := func(x: int, y: int) -> Vector2: return Vector2(7 + x * 16, 7 + y * 16)
	c.draw_set_transform(Vector2(12, 0), 0.0, Vector2(0.48, 0.48))  # drawn at half size, in a 22 px chip
	c.draw_rect(Rect2(0, 0, 46, 46), Color("0b0710"))
	for i in 3:
		c.draw_line(at.call(0, i), at.call(2, i), cols[i], 2.0)
	c.draw_line(at.call(0, 0), at.call(2, 2), cols[3], 2.0)
	c.draw_line(at.call(0, 2), at.call(2, 0), cols[4], 2.0)
	for x in 3:
		for y in 3:
			c.draw_circle(at.call(x, y), 3.0, REEL)


## What touching symbols do, as icons and a few words. Each row lights up when it happens.
func _build_reactions(parent: Node) -> void:
	var card := _card(parent, "SYMBOL REACTIONS", "when they touch")
	_make_foldable(card, "react", "who hates whom  ·  " + ("click" if not _touch else "tap"))
	_react_grid = GridContainer.new()
	_react_grid.columns = 2
	_react_grid.add_theme_constant_override("h_separation", 8)
	_react_grid.add_theme_constant_override("v_separation", 1)
	card.add_child(_react_grid)
	var most := 0
	for gid in TLMachine.GAME_ORDER:
		var have := []
		for r in m.reels_of(gid):
			for sym in r:
				if not have.has(sym):
					have.append(sym)
		most = maxi(most, _react_count(have))
	_react_grid.custom_minimum_size.y = ceili(most / 2.0) * 21  # so the cards below never move when you switch games


func _react_count(have: Array) -> int:
	var n := 0
	for rx in REACTIONS:
		var ok := true
		for id in rx[0]:
			ok = ok and have.has(id)
		if ok:
			n += 1
	return n


## Light up a side-panel row for a moment (a reaction or a paying symbol just happened).
func _light(c: Variant) -> void:
	if c == null:
		return
	var ctrl: Control = c
	ctrl.modulate = Color(2.2, 2.0, 0.9)
	ctrl.create_tween().tween_property(ctrl, "modulate", Color.WHITE, 1.2)
	_punch(ctrl, 0.8)  # and it jumps, so the eye finds it


## A key label in the corner of a button, so every control says its shortcut.
func _crt_update() -> void:
	(_screen_fx.material as ShaderMaterial).set_shader_parameter("amt", 1.0 if _fx > 0.5 else 0.45)
	for col in _cell_mats:
		for mat in col:
			(mat as ShaderMaterial).set_shader_parameter("amt", 1.0 if _fx > 0.5 else 0.3)
	var mat := _crt.material as ShaderMaterial
	mat.set_shader_parameter("strength", 1.0 if _fx > 0.5 else 0.5)
	mat.set_shader_parameter("flicker", 1.0 if _fx > 0.5 else 0.0)


func _toggle_turbo() -> void:
	turbo = not turbo
	_refresh()


func _keycap(b: Button, key: String) -> void:
	if _touch:
		return  # no keyboard: no key badges
	var l := Label.new()
	l.text = key
	l.add_theme_font_size_override("font_size", 10)
	l.add_theme_color_override("font_color", Color(1, 1, 1, 0.9))
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0.4)
	st.set_corner_radius_all(4)
	st.content_margin_left = 4
	st.content_margin_right = 4
	l.add_theme_stylebox_override("normal", st)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(l)
	l.reset_size()
	var place := func() -> void: l.position = Vector2(b.size.x - l.size.x - 7, 5)
	place.call()
	b.resized.connect(place)


## First-time hints: one at a time, pointing at the thing, gone once you've done it.
func _coach_update() -> void:
	if _coach == null:
		return
	if _tip_box.visible:  # one bubble at a time: the hover tip wins, the hint waits (and its clock stops)
		_coach.visible = false
		return
	var text := ""
	var target := Rect2()
	_pop_prune()
	var quiet := not (_banner.visible and _banner.modulate.a > 0.05) and _pop_live.is_empty()
	var free := not busy and not _attract and not _over.visible and not _gamble.visible and not _help.visible and not _history.visible and not _book.visible
	if free and quiet and not auto and _explain_now.is_empty() and not _explain_q.is_empty():
		_explain_now = _explain_q.pop_front()
		_seen[_explain_now["key"]] = true
		_explain_t = 9.0
		_log.append_text("[color=#fff176]HOW IT WORKS:[/color] %s\n" % _keys(_explain_now["text"]))
	if free and not _explain_now.is_empty():
		text = _explain_now["text"]
		target = (_explain_now["at"] as Callable).call()
	elif free and quiet:
		match _coach_step:
			0:
				text = "PRESS SPACE TO SPIN\n(or yank the lever. it likes that)" if not _touch else "TAP SPIN\n(or yank the lever. it likes that)"
				target = _pull_btn.get_global_rect()
			1:
				text = ("CLICK" if not _touch else "TAP") + " A SYMBOL TO HOLD IT\nit stays put for the next spin"
				target = _cell_bg[1][0].get_global_rect()
			2:
				if _gamble_btn.visible:
					text = "DOUBLE IT OR LOSE IT (G)\n50/50. what could go wrong"
					target = _gamble_btn.get_global_rect()
	_coach.visible = text != ""
	if text == "":
		return
	var explaining := not _explain_now.is_empty()
	_coach.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if explaining else TextServer.AUTOWRAP_OFF
	_coach.custom_minimum_size.x = 320.0 if explaining else 0.0
	_coach.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if explaining else HORIZONTAL_ALIGNMENT_CENTER
	text = _keys(text, true)
	if _coach.text != text:
		_coach.text = text
		_coach.size = Vector2.ZERO
	_coach.reset_size()
	# The hold hint points UP at its symbol from below: above it are the displays and the ticker.
	# An explanation goes below what it explains when that's in the top half (the displays).
	var below := target.get_center().y < 360.0 if explaining else _coach_step == 1
	var pos := Vector2(target.get_center().x - _coach.size.x * 0.5,
		target.end.y + 14 if below else target.position.y - _coach.size.y - 14)
	pos.x = clampf(pos.x, 8.0, (1272.0 if explaining else 780.0) - _coach.size.x)
	if _coach.position != pos:
		_coach.position = pos
		var arrow: Polygon2D = _coach.get_child(0)
		arrow.position = Vector2(clampf(target.get_center().x - pos.x, 14.0, _coach.size.x - 14.0), 0.0 if below else _coach.size.y)
		arrow.scale.y = -1.0 if below else 1.0


# ---------------------------------------------------------------- building the screen

func _build() -> void:
	var bg := ColorRect.new()  # the room: a dim wall under a ceiling spot
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var room := Shader.new()
	room.code = TLCabinet.ROOM_SHADER
	var room_mat := ShaderMaterial.new()
	_room_mat = room_mat
	room_mat.shader = room
	room_mat.set_shader_parameter("wall", BG)
	bg.material = room_mat
	_room_bg = bg
	var bgl := CanvasLayer.new()  # the wall stays put when the machine slides
	bgl.layer = -1
	add_child(bgl)
	bgl.add_child(bg)
	_head_mats.append(room_mat)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	# the cabinet
	# Depth is faked with light: one ceiling light from the top left, shadows down-right.
	var sign_slab := TLCabinet.slab(_stage, Rect2(856, 6, 418, 708), Color("1e1729"), {"pad": 16.0, "rim": Color("4a4058"),
		"rim_w": 6.0, "radius": 14.0, "bevel": 4.0, "gloss": 0.5, "shadow": 16.0})  # the paytable sign on the wall
	_sign = sign_slab
	_sign_x0 = sign_slab.position.x
	_side_wall = TLCabinet.SideWall.new()
	_side_wall.size = Vector2(1280, 720)
	_stage.add_child(_side_wall)
	var cab := TLCabinet.slab(_stage, Rect2(26, 6, 752, 708), Color("5c0d18"), {"pad": 20.0, "rim": GOLD,
		"rim_w": 8.0, "radius": 28.0, "bevel": 6.0, "gloss": 1.0, "shadow": 20.0})
	_cab_mat = cab.material
	var inner := TLCabinet.slab(_stage, Rect2(40, 150, 724, 500), Color("7a1422"), {"radius": 18.0, "bevel": 7.0, "sunken": 1.0})
	var reel_mid := GRID_POS + Vector2(CELL * 1.5, CELL * 1.5)
	for s in [cab, inner]:
		var mat: ShaderMaterial = s.material
		mat.set_shader_parameter("glow_at", reel_mid - s.position)
		_spill_mats.append(mat)
	_spill_set(SPILL_COL, SPILL_BASE)
	_head_mats.append_array([_cab_mat, sign_slab.material])
	_marquee = TLCabinet.Marquee.new()
	_marquee.position = Vector2(46, 16)
	_marquee.size = Vector2(712, 80)
	_stage.add_child(_marquee)

	# meters
	_coins_label = TLCabinet.led(_stage, "CREDITS", Vector2(66, 102), 190, Color("ff3b30"))
	_bet_label = TLCabinet.led(_stage, "BET", Vector2(264, 102), 110, Color("ffb000"))
	_win_label = TLCabinet.led(_stage, "WIN", Vector2(382, 102), 160, Color("3dff7a"))
	_pot_label = TLCabinet.led(_stage, "JACKPOT", Vector2(550, 102), 188, GOLD)
	_pot_title = _pot_label.get_parent().get_child(0)
	(_coins_label.get_parent().get_child(0) as Label).text = _currency()
	_pot_label.get_parent().mouse_filter = Control.MOUSE_FILTER_PASS
	_tip(_pot_label.get_parent(), func() -> Array:
		return ["JACKPOT (the Sour Pot)", "Every bet adds a little to it. 3 lemons in a line win it, and it must drop before it reaches %d anyway. At your max bet you win all of it; smaller bets win a slice (right now %d%%)." % [int(m.pot_cap()), _pot_pct()]])
	_tip(_coins_label.get_parent(), func() -> Array:
		if wallet != null:
			return [_currency(), "Your money: the same money you carry outside. Every spin takes your bet straight out of it; every win goes straight in. Walk away any time (MENU)."]
		return ["CREDITS", "Your money. Every spin costs your bet. Fake money, real feelings." + ("" if m.owed() == 0 else " You owe Grandma %d." % m.owed())])
	_tip(_bet_label.get_parent(), func() -> Array:
		return ["BET", ("Free spins keep the bet they started with (%d)." % m.free_bet) if m.free_spins > 0 else
			"What one spin costs. Wins are paid as \"x your bet\", so a bigger bet means bigger wins (and bigger losses). Up / Down to change it. Your rank allows up to %d." % TLMachine.BETS[m.max_bet_index()]])
	_tip(_win_label.get_parent(), func() -> Array:
		return ["WIN", "What your last spin paid." + ("" if m.owed() == 0 else " While you owe Grandma (%d), she takes half of every win. Pay her back and it's all yours again." % m.owed())])
	_pot_bar = ColorRect.new()
	for led in [_coins_label, _bet_label, _win_label, _pot_label]:
		var box: Control = led.get_parent()
		_head_mats.append(TLCabinet.glass(box, Rect2(Vector2.ZERO, box.size)).material)
	_pot_bar.position = Vector2(4, 51)
	_pot_bar.size = Vector2(0, 3)
	_pot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pot_label.get_parent().add_child(_pot_bar)
	TLCabinet.well(_stage, Rect2(66, 166, 672, 26))
	_ticker_box = Control.new()
	_ticker_box.clip_contents = true
	_ticker_box.position = Vector2(66, 166)
	_ticker_box.size = Vector2(672, 26)
	_ticker_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_ticker_box)
	var tbg := ColorRect.new()
	tbg.color = Color("050307")
	tbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ticker_box.add_child(tbg)
	_ticker = Label.new()
	_ticker.add_theme_font_size_override("font_size", 16)
	_ticker.add_theme_color_override("font_color", Color("ffb000"))
	_ticker.add_theme_color_override("font_shadow_color", Color(1, 0.69, 0, 0.5))
	_ticker.add_theme_constant_override("shadow_outline_size", 6)
	_ticker.add_theme_constant_override("shadow_offset_x", 0)
	_ticker.add_theme_constant_override("shadow_offset_y", 0)
	_ticker.position.y = 1
	_ticker_box.add_child(_ticker)
	_head_mats.append(TLCabinet.glass(_stage, Rect2(66, 166, 672, 26), 0.06).material)

	# the reel window: chrome bezel, cream drums, the scrolling strips, the cells
	TLCabinet.slab(_stage, Rect2(GRID_POS - Vector2(14, 14), Vector2(CELL * 3 + 28, CELL * 3 + 28)), Color("0b0710"),
		{"pad": 8.0, "rim": Color("c9c9d6"), "rim_w": 10.0, "radius": 16.0, "bevel": 4.0, "sunken": 1.0, "shadow": 8.0})
	_shown = [[&"blank", &"blank", &"blank"], [&"blank", &"blank", &"blank"], [&"blank", &"blank", &"blank"]]
	for c in 3:
		var drum := ColorRect.new()
		drum.color = REEL
		drum.position = GRID_POS + Vector2(c * CELL + 3, 0)
		drum.size = Vector2(CELL - 6, CELL * 3)
		drum.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(drum)
		var layer := Control.new()
		layer.clip_contents = true
		layer.position = drum.position
		layer.size = drum.size
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.visible = false
		_stage.add_child(layer)
		var icons: Array = []
		for i in 4:
			var ic := TextureRect.new()
			ic.position = ICON_POS
			ic.size = Vector2(ICON, ICON * 1.25)  # stretched: motion blur on a budget
			ic.stretch_mode = TextureRect.STRETCH_SCALE
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.modulate = Color(1, 1, 1, 0.85)
			layer.add_child(ic)
			icons.append(ic)
		_spin_layers.append(layer)
		_spin_icons.append(icons)
	for c in 3:
		var col_cells: Array = []
		var col_bg: Array = []
		var col_pins: Array = []
		for r in 3:
			var cell := Vector2i(c, r)
			var cbg := ColorRect.new()
			cbg.color = REEL
			cbg.position = GRID_POS + Vector2(c * CELL + 3, r * CELL)
			cbg.size = Vector2(CELL - 6, CELL)
			cbg.gui_input.connect(_on_cell_input.bind(cell))
			cbg.mouse_entered.connect(_on_cell_hover.bind(cell, true))
			cbg.mouse_exited.connect(_on_cell_hover.bind(cell, false))
			_stage.add_child(cbg)
			# the drum's light, BEHIND the symbol (owner: "lets try behind"): the paper curves and
			# darkens, the symbols stay full colour on top of it
			var shade := ColorRect.new()
			var sm := ShaderMaterial.new()
			sm.shader = _drum_shader()
			sm.set_shader_parameter("row", float(r))
			shade.material = sm
			shade.size = cbg.size
			shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cbg.add_child(shade)
			var tr := TextureRect.new()
			tr.position = ICON_POS
			tr.size = Vector2(ICON, ICON)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.mouse_filter = Control.MOUSE_FILTER_PASS
			tr.pivot_offset = tr.size * 0.5
			var sway := ShaderMaterial.new()
			sway.shader = _sway_shader()
			sway.set_shader_parameter("phase", float(c * 3 + r) * 2.17)
			sway.set_shader_parameter("half_size", tr.size * 0.5)
			sway.set_shader_parameter("hover", 0.0)
			sway.set_shader_parameter("held", 0.0)
			sway.set_shader_parameter("burn", 0.0)
			sway.set_shader_parameter("outline", 1.0)
			sway.set_shader_parameter("flash", Color(1, 0.8, 0.2, 0))  # every symbol: dark outline + light rim (owner)
			sway.set_shader_parameter("amt", 1.0)
			sway.set_shader_parameter("aim", Vector2.ZERO)
			tr.material = sway
			if _cell_mats.size() <= c:
				_cell_mats.append([])
			_cell_mats[c].append(sway)
			var frame := Panel.new()
			var fs := StyleBoxFlat.new()
			fs.bg_color = Color(GOLD, 0.16)
			fs.border_color = GOLD
			fs.set_border_width_all(4)
			fs.set_corner_radius_all(12)
			fs.shadow_color = Color(GOLD, 0.55)
			fs.shadow_size = 10
			frame.add_theme_stylebox_override("panel", fs)
			frame.position = Vector2(4, 4)
			frame.size = Vector2(CELL - 14, CELL - 8)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.visible = false
			cbg.add_child(frame)  # before the icon: it frames the symbol from behind
			if _frames.size() <= c:
				_frames.append([])
			_frames[c].append(frame)
			cbg.add_child(tr)
			var pin := TextureRect.new()
			pin.texture = TLArt.tex("pin", 36)
			pin.position = Vector2(CELL - 46, 2)
			pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pin.visible = false
			cbg.add_child(pin)
			col_cells.append(tr)
			col_bg.append(cbg)
			col_pins.append(pin)
		_cells.append(col_cells)
		_cell_bg.append(col_bg)
		_pins.append(col_pins)
	_tease_frame = Panel.new()
	var tfs := StyleBoxFlat.new()
	tfs.bg_color = Color(0, 0, 0, 0)
	tfs.border_color = GOLD
	tfs.set_border_width_all(6)
	tfs.set_corner_radius_all(6)
	tfs.shadow_color = Color(1, 0.82, 0.25, 0.6)
	tfs.shadow_size = 12
	_tease_frame.add_theme_stylebox_override("panel", tfs)
	_tease_frame.position = GRID_POS + Vector2(CELL * 2, -6)
	_tease_frame.size = Vector2(CELL, CELL * 3 + 12)
	_tease_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tease_frame.visible = false
	_stage.add_child(_tease_frame)
	for c in 3:  # GRANDMA STANDS UP: her reel gets a gold frame and a WILD tag until the next spin
		var sf := Panel.new()
		var sfs := StyleBoxFlat.new()
		sfs.bg_color = Color(1, 0.82, 0.25, 0.10)
		sfs.border_color = GOLD
		sfs.set_border_width_all(5)
		sfs.set_corner_radius_all(6)
		sfs.shadow_color = Color(1, 0.82, 0.25, 0.5)
		sfs.shadow_size = 10
		sf.add_theme_stylebox_override("panel", sfs)
		sf.position = GRID_POS + Vector2(c * CELL + 2, -4)
		sf.size = Vector2(CELL - 4, CELL * 3 + 8)
		sf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sf.visible = false
		var tag := _label(sf, "WILD REEL", 14, GOLD)
		tag.add_theme_color_override("font_outline_color", Color.BLACK)
		tag.add_theme_constant_override("outline_size", 6)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.position = Vector2(0, CELL * 3 - 14)
		tag.size = Vector2(CELL - 4, 18)
		_stage.add_child(sf)
		_stand_frames.append(sf)
	_lines_layer = Control.new()
	_lines_layer.position = GRID_POS
	_lines_layer.size = Vector2(CELL * 3, CELL * 3)
	_lines_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines_layer.draw.connect(_draw_lines)
	_stage.add_child(_lines_layer)
	_wheel_box = Control.new()
	_wheel_box.position = GRID_POS - Vector2(14, 14)
	_wheel_box.size = Vector2(CELL * 3 + 28, CELL * 3 + 28)
	_wheel_box.visible = false
	_wheel_box.gui_input.connect(_on_wheel_click)
	_stage.add_child(_wheel_box)
	var wdim := ColorRect.new()
	wdim.color = Color(0.03, 0.01, 0.05, 0.92)
	wdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	wdim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wheel_box.add_child(wdim)
	# the CRT glass: over the reels, the lines and the wheel; under banners and popups
	_crt = ColorRect.new()
	_crt.position = GRID_POS - Vector2(6, 6)
	_crt.size = Vector2(CELL * 3 + 12, CELL * 3 + 12)
	_crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crt_sh := Shader.new()
	crt_sh.code = CRT_SHADER
	var crt_mat := ShaderMaterial.new()
	crt_mat.shader = crt_sh
	crt_mat.set_shader_parameter("px", _crt.size)
	_crt.material = crt_mat
	_head_mats.append(crt_mat)
	_stage.add_child(_crt)
	_ghost = TextureRect.new()
	_ghost.texture = TLArt.tex("grandma", 200)
	_ghost.flip_h = true
	_ghost.position = GRID_POS + Vector2(CELL * 3 - 230, CELL * 3 - 250)
	_ghost.modulate = Color(0.75, 0.85, 1.0, 0.0)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_ghost)
	_stage.move_child(_ghost, _crt.get_index())  # in the glass, bent with it
	_tube_fx = Control.new()
	_tube_fx.position = GRID_POS
	_tube_fx.size = Vector2(CELL * 3, CELL * 3)
	_tube_fx.clip_contents = true
	_tube_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_tube_fx)
	_stage.move_child(_tube_fx, _crt.get_index())
	_rays = ColorRect.new()
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rays_sh := Shader.new()
	rays_sh.code = RAYS_SHADER
	var rays_mat := ShaderMaterial.new()
	rays_mat.shader = rays_sh
	_rays.material = rays_mat
	_tube_fx.add_child(_rays)
	_fountain = _coin_emitter("coin", 50, 40)
	_bags = _coin_emitter("moneybag", 12, 56)
	_waver = TextureRect.new()
	_waver.texture = TLArt.sticker("grandma", 150)
	_waver.size = Vector2(150, 150)
	_waver.pivot_offset = Vector2(75, 150)
	_waver.position = Vector2(CELL * 1.5 - 75, CELL * 3)
	_waver.visible = false
	_waver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tube_fx.add_child(_waver)
	_wheel = TLCabinet.Wheel.new()
	_wheel.position = Vector2(14, 6)
	_wheel.size = Vector2(CELL * 3, CELL * 3 - 20)
	_wheel.ticked.connect(func(sp: float) -> void: sfx.play("peg", 0.9 + minf(sp / 18.0, 0.7)))
	_wheel_box.add_child(_wheel)
	_wheel_prompt = RichTextLabel.new()  # rich: SPACE shows as a keycap
	_wheel_prompt.bbcode_enabled = true
	_wheel_prompt.scroll_active = false
	_wheel_prompt.autowrap_mode = TextServer.AUTOWRAP_OFF
	_wheel_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cap_pad(_wheel_prompt)
	_wheel_prompt.add_theme_font_size_override("normal_font_size", 20)
	_wheel_prompt.add_theme_color_override("default_color", GOLD)
	_wheel_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	_wheel_prompt.add_theme_constant_override("outline_size", 6)
	_wheel_prompt.fit_content = true  # (rich text centres its lines only when it sizes itself)
	_wheel_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wheel_prompt.position = Vector2(0, CELL * 3 - 6)
	_wheel_prompt.size = Vector2(CELL * 3 + 28, 30)
	_wheel_box.add_child(_wheel_prompt)
	_banner = Label.new()
	var wsh := Shader.new()
	wsh.code = WAVE_SHADER
	_wave_mat = ShaderMaterial.new()
	_wave_mat.shader = wsh
	# (no wave on the banner or big captions: owner, 2026-12-11, the main texts stay solid)
	_banner.position = Vector2(GRID_POS.x - 40, GRID_POS.y + CELL * 1.5 - 42)
	_banner.size = Vector2(CELL * 3 + 80, 84)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.add_theme_constant_override("outline_size", 10)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.03, 0.01, 0.05, 0.85)
	bs.border_color = GOLD
	bs.border_width_top = 4
	bs.border_width_bottom = 4
	_banner.add_theme_stylebox_override("normal", bs)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.visible = false
	_stage.add_child(_banner)

	# stickers somebody slapped on it
	_stickers.append(TLCabinet.sticker(_stage, "DO NOT LICK THE REELS", Vector2(38, 452), -9.0, Color("ffe14d"), Color.BLACK))
	_stickers.append(TLCabinet.sticker(_stage, "PLAY RESPONSIBLY (DON'T)", Vector2(46, 486), 5.0, Color("f2f2f2"), Color("c0102a")))  # slapped over the other one
	_build_pig()
	TLCabinet.well(_stage, Rect2(52, 204, 92, 240))
	TLCabinet.well(_stage, Rect2(658, 204, 92, 240))
	_fever = TLCabinet.Gauge.new()
	_fever.title = "MULTIPLIER"
	_fever.col = Color("ff5a2a")
	_fever.position = Vector2(52, 204)
	_fever.size = Vector2(92, 240)
	_tip(_fever, func() -> Array:
		return ["MULTIPLIER (Fever)", "Every spin you make without stopping adds +0.05 to your line wins, up to x1.5. Now: x%.2f. Stop for %d seconds and it drops back to x1." % [m.fever_mult(), int(FEVER_IDLE)]])
	_stage.add_child(_fever)
	_due = TLCabinet.Gauge.new()
	_due.title = "3 FREE SPINS"
	_due.col = Color("b38cff")
	_due.position = Vector2(658, 204)
	_due.size = Vector2(92, 240)
	_tip(_due, func() -> Array:
		return ["FREE SPIN METER", "Every losing spin in a row fills it (now %d of %d). Any win empties it. Full = 3 free spins." % [m.pity, m.pity_full()]])
	_stage.add_child(_due)
	for gr in [Rect2(52, 204, 92, 240), Rect2(658, 204, 92, 240)]:
		_head_mats.append(TLCabinet.glass(_stage, gr).material)
	_gamble_btn = _button(_stage, "GAMBLE", _gamble_open)
	_tip(_gamble_btn, func() -> Array:
		return ["GAMBLE: DOUBLE OR POO (G)", "Bet this win (%d) on a 50/50: two lids, one hides a lemon (win x2), one hides a poo (lose it). Collect any time. Spinning again keeps the win." % _gamble_offer])
	_gamble_btn.position = Vector2(656, 560)
	_gamble_btn.size = Vector2(104, 80)
	TLCabinet.style_button(_gamble_btn, Color("8a5a2b"), 14)
	_gamble_btn.visible = false
	_peek = Control.new()
	_peek.clip_contents = true
	_peek.position = GRID_POS + Vector2(CELL * 2 + 3, CELL * 3 - 34)
	_peek.size = Vector2(CELL - 6, 34)
	_peek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peek.visible = false
	_stage.add_child(_peek)
	_stage.move_child(_peek, _crt.get_index())  # under the CRT glass, with the reels
	var pl := TextureRect.new()
	pl.texture = TLArt.sticker("lemon", 112)
	pl.position = Vector2(ICON_POS.x, 0)
	pl.size = Vector2(ICON, ICON)
	pl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_peek.add_child(pl)
	_stickers.append(TLCabinet.sticker(_stage, "IF IT SMELLS, THAT'S THE BEANS", Vector2(664, 470), -5.0, Color("9be37a"), Color("123a0a")))

	# the lever on the side
	_lever = TLCabinet.Lever.new()
	_lever.position = Vector2(772, 150)
	_lever.pulled.connect(_pull)
	_stage.add_child(_lever)

	# (no button deck: the sloped shelf under the buttons swung about with the fake 3D; owner removed it 2026-12-11)
	var minus := _button(_stage, "BET -", _change_bet.bind(-1))
	var plus := _button(_stage, "BET +", _change_bet.bind(1))
	var maxb := _button(_stage, "MAX BET", _max_bet)
	_auto_btn = _button(_stage, "AUTO", _toggle_auto)
	_pull_btn = _button(_stage, "SPIN", _pull)
	# the small buttons: turbo and help, so nobody has to guess the keys
	_turbo_btn = _button(_stage, "TURBO", _toggle_turbo)
	var help_btn := _button(_stage, "MENU", _menu_toggle)  # (was HELP: how to play is in the menu, F1 still opens it)
	_menu_btn = help_btn
	var deck := [[minus, 80, Color("2e6fd8")], [plus, 80, Color("2e6fd8")], [maxb, 104, Color("c4282d")], [_auto_btn, 88, Color("c98a12")],
		[_pull_btn, 188, Color("1f9e45")], [_turbo_btn, 66, Color("6a4bb8")], [help_btn, 66, Color("4a4560")]]
	var x := 42.0  # the row (720 px) centred in the cabinet (26..778): 16 px each side
	for d in deck:
		var b: Button = d[0]
		b.position = Vector2(x, 652)
		b.size = Vector2(d[1], 52)
		TLCabinet.style_button(b, d[2], 26 if b == _pull_btn else (13 if d[1] < 80 else 15))
		x += d[1] + 8
	_bet_btns = [minus, plus, maxb]
	for kc in [[minus, "▼"], [plus, "▲"], [maxb, "M"], [_auto_btn, "A"], [_pull_btn, "SPACE"]]:
		_keycap(kc[0], kc[1])
	_keycap(_gamble_btn, "G")
	_keycap(_turbo_btn, "F")
	_turbo_btn.toggle_mode = true
	_turbo_btn.add_theme_color_override("font_pressed_color", GOLD)
	_turbo_btn.add_theme_color_override("font_hover_pressed_color", GOLD)
	_tip(_turbo_btn, ["TURBO (F)", "Faster reels and animations. Gold and pushed in = on."])
	_keycap(help_btn, "ESC")
	_tip(help_btn, ["MENU (Esc)", "How to play, calm effects, Grandma's notebook, everything that happened, walk away. Opening it stops AUTO."])
	_tip(_pull_btn, ["SPIN (Space)", "Spins the reels for your bet. Press again while they spin to stop them sooner. That doesn't change what you get (skill not included). The lever does the same."])
	_tip(minus, ["BET - (Down)", "Bet less per spin."])
	_tip(plus, ["BET + (Up)", "Bet more per spin. Your rank sets the top."])
	_tip(_auto_btn, ["AUTO (A)", "The machine spins by itself until you press it again. Your thumb rests. Your wallet doesn't."])
	_tip(maxb, ["MAX BET (M)", "The biggest bet your rank allows. Wins are biggest here, and only max bet gets the whole JACKPOT. So is the loss."])

	# right side: paytable + log
	var side := VBoxContainer.new()
	_side = side
	side.modulate = Color(0.86, 0.85, 0.9)  # quieter than the screen
	side.position = Vector2(866, 20)  # the sign's inside runs 12..708: equal gaps top and bottom
	side.size = Vector2(400, 680)
	side.add_theme_constant_override("separation", 6)
	_stage.add_child(side)
	var rank := _card(side, "GAMES")
	var games := HBoxContainer.new()
	games.add_theme_constant_override("separation", 6)
	rank.add_child(games)
	for i in TLMachine.GAME_ORDER.size():
		var id: String = TLMachine.GAME_ORDER[i]
		var gb := _button(games, GAME_SHORT[id], _switch_game.bind(id))
		_keycap(gb, str(TLMachine.GAME_ORDER.find(id) + 1))
		gb.icon = TLArt.tex(TLMachine.GAMES[id]["icon"], 26)
		gb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gb.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		gb.custom_minimum_size = Vector2(90, 50)
		TLCabinet.style_button(gb, GAME_COL[id].lightened(0.25), 11)
		gb.toggle_mode = true
		var sel := StyleBoxFlat.new()  # the game being played: brighter, gold rim
		sel.bg_color = GAME_COL[id].lightened(0.4)
		sel.border_color = GOLD
		sel.set_border_width_all(3)
		sel.set_corner_radius_all(14)
		sel.set_content_margin_all(6)
		gb.add_theme_stylebox_override("pressed", sel)
		gb.add_theme_stylebox_override("hover_pressed", sel)
		gb.add_theme_color_override("font_pressed_color", Color.WHITE)
		_game_btns[id] = gb
	_sub_label = _label(rank.get_child(0), "", 12, DIM)
	_sub_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_rank_label = _label(rank, "", 17, TEXT)
	_tip(_rank_label, _rank_tip)
	_rank_bar = ProgressBar.new()
	_rank_bar.show_percentage = false
	_rank_bar.custom_minimum_size = Vector2(0, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = GOLD
	fill.set_corner_radius_all(5)
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color("120c1a")
	empty.set_corner_radius_all(5)
	_rank_bar.add_theme_stylebox_override("fill", fill)
	_rank_bar.add_theme_stylebox_override("background", empty)
	rank.add_child(_rank_bar)
	_tip(_rank_bar, _rank_tip)
	_rank_next = _label(rank, "", 12, DIM)
	_build_paytable(side)
	_build_reactions(side)
	_build_tricks(side)
	var happened := _card(side, "WHAT HAPPENED")
	_happened = happened.get_parent() as Control
	happened.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	happened.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var head: HBoxContainer = happened.get_child(0)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	var all_btn := Button.new()
	all_btn.text = "ALL OF IT"
	all_btn.flat = true
	all_btn.focus_mode = Control.FOCUS_NONE
	all_btn.add_theme_font_size_override("font_size", 12)
	all_btn.add_theme_color_override("font_color", DIM)
	all_btn.add_theme_color_override("font_hover_color", GOLD)
	all_btn.add_theme_constant_override("h_separation", 0)
	var nb := StyleBoxEmpty.new()
	for st_name in ["normal", "hover", "pressed", "focus"]:
		all_btn.add_theme_stylebox_override(st_name, nb)
	_tip(all_btn, ["EVERYTHING THAT HAPPENED (L)", "The full log of this session, and your stats."])
	all_btn.pressed.connect(_toggle_history)
	var book_btn := all_btn.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Button  # not its signal
	book_btn.text = "NOTEBOOK"
	book_btn.pressed.connect(_toggle_book)
	_tip(book_btn, ["GRANDMA'S NOTEBOOK (N)", "Your records at this machine: time spent, money bet and lost, longest losing streak, biggest win, how often Grandma stood up. Plain numbers, no gameplay."])
	head.add_child(book_btn)
	if not _touch:  # no keyboard: no key badges
		_cap(head, "N")
	_label(head, "  ", 12, DIM)
	head.add_child(all_btn)
	if not _touch:
		_cap(head, "L")
	_feed_clip = Control.new()
	_feed_clip.clip_contents = true
	_feed_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feed_clip.custom_minimum_size.y = 92  # the log always keeps room for a few lines: cards fold before it goes
	_feed_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	happened.add_child(_feed_clip)
	_feed = VBoxContainer.new()
	_feed.add_theme_constant_override("separation", 4)
	_feed.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_clip.add_child(_feed)
	_feed_clip.resized.connect(_feed_trim)
	_build_handle()

	_dark = ColorRect.new()
	_dark.position = -FX_PAD  # wider and taller than the screen: it still covers it when the machine slides, on any screen
	_dark.size = Vector2(1280, 720) + FX_PAD * 2.0
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = DARK_SHADER
	var smat := ShaderMaterial.new()
	smat.shader = sh
	_dark.material = smat
	_dark.visible = false
	_stage.add_child(_dark)
	_focus = ColorRect.new()
	_focus.position = -FX_PAD
	_focus.size = Vector2(1280, 720) + FX_PAD * 2.0
	_focus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fsh := Shader.new()
	fsh.code = FOCUS_SHADER
	var fmat := ShaderMaterial.new()
	fmat.shader = fsh
	fmat.set_shader_parameter("px", _focus.size)
	fmat.set_shader_parameter("hole", Vector4(GRID_POS.x - 14 + FX_PAD.x, GRID_POS.y - 14 + FX_PAD.y, CELL * 3 + 28, CELL * 3 + 28))
	fmat.set_shader_parameter("amt", 0.0)
	_focus.material = fmat
	_stage.add_child(_focus)
	_stage.move_child(_focus, _dark.get_index())
	_stage.move_child(_banner, -1)
	_event_badge = Label.new()
	_event_badge.add_theme_font_size_override("font_size", 15)
	_event_badge.add_theme_color_override("font_color", Color("1b1426"))
	var ebs := StyleBoxFlat.new()
	ebs.bg_color = GOLD
	ebs.set_corner_radius_all(6)
	ebs.content_margin_top = 2
	ebs.content_margin_bottom = 2
	_event_badge.add_theme_stylebox_override("normal", ebs)
	_event_badge.position = Vector2(66, 166)
	_event_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip(_event_badge, func() -> Array:
		var info: Array = TLJokes.EVENT_INFO.get(m.event_kind, ["", "", ""])
		return [info[0], "The machine is having a day: %s. For %s." % [info[1], "this last spin" if m.event_left == 0 else "%d more spins" % (m.event_left + 1)]])
	_event_badge.visible = false
	_stage.add_child(_event_badge)
	_granny = Control.new()
	_granny.position = Vector2(784, 560)
	_granny.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_granny.visible = false
	_stage.add_child(_granny)
	var gran_tex := TextureRect.new()
	gran_tex.texture = TLArt.sticker("grandma", 72)
	gran_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_granny.add_child(gran_tex)
	_granny_says = Label.new()
	_granny_says.add_theme_font_size_override("font_size", 12)
	_granny_says.add_theme_color_override("font_color", Color("1b1426"))
	_granny_says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_granny_says.custom_minimum_size = Vector2(190, 0)
	var gbs := StyleBoxFlat.new()
	gbs.bg_color = Color("f4eefc")
	gbs.set_corner_radius_all(8)
	gbs.set_content_margin_all(6)
	_granny_says.add_theme_stylebox_override("normal", gbs)
	_granny.add_child(_granny_says)

	_popups = Control.new()
	_popups.set_anchors_preset(Control.PRESET_FULL_RECT)
	_popups.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_popups)

	# the first-time hint bubble (an arrow points at the thing)
	_coach = RichTextLabel.new()  # rich text: keys show as keycaps
	_coach.bbcode_enabled = true
	_coach.fit_content = true
	_coach.scroll_active = false
	_coach.add_theme_font_size_override("normal_font_size", 15)
	_coach.add_theme_color_override("default_color", Color("1b1426"))
	_cap_pad(_coach)
	_coach.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cst := StyleBoxFlat.new()
	cst.bg_color = Color("fff176")
	cst.set_corner_radius_all(8)
	cst.set_content_margin_all(8)
	cst.shadow_color = Color(0, 0, 0, 0.5)
	cst.shadow_size = 6
	_coach.add_theme_stylebox_override("normal", cst)
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coach.visible = false
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(0, 12)])
	arrow.color = Color("fff176")
	_coach.add_child(arrow)
	add_child(_coach)

	# the hover tip: a small dark card like the sign's, gold title, plain words
	_tip_box = PanelContainer.new()
	var tst := StyleBoxFlat.new()
	tst.bg_color = Color("1b1426")
	tst.border_color = GOLD
	tst.set_border_width_all(2)
	tst.set_corner_radius_all(8)
	tst.content_margin_left = 12
	tst.content_margin_right = 12
	tst.content_margin_top = 8
	tst.content_margin_bottom = 9
	tst.shadow_color = Color(0, 0, 0, 0.55)
	tst.shadow_size = 8
	_tip_box.add_theme_stylebox_override("panel", tst)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_box.visible = false
	_tip_box.z_index = 100
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 3)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_box.add_child(tv)
	_tip_title = _rich(tv, "", 15, GOLD)
	_tip_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	_tip_body = _rich(tv, "", 14, TEXT)
	_tip_layer = CanvasLayer.new()
	_tip_layer.layer = 8
	add_child(_tip_layer)
	_tip_layer.add_child(_tip_box)

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 5
	add_child(_ui_layer)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_flash_rect)
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.7)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	_ui_layer.add_child(_dim)
	_dim.gui_input.connect(func(e: InputEvent) -> void:  # a tap (or click) outside a page closes it
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			for o: Control in [_help, _history, _book, _menu]:
				if o.visible:
					o.visible = false)
	_over = _overlay(Vector2(700, 340))
	_over.custom_minimum_size.y = 0  # the broke screen fits its words (see _over_fit)
	_gamble = _overlay(Vector2(640, 430))
	_help = _overlay(Vector2(1240, 690))
	_build_help()
	_history = _overlay(Vector2(900, 620))
	var hb: VBoxContainer = _history.get_child(0)
	var hh := HBoxContainer.new()
	hh.add_theme_constant_override("separation", 10)
	hb.add_child(hh)
	_label(hh, "EVERYTHING THAT HAPPENED", 24, GOLD)
	var lc := _rich(hh, _keys("(L) closes" if not _touch else "tap outside to close"), 14, DIM)
	lc.autowrap_mode = TextServer.AUTOWRAP_OFF
	lc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_log = RichTextLabel.new()
	_cap_pad(_log)
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.custom_minimum_size = Vector2(856, 470)
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for f in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		_log.add_theme_font_size_override(f, 15)
	hb.add_child(_log)
	_stats_label = _label(hb, "", 14, DIM)
	_book = _overlay(Vector2(860, 0))
	var bst := StyleBoxFlat.new()  # a page from her notebook: cream paper, brown cover edge
	bst.bg_color = Color("f3ead2")
	bst.border_color = Color("8a6a3a")
	bst.set_border_width_all(4)
	bst.set_corner_radius_all(10)
	bst.set_content_margin_all(26)
	bst.shadow_color = Color(0, 0, 0, 0.5)
	bst.shadow_size = 12
	_book.add_theme_stylebox_override("panel", bst)
	_build_menu()
	_build_screen_fx()


## The screen filter: its own canvas layer, so it lies over everything on the screen.
func _build_screen_fx() -> void:
	var wl := CanvasLayer.new()
	wl.layer = 19
	add_child(wl)
	_wipe_layer = wl
	_wipe = ColorRect.new()
	_wipe.size = Vector2(1280 + 400, 720)
	_wipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wipe.visible = false
	wl.add_child(_wipe)
	var cl := CanvasLayer.new()
	cl.layer = 20
	add_child(cl)
	_screen_fx = ColorRect.new()
	_screen_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SCREEN_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_screen_fx.material = mat
	cl.add_child(_screen_fx)


var _sway_sh: Shader
func _sway_shader() -> Shader:
	if _sway_sh == null:
		_sway_sh = Shader.new()
		_sway_sh.code = SWAY_SHADER
	return _sway_sh


## Pointing at a symbol: it grows a little and leans toward the mouse (see SWAY_SHADER).
func _lean(cell: Vector2i, inside: bool) -> void:
	var mat: ShaderMaterial = _cell_mats[cell.x][cell.y]
	if inside:
		_hover_cell = cell
	elif _hover_cell == cell:
		_hover_cell = Vector2i(-1, -1)
	var from: float = mat.get_shader_parameter("hover")
	create_tween().tween_method(func(v: float) -> void: mat.set_shader_parameter("hover", v), from, 1.0 if inside else 0.0, 0.15)
	if not inside:
		mat.set_shader_parameter("aim", Vector2.ZERO)


## Every frame: the pointed-at symbol follows the mouse; a number that changed gets a punch.
func _juice_tick() -> void:
	var want: Color = GAME_NEON.get(m.game, GOLD)
	_room_tint = _room_tint.lerp(want, 1.0 - exp(-get_process_delta_time() * 2.0))
	_room_mat.set_shader_parameter("tint", _room_tint)
	var dt := get_process_delta_time()
	_swirl_phase += dt * 0.06 * (1.0 + _swirl_boost * 3.0 * _fx)
	_swirl_boost = maxf(0.0, _swirl_boost - dt * 0.7)
	_room_mat.set_shader_parameter("phase", _swirl_phase)
	_room_mat.set_shader_parameter("swirl", (1.0 if _fx > 0.5 else 0.4) * (1.0 + 0.25 * minf(_swirl_boost, 3.0)))
	var g := TLCabinet.gloss(_pull_btn)
	if g:
		g.breathe = _idle > 2.5 and not busy and not auto and _fx > 0.5
	if _hover_cell.x >= 0:
		var aim := ((get_global_mouse_position() - _cell_center(_hover_cell)) / 70.0).clamp(-Vector2.ONE, Vector2.ONE)
		(_cell_mats[_hover_cell.x][_hover_cell.y] as ShaderMaterial).set_shader_parameter("aim", aim)
	for l: Label in [_coins_label, _win_label, _pot_label, _bet_label]:
		var was: String = _punch_last.get(l, l.text)
		_punch_last[l] = l.text
		if was != l.text and l.text != "0" and l.text != "":
			_punch(l)
			if l == _win_label and _fx > 0.5:
				l.scale = Vector2(l.scale.x, 0.55)  # the digits flip over like a counter


## A number jumps when it changes, and settles back with a little overshoot.
func _punch(l: Control, power := 1.0) -> void:
	if l.has_meta("punch") and (l.get_meta("punch") as Tween).is_running():
		return
	l.pivot_offset = l.size * 0.5
	var k := 1.0 + 0.22 * power * _fx
	l.scale = Vector2(k, k)
	l.rotation = _rng.randf_range(-0.05, 0.05) * _fx
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "rotation", 0.0, 0.22)
	l.set_meta("punch", tw)


## The count-up of one line: its pay (blue) times the multiplier (red), shown on the bar under the
## displays (one fixed place, never on the reels' captions), then slammed up into WIN.
## Where a caption about the jackpot goes: on the marquee, right above the JACKPOT display.
func _pot_at(dy: float) -> Vector2:
	var r := (_pot_label.get_parent() as Control).get_global_rect()
	return Vector2(r.get_center().x, r.position.y + dy)


## Where a caption about a game tab goes: just under that tab.
func _tab_at(id: String) -> Vector2:
	var r := (_game_btns[id] as Control).get_global_rect()
	return Vector2(r.get_center().x, r.end.y + 16.0)


## THE PILE on the MULTIPLIER card (owner: the sum sits by its gauge, things happen where they're
## about). It opens empty on the gauge; every scoring symbol adds its share to the blue number; then
## the multiplier factors rise out of the gauge's readout once (fever, plus any named factor: happy
## hour, frenzy, tumble), the answer appears, and the whole card slams into WIN.
func _pile_open(chain: int) -> Dictionary:
	var factors: Array = _mult_parts.duplicate()
	for f in factors:
		if f[0] == "fever":
			_trick("fever")
		elif f[0] in ["HAPPY HOUR", "POWER CUT"] and _event_badge.visible:  # the sign says its own x2
			var br := _event_badge.get_global_rect()
			_popup("×%d" % int(f[1]), Vector2(br.get_center().x, br.end.y + 18.0), GOLD, 28, true)
			_punch(_event_badge, 1.2)
	if chain > 1:
		factors.append(["TUMBLE", float(chain)])
	var w := 128.0
	var card := Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pst := StyleBoxFlat.new()
	pst.bg_color = Color(0.06, 0.03, 0.1, 0.94)
	pst.border_color = MULT_RED if not factors.is_empty() else PAY_BLUE
	pst.set_border_width_all(3)
	pst.set_corner_radius_all(10)
	pst.shadow_color = Color(pst.border_color, 0.45)
	pst.shadow_size = 10
	card.add_theme_stylebox_override("panel", pst)
	var rows: Array = []  # [label, y]
	var y := 8.0
	var mk := func(text: String, col: Color, size: int) -> Label:
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 7)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(w, size + 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(l)
		return l
	var pay_l: Label = mk.call("0", PAY_BLUE, 30)
	rows.append([pay_l, y])
	y += 38.0
	for f in factors:
		var v := ("%.2f" % f[1]).rstrip("0").rstrip(".")
		var fl: Label = mk.call("× " + v, MULT_RED, 28)
		rows.append([fl, y])
		y += 34.0
		if f[0] != "fever":  # the fever part is the gauge itself; the others say what they are
			var cap: Label = mk.call(String(f[0]), DIM, 12)
			rows.append([cap, y - 2.0])
			y += 18.0
	var rule := ColorRect.new()
	rule.color = Color(GOLD, 0.7)
	rule.size = Vector2(w - 28, 2)
	rule.position = Vector2(14, y + 2)
	card.add_child(rule)
	y += 8.0
	var res_l: Label = mk.call("", GOLD, 30)
	rows.append([res_l, y])
	y += 40.0
	if factors.is_empty():
		y = 50.0  # no multiplier: just the pile
	card.size = Vector2(w, y)
	var gauge := (_fever as Control).get_global_rect()
	card.position = Vector2(gauge.get_center().x - w * 0.5, clampf(gauge.get_center().y - y * 0.5, gauge.position.y - 6, gauge.end.y - y))
	card.pivot_offset = card.size * 0.5
	_popups.add_child(card)
	for rw in rows:
		var l: Label = rw[0]
		l.position = Vector2(0, rw[1])
		if l != pay_l:
			l.modulate.a = 0.0
	rule.modulate.a = 0.0
	card.scale = Vector2(0.4, 0.4)
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.1 * (0.35 if turbo else 1.0)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_punch(_fever)
	return {"card": card, "pay": pay_l, "rows": rows, "rule": rule, "res": res_l, "factors": factors.size(), "sum": 0}


## A symbol's share lands on the pile: the blue number grows and jumps.
func _pile_add(p: Dictionary, n: int) -> void:
	p["sum"] = int(p["sum"]) + n
	var pay_l: Label = p["pay"]
	pay_l.text = str(p["sum"])
	pay_l.pivot_offset = pay_l.size * 0.5
	pay_l.scale = Vector2(1.35, 1.35)
	pay_l.create_tween().tween_property(pay_l, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The multiplier lands once on the pile, the answer appears, and the card slams into WIN.
func _pile_close(p: Dictionary, total: int) -> void:
	var k := 0.35 if turbo else 1.0
	var card: Panel = p["card"]
	var pay_l: Label = p["pay"]
	var res_l: Label = p["res"]
	var rule: ColorRect = p["rule"]
	res_l.text = "= %d" % total
	var tw := card.create_tween()
	tw.tween_interval(0.08 * k)
	if int(p["factors"]) > 0:
		for rw in p["rows"]:
			var l: Label = rw[0]
			if l == pay_l or l == res_l:
				continue
			var y0: float = rw[1]
			l.position.y = card.size.y  # rises out of the bottom, where the gauge shows its value
			tw.tween_property(l, "position:y", y0, 0.1 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(l, "modulate:a", 1.0, 0.06 * k)
			tw.tween_callback(sfx.play.bind("tick", 1.3))
		tw.tween_property(rule, "modulate:a", 1.0, 0.04 * k)
		res_l.pivot_offset = res_l.size * 0.5
		res_l.scale = Vector2(1.8, 1.8)
		tw.tween_property(res_l, "modulate:a", 1.0, 0.04 * k)
		tw.parallel().tween_property(res_l, "scale", Vector2.ONE, 0.14 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.25 * k)
	else:
		pay_l.add_theme_color_override("font_color", GOLD)  # no multiplier: the pile itself is the win
		_pile_add(p, 0)
		tw.tween_interval(0.16 * k)
	var win_at: Vector2 = (_win_label.get_parent() as Control).get_global_rect().get_center()
	tw.tween_property(card, "position", win_at - card.size * 0.5, 0.14 * k).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "scale", Vector2(0.35, 0.35), 0.14 * k)
	tw.parallel().tween_property(card, "modulate:a", 0.0, 0.14 * k)
	tw.tween_callback(card.queue_free)
	await tw.finished
	sfx.play("coin", 1.3 + 0.07 * _score_step)


## Balatro-style scoring: each symbol of a paying line counts in turn, left to right: it pops, glows,
## shows its share of the pay, and plays the next note up (the notes climb through the whole spin).
## Small wins go quickly; TURBO, AUTO and chains make it quicker still (via _wait).
func _score_symbols(l: Dictionary, base: int, pile: Dictionary) -> void:
	var cells: Array = []  # the symbols that make the line: its symbol, or Grandma standing in for it
	for cell: Vector2i in TLMachine.LINES[l["line"]]:
		if _shown[cell.x][cell.y] == l["symbol"] or _shown[cell.x][cell.y] == &"grandma":
			cells.append(cell)
	if cells.is_empty():
		cells = TLMachine.LINES[l["line"]].duplicate()
	var n := cells.size()
	for i in n:
		var cell: Vector2i = cells[i]
		var share := base / n + (1 if i < base % n else 0)
		var tr: TextureRect = _cells[cell.x][cell.y]
		tr.pivot_offset = tr.size * 0.5
		tr.scale = Vector2(1.28, 1.28)
		tr.create_tween().tween_property(tr, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_flash([cell], GOLD)
		var step: int = NOTE_STEPS[mini(_note, NOTE_STEPS.size() - 1)]
		sfx.play("ding", 0.8 * pow(2.0, step / 12.0))
		_note += 1
		if share > 0:
			_float_num(_cell_center(cell) + Vector2(0, -CELL * 0.34), "+%d" % share, PAY_BLUE, 22)
			_pile_add(pile, share)
		if _shown[cell.x][cell.y] == &"grandma" and l["symbol"] != &"grandma":
			_float_num(_cell_center(cell) + Vector2(0, CELL * 0.3), "WILD!", Color("c9b6ff"), 22)  # she says it herself
		await _wait(maxf(0.035, 0.11 * pow(0.87, _note)))  # faster and faster as the pile grows


## A small number that pops out of a symbol and floats up (a symbol's share, a WILD!).
func _float_num(at: Vector2, text: String, col: Color, size := 20) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popups.add_child(l)
	l.reset_size()
	l.position = at - l.size * 0.5
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2(0.5, 0.5)
	var k := 0.5 if turbo else 1.0
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector2.ONE, 0.1 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y - 26.0, 0.55 * k)
	tw.tween_property(l, "modulate:a", 0.0, 0.2 * k)
	tw.tween_callback(l.queue_free)


## A freeze-frame before a big hit: the screen holds its breath for a blink, then everything lands.
func _hit_stop() -> void:
	if _fx < 0.5 or turbo:
		return
	_screen_flash(Color.WHITE, 0.25)
	_stage.pivot_offset = Vector2(640, 360)
	_stage.scale = Vector2(1.015, 1.015)
	await get_tree().create_timer(0.14).timeout
	_stage.scale = Vector2.ONE


## A big win (x10 and up) sets the WIN display on fire while it counts.
func _win_fire(secs: float, x: int) -> void:
	var r: Rect2 = (_win_label.get_parent() as Control).get_global_rect()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	g.colors = PackedColorArray([Color(1, 0.8, 0.3, 0.9), Color(1, 0.55, 0.1, 0.85), Color(0.95, 0.2, 0.08, 0.6), Color(0.5, 0.05, 0.1, 0.0)])
	var dot := GradientTexture2D.new()
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var dg := Gradient.new()
	dg.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	dot.gradient = dg
	dot.width = 32
	dot.height = 32
	var p := CPUParticles2D.new()
	p.texture = dot
	p.amount = 90 if x < 40 else 150
	p.lifetime = 0.75
	p.position = Vector2(r.get_center().x, r.position.y - 14)  # the flames lick up off the box's top edge, never over the number
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(r.size.x * 0.46, 2)
	p.direction = Vector2(0, -1)
	p.spread = 12.0
	p.gravity = Vector2(0, -260)
	p.initial_velocity_min = 50.0
	p.initial_velocity_max = 130.0
	p.scale_amount_min = 0.9
	p.scale_amount_max = 1.8
	p.color_ramp = g
	p.material = CanvasItemMaterial.new()
	(p.material as CanvasItemMaterial).blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.modulate.a = 0.6 + 0.4 * _fx
	if is_instance_valid(_fire):
		_fire.queue_free()
	_fire = p
	_stage.add_child(p)  # part of the machine: the power cut darkens it, overlays cover it
	_stage.move_child(p, _dark.get_index())
	sfx.play("boom", 0.5, -10.0)
	# a weak reference: a newer fire may have freed this one before the timers ring
	var wp: WeakRef = weakref(p)
	get_tree().create_timer(secs).timeout.connect(func() -> void:
		var f := wp.get_ref() as CPUParticles2D
		if f != null:
			f.emitting = false)
	get_tree().create_timer(secs + 1.0).timeout.connect(func() -> void:
		var f := wp.get_ref() as CPUParticles2D
		if f != null:
			f.queue_free())


## Changing games: a sweep in the new cabinet's colour crosses the screen.
func _wipe_show(col: Color, neon: Color) -> void:
	_wipe.color = col
	_wipe.visible = true
	_wipe.position = Vector2.ZERO
	_wipe.modulate = Color.WHITE
	var edge := ColorRect.new()  # the neon edge leads, the new game shows behind it
	edge.color = neon
	edge.size = Vector2(14, get_viewport_rect().size.y)
	_wipe.add_child(edge)
	var tw := _wipe.create_tween()
	tw.tween_property(_wipe, "position:x", get_viewport_rect().size.x + 20.0, 0.42).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_wipe.visible = false
		edge.queue_free())


## A button rises a little under the mouse and squashes when pressed.
func _lift(b: Control) -> void:
	var go := func(s: float) -> void:
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(s, s), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.mouse_entered.connect(func() -> void:
		if not _touch:
			go.call(1.05))
	b.mouse_exited.connect(go.bind(1.0))
	if b is BaseButton:
		(b as BaseButton).button_down.connect(go.bind(0.93))
		(b as BaseButton).button_up.connect(func() -> void: go.call(1.05 if not _touch and b.get_global_rect().has_point(b.get_global_mouse_position()) else 1.0))


func _overlay(sz: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = BG
	st.border_color = GOLD
	st.set_border_width_all(3)
	st.set_corner_radius_all(12)
	st.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = sz
	p.position = (Vector2(1280, 720) - sz) * 0.5
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	p.visible = false
	p.visibility_changed.connect(_update_dim)
	_ui_layer.add_child(p)
	return p


func _update_dim() -> void:
	_dim.visible = _over.visible or _help.visible or (_history != null and _history.visible) or (_gamble != null and _gamble.visible) or (_book != null and _book.visible) or (_menu != null and _menu.visible)
	if _dim.visible and _coach != null:
		_coach.visible = false  # a screen opened: the hint goes at once, not on its next check


func _build_help() -> void:
	var box: VBoxContainer = _help.get_child(0)
	box.add_theme_constant_override("separation", 10)
	var head := HBoxContainer.new()
	box.add_child(head)
	var title := _label(head, "HOW THIS MACHINE WORKS", 26, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := _rich(head, _keys("F1 or ESC closes, or click outside") if not _touch else "tap outside to close", 14, DIM)
	close.autowrap_mode = TextServer.AUTOWRAP_OFF
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 13)
	cols.add_child(left)
	_label(left, "PLAY", 18, GOLD)
	for step in [
		"1.  Pick a bet (Up / Down). Every spin costs it." if not _touch else "1.  Pick a bet (BET - / BET +). Every spin costs it.",
		"2.  SPIN (Space, or yank the lever)." if not _touch else "2.  Tap SPIN (or yank the lever). Tap again to stop the reels sooner.",
		"3.  3 the same in a line pays (paytable). The 5 lines: 3 rows, 2 diagonals. 2 cherries pay your bet back. GRANDMA is WILD.",
		"4.  JUNK (socks, cans...) fills the reels: 3 of the same pay x1.",
		"5.  Symbols that touch REACT first (fart, flush, boom...). What they destroy, junk refills.",
		("6.  Click" if not _touch else "6.  Tap") + " a symbol to HOLD it for the next spin (not the same spot twice, never Grandma).",
		"Broke? Grandma lends you money (up to 3 IOUs) and takes half your wins until you pay her back. Then her pension: 100 every 4 hours." if wallet == null else
		"This is your real money: bets come straight out of it, wins go straight in. Broke is broke. MENU, WALK AWAY leaves (nothing to cash out)."]:
		_rich(left, _keys(step), 15, TEXT).custom_minimum_size.x = 400
	var right_col := VBoxContainer.new()
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)
	_label(right_col, "THE FEATURES (all designed to keep you here)", 18, GOLD)
	var right := GridContainer.new()
	right.columns = 2
	right.add_theme_constant_override("h_separation", 20)
	right.add_theme_constant_override("v_separation", 8)
	right_col.add_child(right)
	# every text fits 2 lines at this width, so the rows line up
	for h in [
		["moneybag", "JACKPOT (the Sour Pot)", "Every bet feeds it, 3 lemons win it, it MUST drop before the cap. Max bet wins all of it."],
		["toilet", "FREE SPINS (Flush Frenzy)", "A toilet on all 3 reels: 7 free spins, every win x2."],
		["pigeon", "MYSTERY PIGEON", "Once in a blue moon it poops coins on you. No reason."],
		["pig", "PIGGY BANK (Grandma's)", "4%% of every bet drops in. It MUST break within %d spins, and then it's all yours." % TLMachine.PIG_MAX],
		["pin", "FREE SPIN METER (Due-o-meter)", "Losing spins in a row fill it (a win empties it). Full = 3 free spins."],
		["boom", "MULTIPLIER (Fever)", "Spin without stopping: line wins up to x1.5. Stop for %d s and it resets." % int(FEVER_IDLE)],
		["poop", "GAMBLE (Double or Poo)", "After a win (%s): pick a lid. Lemon doubles it, poo takes it." % ("G" if not _touch else "GAMBLE")],
		["sparkles", "RANKS", "Betting unlocks bigger bets and new games. LEMONS VIP: the butler NUDGES reels."],
		["coin", "HOLD & SPIN (Grandma's Purse)", "4+ coins: they stick, 3 respins, a new coin resets them. Fill all 9: THE GRAND."],
		["tooth", "PICK BONUS (Grandma's Handbag)", "Exactly 3 coins: pick pockets, each one pays, until you find her teeth."],
		["grandma", "EXPANDING WILD (Grandma stands up)", "Now and then she stands up and her whole reel turns wild."],
		["sparkles", "TUMBLES (cascades)", "Winners pop and new symbols drop in. New lines pay again: x1, then x2, x3..."],
		["bell", "BONUS WHEEL", "A bell on every reel: spin the wheel. x5 to x50. Or Grandma takes it."],
		["flashlight", "THE MACHINE HAS A DAY", "Now and then: happy hour, power cut, pigeon flock, a cold, the inspector."]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		right.add_child(row)
		var ic := TextureRect.new()
		ic.texture = TLArt.tex(h[0], 32)
		ic.custom_minimum_size = Vector2(34, 34)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(ic)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		row.add_child(v)
		_label(v, h[1], 15, GOLD, 330)
		_label(v, h[2], 13, TEXT, 330)
	# the keys: one full-width strip, 6 even columns
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.35)
	line.custom_minimum_size.y = 2
	box.add_child(line)
	var keys := GridContainer.new()
	keys.columns = 6
	keys.add_theme_constant_override("h_separation", 8)
	keys.add_theme_constant_override("v_separation", 6)
	box.add_child(keys)
	var keylist := [["SPACE", "spin / stop"], ["▲ ▼", "bet"], ["M", "max bet"], ["A", "auto spin"], ["F", "turbo"], ["G", "gamble a win"],
			["CLICK", "hold a symbol"], ["1 2 3 4", "game · VIP nudge"], ["N  L", "notebook · log"], ["TAB", "hide the panel"], ["E", "calm effects"], ["ESC", "menu (quit)"]]
	if _touch:  # what a finger does
		keys.columns = 3
		keylist = [["TAP", "spin, buttons, a symbol to hold it"], ["HOLD", "a finger on anything: what it does"], ["MENU", "effects, notebook, log, walk away"],
			["‹ ›", "the tab by the sign hides the panel"], ["BACK", "the phone's Back opens the menu"], ["SAVES", "after every spin, and when you leave"]]
	for k in keylist:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size.x = 191 if not _touch else 395
		keys.add_child(row)
		var cap := _label(row, k[0], 13, Color("1b1426"))
		var st := StyleBoxFlat.new()
		st.bg_color = Color("e8e0f5")
		st.set_corner_radius_all(4)
		st.content_margin_left = 6
		st.content_margin_right = 6
		cap.add_theme_stylebox_override("normal", st)
		cap.custom_minimum_size.x = 70
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label(row, k[1], 14, TEXT)
	var foot := _label(box, ("Hover anything on the machine to see what it does." if not _touch else "Hold a finger on anything to see what it does.") + "   ·   It saves as you play.   ·   " + (
		"It's all fake money. Grandma is real." if wallet == null else "It's your real money: 1 on the display = 1 in your pocket."), 13, DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Rich text that wraps (used where text may name a key: the key shows as a keycap).
func _rich(parent: Node, text: String, size: int, col: Color) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_color_override("default_color", col)
	l.text = text
	_cap_pad(l)
	parent.add_child(l)
	return l


## Keycap highlights hug their letters (the default padding spills over the next characters).
func _cap_pad(l: RichTextLabel) -> void:
	l.add_theme_constant_override("text_highlight_h_padding", 0)
	l.add_theme_constant_override("text_highlight_v_padding", 1)


## A key on its own, as a small keycap (the look of the help screen's keys).
func _cap(parent: Node, key: String) -> Label:
	var l := _label(parent, key, 11, Color("1b1426"))
	var st := StyleBoxFlat.new()
	st.bg_color = Color("e8e0f5", 0.85)
	st.set_corner_radius_all(3)
	st.content_margin_left = 4
	st.content_margin_right = 4
	l.add_theme_stylebox_override("normal", st)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


const KEY_WORDS := "Space|SPACE|Tab|TAB|Esc|ESC|F1|Enter|Up|Down|UP|DOWN"
## Wherever the text names a key, show the key: "(G)", "Space", "Up/Down", "1, 2, 3" become keycaps.
## `dark` = on a light background (the yellow hints).
func _keys(text: String, dark := false) -> String:
	if text == "":
		return text
	if _touch:  # no keyboard: bracketed keys go, "click" is a tap
		var tok := "(?:%s|F[0-9]{1,2}|[A-Z0-9]|key [0-9]|[0-9]-[0-9])" % KEY_WORDS
		var re := RegEx.create_from_string("\\s*\\(\\s*%s(?:\\s*(?:/|,|·|or)\\s*%s)*\\s*\\)" % [tok, tok])
		var o := re.sub(text, "", true)
		for w in [["SPACE spins, Up/Down changes the bet", "SPIN spins, BET - / + change the bet"], ["Up / Down to change it", "BET - / + change it"],
				["Press again", "Tap again"], ["press it again", "tap it again"], ["Click", "Tap"], ["click", "tap"], ["CLICK", "TAP"]]:
			o = o.replace(w[0], w[1])
		return o
	var cap := func(k: String) -> String:
		k = {"UP": "▲", "DOWN": "▼"}.get(k.to_upper(), k.to_upper())  # arrow keys show their arrow
		return ("[bgcolor=#1b1426][color=#fff176]\u00a0%s\u00a0[/color][/bgcolor]" if dark else "[bgcolor=#e8e0f5][color=#1b1426]\u00a0%s\u00a0[/color][/bgcolor]") % k
	var key := "(?:%s|F[0-9]{1,2}|[A-Z])" % KEY_WORDS
	var out := text
	# keys in brackets: (G), (C / Space), (Up / Down): the brackets go, the keys become caps
	var group := RegEx.create_from_string("\\((%s(?:\\s*(?:/|or|,)\\s*%s)*)\\)" % [key, key])
	var tok := RegEx.create_from_string(key)
	for mt in group.search_all(out):
		var inner := mt.get_string(1)
		var res := ""
		var at := 0
		for t in tok.search_all(inner):
			res += inner.substr(at, t.get_start() - at) + cap.call(t.get_string())
			at = t.get_end()
		res += inner.substr(at)
		out = out.replace(mt.get_string(), res)
	# named keys in running text (whole words only; not inside a tag or a cap already made)
	var word := RegEx.create_from_string("(?<![\\[=/\\w\\x{00a0}])(Up ?/ ?Down|Space|SPACE|Tab|TAB|Esc|ESC|F1)(?![\\w\\]\\x{00a0}])")  # (not "Up", "Enter": ordinary words too)
	var res2 := ""
	var at2 := 0
	for mt in word.search_all(out):
		var w := mt.get_string(1)
		var rendered: String = cap.call("UP") + "\u00a0" + cap.call("DOWN") if w.begins_with("Up") and w.length() > 2 else cap.call(w)
		res2 += out.substr(at2, mt.get_start() - at2) + rendered
		at2 = mt.get_end()
	out = res2 + out.substr(at2)
	# "(key 2)" -> the 2 key; "(1-9)" -> 1 to 9
	var keyn := RegEx.create_from_string("\\(key ([0-9])\\)")
	for mt in keyn.search_all(out):
		out = out.replace(mt.get_string(), cap.call(mt.get_string(1)))
	out = out.replace("(1-9)", "%s-%s" % [cap.call("1"), cap.call("9")])
	# reel keys: "1, 2, 3"
	out = out.replace("1, 2, 3", "%s %s %s" % [cap.call("1"), cap.call("2"), cap.call("3")])
	return out


func _label(parent: Node, text: String, size: int, col: Color, wrap_width := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap_width > 0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap_width
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	b.button_down.connect(func() -> void: sfx.play("press", _rng.randf_range(0.95, 1.05)))
	parent.add_child(b)
	_lift(b)
	return b


## Back to the prototype menu; in the stand-alone exe there is no menu, so quit.
func _to_menu() -> void:
	_save()
	if wallet != null:
		_wallet_sync()
		if closed.get_connections().size() > 0:
			closed.emit()  # back to the host's world
			return
	if ResourceLoader.exists(MENU_SCENE):
		get_tree().change_scene_to_file(MENU_SCENE)
	else:
		get_tree().quit()


# ---------------------------------------------------------------- the info panel

## THE MACHINE'S TRICKS: everything the machine does besides paying lines, one row each (the rules
## in its tip). A row lights up when its trick happens. Folded at first: it's reference.
func _build_tricks(parent: Node) -> void:
	var card := _card(parent, "THE MACHINE'S TRICKS", "hover a row for its rule" if not _touch else "hold a row for its rule")
	_make_foldable(card, "tricks", "8 more  ·  " + ("click" if not _touch else "tap"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 1)
	card.add_child(grid)
	var rows := [
		["fever", [&"dash"], "NONSTOP: UP TO x1.5", "THE MULTIPLIER: every spin you make without stopping adds +0.05 to your line wins, up to x1.5 (the bar on the left). Stop for %d seconds and it drops back to x1." % int(FEVER_IDLE)],
		["pity", [&"party"], "LOSING STREAK PAYS", "THE FREE SPIN METER (right of the reels): every losing spin in a row fills it, any win empties it. Full = 3 free spins."],
		["pig", [&"pig"], "PIGGY BANK", "GRANDMA'S PIGGY BANK: 4%% of every bet drops in. It must break within %d spins, and then all of it is yours." % TLMachine.PIG_MAX],
		["pot", [&"crown"], "JACKPOT SHARE = BET", "THE SOUR POT: every bet adds to it. 3 lemons win it, and it must drop before it gets too big. At your max bet you win all of it; smaller bets win a slice."],
		["gamble", [&"poop"], "DOUBLE OR POO (G)" if not _touch else "DOUBLE OR POO", "GAMBLE (G): bet a win on a 50/50, two lids, a lemon doubles it, a poo loses it. Up to %d times. Collect any time." % TLMachine.GAMBLE_MAX],
		["happen", [&"beer"], "HAPPENINGS x2 x3", "About 1 spin in 60 the machine has a day for a few spins: HAPPY HOUR (wins x2), POWER CUT (wins x3, find the reels with your mouse), a pigeon flock, a cold, Grandma next door, the inspector."],
		["pigeon", [&"pigeon"], "MYSTERY PIGEON", "Now and then a pigeon flies over the reels and drops coins on you."],
		["nudge", [&"lever"], "BUTLER NUDGES", "LEMONS VIP only: about 1 losing spin in 35, the butler offers nudges. Move a reel down a notch to make a win."],
	]
	for r in rows:
		_feat_rows[r[0]] = _chip(grid, r[1], r[2], r[3])


## A card whose title folds it. Folded, it is just its title bar (a short hint where the note was).
## All three start folded; only one is open at a time, so the panel always fits the sign.
func _make_foldable(v: VBoxContainer, key: String, hint: String) -> void:
	var head: HBoxContainer = v.get_child(0)
	head.mouse_filter = Control.MOUSE_FILTER_STOP
	head.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var arrow := _label(head, "›", 20, GOLD)
	arrow.custom_minimum_size = Vector2(14, 0)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.move_child(arrow, 0)
	var note: Label = head.get_child(2)
	head.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_fold_toggle(key))
	_folds[key] = {"v": v, "arrow": arrow, "note": note, "open_note": note.text, "hint": hint, "user": true}
	_fold_show.call_deferred(key, true)


func _fold_show(key: String, folded: bool) -> void:
	var f: Dictionary = _folds[key]
	var v: VBoxContainer = f["v"]
	for i in range(1, v.get_child_count()):
		(v.get_child(i) as Control).visible = not folded
	(f["note"] as Label).text = f["hint"] if folded else f["open_note"]
	var arrow: Label = f["arrow"]
	arrow.pivot_offset = arrow.size * 0.5
	arrow.rotation = 0.0 if folded else PI * 0.5
	_panel_fit.call_deferred()


## You opened or folded a card. Opening one folds the others (one open at a time).
func _fold_toggle(key: String) -> void:
	var f: Dictionary = _folds[key]
	f["user"] = not bool(f["user"])
	_peek_until.erase(key)
	if not f["user"]:
		for k in _folds:
			if k != key:
				_folds[k]["user"] = true
				_peek_until.erase(k)
				_fold_show(k, true)
	_fold_show(key, f["user"])
	sfx.play("press", 1.2)
	_save()


## The panel must end inside its sign, whatever is open: cards that opened by themselves fold first,
## then any other (the log under them always keeps its room).
func _panel_fit() -> void:
	if _side == null:
		return
	var room := _side.size.y + 0.5
	for pass_peeks in [true, false]:
		for k in _folds:
			if _side.get_combined_minimum_size().y <= room:
				return
			var open: bool = ((_folds[k]["v"] as VBoxContainer).get_child(1) as Control).visible
			if open and (_peek_until.has(k) == pass_peeks):
				_peek_until.erase(k)
				_folds[k]["user"] = true
				_fold_show(k, true)


## Something on a folded card just happened: it opens for a moment to show its row, then folds back.
## It only opens if it fits next to what's open (it never pushes the log off the sign).
func _fold_peek(key: String) -> void:
	if not _folds.has(key) or not bool(_folds[key]["user"]) or _panel_folded:
		return
	_fold_show(key, false)
	_peek_until[key] = Time.get_ticks_msec() / 1000.0 + 3.0


func _peek_tick() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for k in _peek_until.keys():
		if now >= float(_peek_until[k]):
			_peek_until.erase(k)
			if bool(_folds[k]["user"]):
				_fold_show(k, true)


## One of the machine's tricks just happened: its row lights up (its card opens for a moment).
func _trick(key: String) -> void:
	if _feat_rows.has(key):
		_fold_peek("tricks")
		_light(_feat_rows[key])


## The tab between the cabinet and the sign: hides the panel (the machine slides to the centre),
## and stays at the screen's right edge to bring it back.
func _build_handle() -> void:
	_handle = Button.new()
	_handle.text = "›"
	_handle.focus_mode = Control.FOCUS_NONE
	TLCabinet.style_button(_handle, Color("3a2d4f"), 22)
	_handle.custom_minimum_size = Vector2(28, 104)
	_handle.size = Vector2(28, 104)
	_handle.position = Vector2(826, 538)  # against the panel's sign (owner: by the panel, not the machine)
	_handle.pressed.connect(func() -> void: _panel_set(not _panel_folded))
	_tip(_handle, func() -> Array:
		if _panel_folded:
			return ["INFO PANEL (Tab)", "Bring back the paytable, the tricks, your rank and what happened."]
		return ["INFO PANEL (Tab)", "Hide the panel: the machine moves to the centre of the screen. " + ("Tab or this tab brings it back." if not _touch else "This tab brings it back.")])
	_stage.add_child(_handle)


## The screen changed shape (or the game just opened): centre the picture, stretch what covers the screen.
func _fit() -> void:
	var vp := get_viewport_rect().size
	_off = ((vp - Vector2(1280, 720)) * 0.5).max(Vector2.ZERO).floor()
	for l: CanvasLayer in [_tip_layer, _ui_layer]:
		l.offset = _off
	for r: ColorRect in [_flash_rect, _dim]:  # these cover the whole screen, not just the picture
		r.set_anchors_preset(Control.PRESET_TOP_LEFT)
		r.position = -_off
		r.size = vp
	_wipe.size = Vector2(vp.x + 400.0, vp.y)
	(_dark.material as ShaderMaterial).set_shader_parameter("screen", vp)
	_panel_place(_panel_t)


func _panel_set(away: bool, instant := false) -> void:
	_panel_folded = away
	if _panel_tw:
		_panel_tw.kill()
	_handle.text = "‹" if away else "›"
	_tip_box.visible = false
	for k in _peek_until.keys():  # nothing half-open behind the scenes
		_peek_until.erase(k)
		if bool(_folds[k]["user"]):
			_fold_show(k, true)
	if instant:
		_panel_place(1.0 if away else 0.0)
		return
	sfx.play("slide", 1.3)
	_panel_tw = create_tween()
	_panel_tw.tween_method(_panel_place, _panel_t, 1.0 if away else 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_save()


## The slide, `t` 0 (panel shown) to 1 (away): the whole picture moves right so the machine is in
## the centre, and the panel goes on past the screen's edge.
func _panel_place(t: float) -> void:
	_panel_t = t
	get_viewport().canvas_transform = Transform2D(0.0, Vector2(PANEL_SHIFT * t, 0.0) + _off)
	_side.position.x = 866.0 + PANEL_AWAY * t
	_sign.position.x = _sign_x0 + PANEL_AWAY * t
	_handle.position.x = lerpf(826.0, 1280.0 - PANEL_SHIFT - 36.0, t)


## Something worth seeing on the hidden panel (a promotion): the tab waves.
func _handle_nudge() -> void:
	if not _panel_folded:
		return
	var tw := _handle.create_tween().set_loops(3)
	tw.tween_property(_handle, "modulate", Color(2.0, 1.8, 0.8), 0.18)
	tw.tween_property(_handle, "modulate", Color.WHITE, 0.25)
	_punch(_handle, 1.2)


func _exit_tree() -> void:
	if get_viewport() != null:
		get_viewport().canvas_transform = Transform2D.IDENTITY  # leave the screen as we found it
