#BLOCK
		export XDG_RUNTIME_DIR="$PWD/runtime-dir"
		mkdir -p -m 700 "$XDG_RUNTIME_DIR"
		export LC_COLLATE=en_US.UTF-8 LIBGL_ALWAYS_SOFTWARE=1
		export WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS=1
		xvfb-run -a -s '-nolisten local' dbus-run-session \
			meson test -C build --print-errorlogs
	
