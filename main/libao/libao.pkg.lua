local version = ZOI.VERSION or "1.2.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Xiph's GitLab archive of the tag; the hash matches Arch Linux's
-- sha512sums (and Alpine Linux's, for GitHub's identical archive). Upstream
-- signs nothing.
local sha512 =
	"d2736d25b60862e7d7469611ce31b1df40a4366ab160e2ff1b46919ae91692d1596c8468e4f016303b306fc3ac1bddc7b727f535a362f403c3fe7c6532e9045a"

-- libao, Xiph's cross-platform audio output library, as Arch Linux builds
-- it: with the upstream fix Arch Linux applies (patches/, a missing
-- <time.h>), ALSA mmap, the ALSA, OSS and PulseAudio plugins (PulseAudio
-- through PipeWire's server on a Parlex desktop) and Arch's /etc/libao.conf
-- (ALSA's default device). core/speech-dispatcher's libao output uses it.
--   main: libao.so.4, its plugins and /etc/libao.conf
--   dev:  the headers, .so link, pkg-config file and autoconf macro

metadata({
	name = "libao",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Cross-platform audio output library and plugins",
	website = "https://xiph.org/ao/",
	git = "https://gitlab.xiph.org/xiph/libao",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xiph.Org Foundation",
		website = "https://xiph.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libao.so" },
		dev = {},
	},
	backup = { "${usrroot}/etc/libao.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libao.so.4" },
			hints = { dnf = "libao", pacman = "libao", apt = "libao4" },
		},
	},
	tags = { "c", "library", "audio" },
	sources = {
		{
			url = "https://gitlab.xiph.org/xiph/libao/-/archive/" .. version .. "/libao-" .. version .. ".tar.gz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/libao",
				},
			},
		},
	},
})

local src = "libao-" .. version
local dev_files = { "usr/include", "usr/lib/libao.so", "usr/lib/pkgconfig", "usr/share/aclocal" }

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/libao-1.2.2-add-missing-time-include.patch"
			cd "$SRC" && autoreconf -fiv
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--enable-alsa-mmap" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT"/usr/lib/libao.a
		install -Dm644 "$PKGLUADIR/libao.conf" "$ROOT/etc/libao.conf"
	]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream has no tests: the staged plugins link their sound
		-- systems, and the library writes a WAV file through its built-in
		-- file driver (plugins load from /usr/lib/ao only).
		main = [[
			for p in alsa oss pulse; do
				test -f "$ROOT/usr/lib/ao/plugins-4/lib$p.so"
			done
			readelf -d "$ROOT/usr/lib/ao/plugins-4/libalsa.so" | grep -q 'NEEDED.*libasound'
			readelf -d "$ROOT/usr/lib/ao/plugins-4/libpulse.so" | grep -q 'NEEDED.*libpulse'
			test -f "$ROOT/etc/libao.conf"
			cat > t.c <<'EOF2'
#include <ao/ao.h>
#include <string.h>
int main(void) {
	ao_initialize();
	int id = ao_driver_id("wav");
	ao_sample_format f;
	memset(&f, 0, sizeof f);
	f.bits = 16; f.channels = 1; f.rate = 8000; f.byte_format = AO_FMT_LITTLE;
	ao_device *d = ao_open_file(id, "t.wav", 1, &f, NULL);
	if (!d) return 1;
	static char buf[16000];
	ao_play(d, buf, sizeof buf);
	ao_close(d);
	ao_shutdown();
	return 0;
}
EOF2
			cc t.c -o t -I"$SRC/include" -L"$ROOT/usr/lib" -l:libao.so.4
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./t
			test -s t.wav
			rm t.c t t.wav
		]],
		dev = [[
			test -f "$ROOT/usr/include/ao/ao.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ao)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
