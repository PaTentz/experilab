# Which Godot the scripts in tests/ and tools/ use. Read it in with:  . tools/godot_path.sh   (it sets $GODOT)
# 1. the GODOT variable, if you set one:   GODOT=/path/to/godot bash tests/run_smoke.sh
# 2. the owner's own copy, if it's on this PC
# 3. "godot" from your PATH
OWNERS_GODOT="/c/Users/Razonard/Downloads/Godot_v4.8-stable_win64_console.exe"
if [ -z "$GODOT" ]; then
	if [ -f "$OWNERS_GODOT" ]; then
		GODOT="$OWNERS_GODOT"
	elif command -v godot > /dev/null; then
		GODOT=godot
	else
		echo "Godot 4.8 not found. Say where it is:  GODOT=/path/to/godot bash $0"
		exit 1
	fi
fi
