export VER='33.0.3'
#BLOCK
			lib="$ROOT/usr/lib"
			out="$(LD_LIBRARY_PATH="$lib" QT_QPA_PLATFORM=offscreen timeout 60 "$ROOT/usr/bin/obs" --version)"
			printf '%s\n' "$out" | grep -qF "$VER"
			needs() {
				readelf -d "$1" | grep -q "NEEDED.*\[$2" || { echo "$1 does not link $2"; exit 1; }
			}
			needs "$lib/obs-modules/core/obs-webrtc.so" libdatachannel.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" librist.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" libsrt.so
			needs "$lib/obs-modules/core/obs-ffmpeg.so" libva.so
			needs "$lib/obs-modules/core/obs-outputs.so" libmbedtls.so
			needs "$lib/obs-modules/core/obs-filters.so" librnnoise.so
			needs "$lib/obs-modules/core/obs-filters.so" libspeexdsp.so
			needs "$lib/obs-modules/core/obs-x264.so" libx264.so
			needs "$lib/obs-modules/core/linux-pipewire.so" libpipewire-0.3.so
			needs "$lib/obs-modules/core/obs-websocket.so" libqrcodegencpp.so
			needs "$lib/obs-modules/core/obs-qsv11.so" libvpl.so
			test -e "$lib/obs-modules/core/vlc-video.so"
			test -e "$lib/obs-modules/core/obs-nvenc.so"
			test -e "$lib/obs-modules/core/decklink.so"
			test -e "$lib/obs-modules/core/linux-jack.so"
			test -e "$lib/obs-modules/core/sndio.so"
			test -e "$lib/obs-scripting/obslua.so"
			test -e "$lib/obs-scripting/_obspython.so"
			! test -e "$lib/obs-modules/core/obs-browser.so"
			desktop-file-validate "$ROOT/usr/share/applications/com.obsproject.Studio.desktop"
		
