#BLOCK
			export XDG_RUNTIME_DIR="$PWD/runtime-dir"
			mkdir -p -m 700 "$XDG_RUNTIME_DIR"
			export CK_TIMEOUT_MULTIPLIER=5 NO_AT_BRIDGE=1 GTK_A11Y=none
			xvfb-run -a -s '-nolisten local' \
				meson test -C build --no-rebuild --print-errorlogs -t "$CK_TIMEOUT_MULTIPLIER"
		
