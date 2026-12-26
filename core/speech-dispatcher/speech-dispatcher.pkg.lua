local version = ZOI.VERSION or "0.12.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball (unsigned). The hash is Arch Linux's and Alpine
-- Linux's (speech-dispatcher 0.12.1 sha512sums).
local sha512 =
	"f386bb25d80e85153db4907c5adece519a86084676a39f958a4f56e53bb957cb9b1232c4e648e73ef8dc5d1ab8e0cd64a5e0d151775fdd8f3b175f47f4864422"

-- As Arch Linux builds it, split as Arch Linux does: `libs` is libspeechd
-- (Arch's libspeechd: the client library, its headers and pkg-config
-- file), which BRLTTY's speech driver and other clients use
-- (`zoi:@core/speech-dispatcher:libs`); `main` is the server, its output
-- modules, the tools and the Python bindings. Speech comes from eSpeak NG
-- (and through it MBROLA voices, which users install themselves);
-- Festival is used when installed. Audio goes through PipeWire
-- (main/pipewire, as Arch Linux), PulseAudio, ALSA, OSS or libao
-- (main/libao, as Arch Linux). Alpine Linux's patch lets the tests build
-- with GCC 14.

metadata({
	name = "speech-dispatcher",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "High-level device independent layer for speech synthesis interface",
	website = "https://freebsoft.org/speechd",
	git = "https://github.com/brailcom/speechd",
	-- The server and modules are GPL-2.0-or-later (a few files
	-- GPL-3.0-or-later), libspeechd and the Python bindings
	-- LGPL-2.1-or-later, the manuals GFDL-1.2-or-later.
	license = "GPL-2.0-or-later AND GPL-3.0-or-later AND LGPL-2.1-or-later AND GFDL-1.2-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Brailcom and the Speech Dispatcher contributors",
		website = "https://freebsoft.org/speechd",
	},
	sub_packages = { "main", "libs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "speech-dispatcher", "spd-conf", "spd-say" },
		libs = {},
	},
	sub_provides = {
		main = {},
		libs = { "libspeechd.so" },
	},
	backup = {
		"${usrroot}/etc/speech-dispatcher/clients/emacs.conf",
		"${usrroot}/etc/speech-dispatcher/modules/dtk-generic.conf",
		"${usrroot}/etc/speech-dispatcher/modules/epos-generic.conf",
		"${usrroot}/etc/speech-dispatcher/modules/espeak-ng.conf",
		"${usrroot}/etc/speech-dispatcher/modules/espeak-ng-mbrola.conf",
		"${usrroot}/etc/speech-dispatcher/modules/espeak-ng-mbrola-generic.conf",
		"${usrroot}/etc/speech-dispatcher/modules/festival.conf",
		"${usrroot}/etc/speech-dispatcher/modules/llia_phon-generic.conf",
		"${usrroot}/etc/speech-dispatcher/modules/mary-generic.conf",
		"${usrroot}/etc/speech-dispatcher/modules/swift-generic.conf",
		"${usrroot}/etc/speech-dispatcher/speechd.conf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "speech-dispatcher" },
			hints = { dnf = "speech-dispatcher", pacman = "speech-dispatcher" },
		},
		libs = {
			libs = { "libspeechd.so.2" },
			hints = { dnf = "speech-dispatcher-libs", pacman = "libspeechd" },
		},
	},
	tags = { "c", "daemon", "library", "speech", "accessibility" },
	sources = {
		{
			url = "https://github.com/brailcom/speechd/releases/download/" .. version .. "/speech-dispatcher-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/dotconf",
					"zoi:@core/espeak-ng",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/intltool",
					"zoi:@core/libsndfile:dev",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/python",
					"zoi:@core/python/pyxdg",
					"zoi:@core/systemd",
					"zoi:@core/texinfo",
					"zoi:@main/libao:dev",
					"zoi:@main/pipewire:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/dotconf",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libsndfile",
					"zoi:@core/libtool",
					"zoi:@core/pulseaudio:libs",
					"zoi:@core/python",
					"zoi:@core/python/pyxdg",
					"zoi:@core/speech-dispatcher:libs",
					"zoi:@core/systemd:libs",
					"zoi:@main/libao",
					"zoi:@main/pipewire:libs",
				},
				optional = {
					"zoi:@core/espeak-ng:speech output using eSpeak NG",
					"zoi:@core/mbrola:MBROLA voices through eSpeak NG (voices not included)",
					"zoi:@core/pulseaudio:PulseAudio sound server",
					"zoi:@main/pipewire:PipeWire sound server",
				},
			},
			libs = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libtool",
				},
			},
		},
	},
})

-- The users' service; speech-dispatcherd.service is a system-wide server,
-- which desktops do not use.
service({
	units = {
		systemd = { "speech-dispatcher.socket" },
	},
})

local src = "speech-dispatcher-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-run_test-define-_GNU_SOURCE.patch"]],
			{ SRC = src }
		)
	end)
end

function build()
	-- Arch Linux's options, with the audio outputs named. Built once, for
	-- both sub-packages' runs.
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-static",
			"--libexecdir=/usr/lib/speech-dispatcher",
			"--with-ibmtts=no",
			"--with-kali=no",
			"--with-baratinoo=no",
			"--with-voxin=no",
			"--without-flite",
			"--with-espeak-ng",
			"--with-pulse",
			"--with-alsa",
			"--with-oss",
			"--with-libao",
			"--with-pipewire",
			"--without-nas",
			"--with-systemdsystemunitdir=/usr/lib/systemd/system",
			"--with-systemduserunitdir=/usr/lib/systemd/user",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		# As Arch Linux: libspeechd's headers live in their own directory.
		sed -i 's|includedir=.*|includedir=${prefix}/include/speech-dispatcher|' \
			"$ROOT/usr/lib/pkgconfig/speech-dispatcher.pc"
	]])
	if sub == "main" then
		-- Arch Linux's removals: modules for synthesizers it does not
		-- build (Cicero and the old eSpeak, not packaged; Flite, which
		-- Arch Linux builds without), and the libs sub-package's files.
		files.remove({
			"etc/speech-dispatcher/modules/cicero.conf",
			"etc/speech-dispatcher/modules/espeak.conf",
			"etc/speech-dispatcher/modules/espeak-mbrola-generic.conf",
			"etc/speech-dispatcher/modules/flite.conf",
			"usr/lib/speech-dispatcher/speech-dispatcher-modules/sd_cicero",
			"usr/include",
			"usr/lib/libspeechd*.so*",
			"usr/lib/pkgconfig",
		})
	elseif sub == "libs" then
		files.keep({
			"usr/include",
			"usr/lib/libspeechd*.so*",
			"usr/lib/pkgconfig",
		})
	end

	zlicense(src .. "/COPYING.GPL-2")
	zlicense(src .. "/COPYING.GPL-3")
	zlicense(src .. "/COPYING.LGPL")
	-- The manuals' licence (GFDL), as upstream ships it.
	zlicense(src .. "/doc/fdl.texi")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "libs" then
		-- A client built against the staged headers and library. Without a
		-- server, connecting fails cleanly instead of crashing.
		sh.run([[
			test -f "$ROOT/usr/include/speech-dispatcher/libspeechd.h"
			grep -q 'includedir=${prefix}/include/speech-dispatcher' "$ROOT/usr/lib/pkgconfig/speech-dispatcher.pc"
			w="$(mktemp -d "$PWD/speechd-test.XXXXXX")"
			cd "$w"
			cat > t.c <<'C'
#include <stdio.h>
#include <stdlib.h>
#include <libspeechd.h>
int main(void)
{
	char *error = NULL;
	SPDConnection *c;

	setenv("SPEECHD_ADDRESS", "unix_socket:/nonexistent/speechd.sock", 1);
	c = spd_open2("zoi", NULL, NULL, SPD_MODE_SINGLE, NULL, 0, &error);
	if (c) {
		spd_close(c);
		return 1;
	}
	puts(error ? error : "no connection");
	free(error);
	return 0;
}
C
			gcc $(pkg-config --cflags glib-2.0) -I"$ROOT/usr/include/speech-dispatcher" t.c -o t \
				-L"$ROOT/usr/lib" -lspeechd
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			cd - >/dev/null
			rm -rf "$w"
		]])
	else
		-- Upstream's tests (built by make check; those that talk to a
		-- running server are not run by it), as Alpine Linux runs them;
		-- then the staged server and modules, with the build tree's
		-- libspeechd (the libs sub-package's).
		autotools.check(src)
		sh.run(
			[[
			export LD_LIBRARY_PATH="$PWD/$SRC/src/api/c/.libs"
			"$ROOT/usr/bin/speech-dispatcher" --version | grep -qF "$VER"
			"$ROOT/usr/bin/spd-say" --version | grep -qF "$VER"
			m="$ROOT/usr/lib/speech-dispatcher/speech-dispatcher-modules"
			test -x "$m/sd_espeak-ng"
			test -x "$m/sd_generic"
			readelf -d "$ROOT/usr/lib/speech-dispatcher/spd_pipewire.so" | grep -q 'libpipewire'
			readelf -d "$ROOT/usr/lib/speech-dispatcher/spd_libao.so" | grep -q 'libao'
			test ! -e "$m/sd_cicero"
			test -f "$ROOT/usr/lib/systemd/system/speech-dispatcherd.service"
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'import speechd, speechd_config'
		]],
			{ SRC = src, VER = version }
		)
	end
	return true
end
