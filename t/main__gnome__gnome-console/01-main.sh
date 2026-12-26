#BLOCK
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		dbus-run-session -- mutter --headless --wayland --no-x11 --virtual-monitor 1024x768 -- \
			meson test -C build --print-errorlogs
	
