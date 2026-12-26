export VER='0.14.0'
#BLOCK
			meson test -C build --no-suite lint --print-errorlogs
			test -x "$ROOT/usr/bin/malcontent-client"
			for d in malcontent-timerd malcontent-webd malcontent-webd-update \
				malcontent-timer-extension-agent; do
				test -x "$ROOT/usr/lib/$d"
			done
			test -e "$ROOT/usr/lib/security/pam_malcontent.so"
			test -e "$ROOT/usr/lib/libnss_malcontent.so.2"
			if readelf -d "$ROOT/usr/lib/libnss_malcontent.so.2" | grep -q 'libgcc_s'; then
				exit 1
			fi
			ls "$ROOT"/usr/share/polkit-1/actions/*.policy >/dev/null
			ls "$ROOT"/usr/lib/sysusers.d/malcontent-*.conf >/dev/null
			ls "$ROOT"/usr/share/man/man8/malcontent-client.8* >/dev/null
		
