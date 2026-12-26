#BLOCK
			meson test -C build --print-errorlogs
			for d in gvfsd gvfsd-fuse gvfsd-metadata gvfsd-trash gvfsd-sftp \
				gvfsd-admin gvfsd-cdda gvfsd-http gvfs-udisks2-volume-monitor; do
				test -x "$ROOT/usr/lib/$d"
			done
			test -e "$ROOT/usr/lib/gio/modules/libgioremote-volume-monitor.so"
			ls "$ROOT"/usr/lib/gvfs/libgvfscommon.so >/dev/null
			ls "$ROOT"/usr/share/man/man1/gvfsd.1* >/dev/null
			if test -e "$ROOT/usr/lib/gvfsd-smb"; then exit 1; fi
		
