extends CanvasLayer

# --- Toggle ---
const ENABLED := true

# --- Quote Tiers ---
# Tier 1: Lightweight (Funny / Pop Culture)
var QUOTES_TIER_1 := PackedStringArray([
	"It's not the fall that kills you; it's the sudden stop at the end. — Douglas Adams",
	"Gravity: It's not just a good idea. It's the law. — Popular culture maxim",
	"Flying is simply the art of throwing yourself at the ground and missing. — Douglas Adams",
	"Anybody can jump a motorcycle. The trouble begins when you try to land it. — Evel Knievel",
	"You don't fall out of nowhere. You have to jump a little bit to hit the ground. — Stanislaw Jerzy Lec",
	"If at first you don't succeed, skydiving is definitely not for you. — Steven Wright",
	"Mountain climbing is extended periods of intense boredom, interrupted by occasional moments of sheer terror. — Traditional mountaineering adage",
	"As I hammered in the last bolt and staggered over the rim... I do recall that El Cap seemed to be in much better condition than I was. — Warren Harding",
	"If you fall, act like you're swimming to amuse your friends. — Jack Handey",
	"The path of righteousness is heavily obstructed by poor footing. — The Tick",
	"You're off to great places, today is your day. Your mountain is waiting, so get on your way. — Dr. Seuss",
	"That wasn't flying! That was falling with style! — Woody (Toy Story)",
	"What goes up must come down. — Isaac Newton",
	"If at first you don't succeed, try, try again. Then quit. No use being a damn fool about it. — W.C. Fields",
	"You tried your best and you failed miserably. The lesson is, never try. — Homer Simpson (The Simpsons)",
	"I'm sick of following my dreams, man. I'm just going to ask where they're going and hook up with 'em later. — Mitch Hedberg",
	"I have not failed. I've just found 10,000 ways that won't work. — Thomas Edison",
	"Never give up. Never surrender! — Commander Peter Quincy Taggart (Galaxy Quest)",
	"It's just a flesh wound! — The Black Knight (Monty Python and the Holy Grail)",
	"Hard work never killed anybody, but why take a chance? — Edgar Bergen",
	"The road to success is dotted with many tempting parking spaces. — Will Rogers",
	"I love deadlines. I love the whooshing noise they make as they go by. — Douglas Adams",
	"Even if you are on the right track, you'll get run over if you just sit there. — Will Rogers",
	"By working faithfully eight hours a day you may eventually get to be boss and work twelve hours a day. — Robert Frost",
	"I am so far behind I think I'm first. — Charles Schulz",
	"Anyone who has never made a mistake has never tried anything new. — Albert Einstein",
	"I can do this all day. — Steve Rogers (Captain America)",
	"If you're going through hell, keep going. — Winston Churchill",
	"I didn't fail the test. I just found 100 ways to do it wrong. — Benjamin Franklin",
])

# Tier 2: Middleweight (Motivational / Sweaty)
var QUOTES_TIER_2 := PackedStringArray([
	"If you're not falling, you're not learning. — Maureen Beck",
	"99 percent of my training is falling. Training for climbing means falling over and over again. — Janja Garnbret",
	"He who would leap high must take a long run. — Danish Proverb",
	"Jumping from boulder to boulder and never falling... is easier than it sounds; you just can't fall when you get into the rhythm of the dance. — Jack Kerouac",
	"We have to continually be jumping off cliffs and developing our wings on the way down. — Kurt Vonnegut",
	"You have to leap off towers of your own making and build your wings on the way down. — Ray Bradbury",
	"You keep putting one foot in front of the other, and then one day you look back and you've climbed a mountain. — Tom Hiddleston",
	"Every mountain top is within reach if you just keep climbing. — Barry Finlay",
	"Because in the end, you won't remember the time you spent working in an office or mowing the lawn. Climb that goddamn mountain. — Jack Kerouac",
	"The word 'alpinism' means climbing with the greatest possible efficiency and the least possible equipment. — Yvon Chouinard",
	"Why do we fall, Bruce? So we can learn to pick ourselves up. — Alfred Pennyworth",
	"Because it's there. — George Mallory",
	"Fall seven times, stand up eight. — Japanese Proverb",
	"The mountains are calling and I must go. — John Muir",
	"That's one small step for a man, one giant leap for mankind. — Neil Armstrong",
	"Leap and the net will appear. — John Burroughs",
	"I like the simplicity of soloing. You've got no gear, no partner... It's just you and the wall. — Alex Honnold",
	"There's always gonna be another mountain... It's the climb. — Miley Cyrus",
	"I'm learning to fly, but I ain't got wings. Coming down is the hardest thing. — Tom Petty",
	"Hardship is inevitable in climbing, but it's what makes the summit so sweet. — Tommy Caldwell",
	"Do not look down, or you will fall. — Traditional Proverb",
	"A fall into a ditch makes you wiser. — Chinese Proverb",
	"The climb might be tough, but the view from the top is worth every breathless step. — Anonymous outdoor wisdom",
	"He who climbs a ladder must begin at the first step. — Walter Scott",
	"We are what we repeatedly do. Excellence, then, is not an act, but a habit. — Will Durant (Summarizing Aristotle)",
	"Repetition is the mother of learning, the father of action, which makes it the architect of accomplishment. — Zig Ziglar",
	"Practice isn't the thing you do once you're good. It's the thing you do that makes you good. — Malcolm Gladwell",
	"Don't stop when you're tired. Stop when you're done. — David Goggins",
	"I hated every minute of training, but I said, 'Don't quit. Suffer now and live the rest of your life as a champion.' — Muhammad Ali",
	"It does not matter how slowly you go as long as you do not stop. — Confucius",
	"You can't beat the person who never gives up. — Babe Ruth",
	"A river cuts through rock, not because of its power, but because of its persistence. — Jim Watkins",
	"Energy and persistence conquer all things. — Benjamin Franklin",
	"The brick walls are there for a reason... to give us a chance to show how badly we want something. — Randy Pausch",
	"It's not that I'm so smart, it's just that I stay with problems longer. — Albert Einstein",
	"Success is not final, failure is not fatal: it is the courage to continue that counts. — Winston Churchill",
	"Courage doesn't always roar. Sometimes courage is the quiet voice at the end of the day saying, 'I will try again tomorrow.' — Mary Anne Radmacher",
	"We must all suffer from one of two pains: the pain of discipline or the pain of regret. — Jim Rohn",
	"Pain is temporary. Quitting lasts forever. — Lance Armstrong",
	"If you fall behind, run faster. Never give up, never surrender, and rise up against the odds. — Jesse Jackson",
	"Pain is inevitable. Suffering is optional. — Haruki Murakami",
])

# Tier 3: Heavyweight (Deep / Existential)
var QUOTES_TIER_3 := PackedStringArray([
	"The harder you fall, the heavier your heart; the heavier your heart, the stronger you climb; the stronger you climb, the higher your pedestal. — Criss Jami",
	"Without a rope, there is no fear because to fall is unthinkable. — Catherine Destivelle",
	"We fall, we break, we fail. But then, we rise, we heal, we overcome. — Anonymous proverb",
	"To dare is to lose one's footing momentarily. Not to dare is to lose oneself. — Søren Kierkegaard",
	"Getting to the top is optional. Getting down is mandatory. — Ed Viesturs",
	"Climb if you will, but remember that courage and strength are nought without prudence... — Edward Whymper",
	"There are old climbers and bold climbers, but no old, bold climbers. — Classic mountaineering maxim",
	"Mountains have a way of dealing with overconfidence. — Hermann Buhl",
	"He who climbs upon the highest mountains laughs at all tragedies, real or imaginary. — Friedrich Nietzsche",
	"To fall is nothing. It is only in failing to rise that the true sin lies. — Alexandre Dumas",
	"He fell, but he fell attempting great things. — Ovid",
	"It's a long way down, and the ground gets mighty hard. — Johnny Cash",
	"Mountains are not fair or unfair, they are just dangerous. — Reinhold Messner",
	"He who has a why to live for can bear almost any how. — Friedrich Nietzsche",
	"The world breaks everyone, and afterward, many are strong at the broken places. — Ernest Hemingway",
	"There is no coming to consciousness without pain. — Carl Jung",
	"Out of suffering have emerged the strongest souls; the most massive characters are seared with scars. — Khalil Gibran",
	"To live is to suffer, to survive is to find some meaning in the suffering. — Friedrich Nietzsche",
	"One must imagine Sisyphus happy. — Albert Camus",
	"You may encounter many defeats, but you must not be defeated. — Maya Angelou",
	"Giving up doesn't always mean you are weak; sometimes it means that you are strong enough to let go. — Anonymous Proverb",
	"And once the storm is over, you won't remember how you made it through... But one thing is certain. When you come out of the storm, you won't be the same person who walked in. — Haruki Murakami",
	"There is no despair so absolute as that which comes with the first moments of our first great sorrow. — George Eliot",
	"It is impossible to live without failing at something, unless you live so cautiously that you might as well not have lived at all. — J.K. Rowling",
	"There are some things you learn best in calm, and some in storm. — Willa Cather",
	"Despair is the price one pays for setting oneself an impossible aim. — Graham Greene",
	"You never know how strong you are, until being strong is your only choice. — Bob Marley",
	"My scars remind me that I did indeed survive my deepest wounds. — Steve Goodier",
	"Some of us think holding on makes us strong; but sometimes it is letting go. — Hermann Hesse",
])

# --- Timing ---
const FADE_IN_TIME := 0.5
const DISPLAY_TIME := 5.0       # total time the quote stays on screen
const FADE_OUT_START := 4.0     # the fade-out begins this many seconds in
const COOLDOWN := 5.0
const PEAK_ALPHA := 0.4    # the quote never reaches full opacity (a touch see-through)

# --- Fall distance thresholds ---
const MIN_FALL_DISTANCE := 80.0
const TIER_1_THRESHOLD := 100.0
const TIER_2_THRESHOLD := 200.0
const TIER_3_THRESHOLD := 350.0

@onready var label: Label = $QuoteLabel

var _is_showing := false
var _cooldown_timer := 0.0
var _display_timer := 0.0


func _ready() -> void:
	call_deferred("_connect_player")
	label.add_theme_font_override("font", preload("res://prototypes/tower/assets/fonts/PixelOperator8-Bold.ttf"))
	label.add_theme_font_size_override("font_size", 7)
	label.add_theme_color_override("font_color", Color(1, 0.85, 0.3, 1))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	label.add_theme_constant_override("outline_size", 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	label.modulate = Color(1, 1, 1, 0.0)


func _connect_player() -> void:
	var player := get_tree().get_first_node_in_group(Groups.PLAYER)
	if player and player.has_signal("hard_land"):
		player.hard_land.connect(_on_hard_land)


func _process(delta: float) -> void:
	# Keep label centered on screen — do NOT follow camera position
	# (QuoteDisplay is a child of Game which already tracks the camera)

	if _is_showing:
		_display_timer -= delta
		_update_animation(delta)
		if _display_timer <= 0.0:
			_hide_quote()
	elif _cooldown_timer > 0.0:
		_cooldown_timer -= delta


func _on_hard_land(fall_distance: float) -> void:
	if not ENABLED:
		return
	if _is_showing or _cooldown_timer > 0.0:
		return
	var tier := _get_tier(fall_distance)
	if tier == 0:
		return
	var quote := _pick_quote(tier)
	if not quote.is_empty():
		_show_quote(quote)


func _get_tier(fall_distance: float) -> int:
	if fall_distance >= TIER_3_THRESHOLD:
		return 3
	elif fall_distance >= TIER_2_THRESHOLD:
		return 2
	elif fall_distance >= TIER_1_THRESHOLD:
		return 1
	return 0


func _pick_quote(tier: int) -> String:
	var quotes: PackedStringArray
	match tier:
		1: quotes = QUOTES_TIER_1
		2: quotes = QUOTES_TIER_2
		3: quotes = QUOTES_TIER_3
		_: return ""
	if quotes.is_empty():
		# An empty tier (tier 3 has no quotes yet) falls back to the one below, so the BIGGEST
		# falls are not the ones that get no quote at all.
		return _pick_quote(tier - 1) if tier > 1 else ""
	return quotes[randi() % quotes.size()]


func _show_quote(text: String) -> void:
	label.text = text
	label.visible = true
	label.modulate = Color(1, 1, 1, 0.0)
	_is_showing = true
	_display_timer = DISPLAY_TIME
	_cooldown_timer = COOLDOWN


func _update_animation(_delta: float) -> void:
	var elapsed := DISPLAY_TIME - _display_timer
	if elapsed < FADE_IN_TIME:
		# Quick fade in
		label.modulate.a = clampf(elapsed / FADE_IN_TIME, 0.0, 1.0) * PEAK_ALPHA
	elif elapsed < FADE_OUT_START:
		# Hold at peak until the fade-out begins
		label.modulate.a = PEAK_ALPHA
	else:
		# Fade out over the final stretch (FADE_OUT_START .. DISPLAY_TIME)
		label.modulate.a = clampf(
			1.0 - (elapsed - FADE_OUT_START) / (DISPLAY_TIME - FADE_OUT_START),
			0.0, 1.0
		) * PEAK_ALPHA


func _hide_quote() -> void:
	label.visible = false
	label.modulate = Color(1, 1, 1, 0.0)
	_is_showing = false
