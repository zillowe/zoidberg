#BLOCK
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		export WAYLAND_DISPLAY="wl-zoi-$$"
		weston --backend=headless --socket="$WAYLAND_DISPLAY" --idle-time=0 &
		weston_pid=$!
		trap 'kill "$weston_pid"; wait' EXIT
		for i in $(seq 50); do test -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" && break; sleep 0.2; done
		meson test -C build --print-errorlogs
	
