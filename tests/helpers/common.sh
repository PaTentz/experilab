# What the test scripts share. Read in from the project's folder with:  . tests/helpers/common.sh
. tools/godot_path.sh

# A fresh clone has no .godot folder yet: Godot reads every file once, or nothing finds anything.
if [ ! -f .godot/global_script_class_cache.cfg ]; then
	echo "First time here: Godot imports the project (a few minutes)..."
	"$GODOT" --headless --path . --import > /dev/null 2>&1
fi

SILENCE=180        # seconds without a word: the process is stuck
SILENT_START=300   # the same until the game is up ("AT    " in smoke_test.gd): starting it says nothing on the way, nor does the editor

# watched <out> <command...>: runs it, what it says into <out>, its exit code into <out>.code. Stopped only when it says
# nothing for too long (its code is then "stuck" or "stuck at its start"): a busy PC makes everything slower, and slow isn't wrong.
watched() {
	local out=$1 size=-1 now quiet=0 limit=$SILENT_START why="stuck at its start"; shift
	"$@" > "$out" 2>&1 &
	local pid=$!
	while kill -0 $pid 2>/dev/null; do
		sleep 1
		now=$(stat -c %s "$out")
		if [ "$now" != "$size" ]; then
			size=$now; quiet=0
			grep -q "^AT    " "$out" && { limit=$SILENCE; why=stuck; }
		else
			quiet=$((quiet + 1))
		fi
		if [ $quiet -ge "$limit" ]; then
			kill $pid; wait $pid 2>/dev/null
			echo "$why" > "$out.code"
			return
		fi
	done
	wait $pid
	echo $? > "$out.code"
}

# end_logs <folder> <0 = all well>: what the processes said is kept when something went wrong.
end_logs() {
	if [ "$2" -eq 0 ]; then rm -rf "$1"; else echo "everything the processes said: $(cygpath -w "$1" 2>/dev/null || echo "$1")"; fi
}
