# What the test scripts share. Read in from the project's folder with:  . tests/helpers/common.sh
. tools/godot_path.sh

# A fresh clone has no .godot folder yet: Godot reads every file once, or nothing finds anything.
if [ ! -f .godot/global_script_class_cache.cfg ]; then
	echo "First time here: Godot imports the project (a few minutes)..."
	"$GODOT" --headless --path . --import > /dev/null 2>&1
fi

# watched <silence> <out> <command...>: runs it, what it says into <out>, its exit code into <out>.code. Stopped only when it
# says nothing for <silence> seconds (its code is then "stuck"): a busy PC makes everything slower, and slow isn't wrong.
watched() {
	local silence=$1 out=$2 size=-1 now quiet=0; shift 2
	"$@" > "$out" 2>&1 &
	local pid=$!
	while kill -0 $pid 2>/dev/null; do
		sleep 1
		now=$(stat -c %s "$out")
		if [ "$now" != "$size" ]; then size=$now; quiet=0; else quiet=$((quiet + 1)); fi
		if [ $quiet -ge "$silence" ]; then
			kill $pid; wait $pid 2>/dev/null
			echo stuck > "$out.code"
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
