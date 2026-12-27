local version = ZOI.VERSION or "1.11.0"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Alpine Linux's APKBUILD (sha512) for upstream's release
-- tarball (Arch Linux also checks its signature by Alexandre Ratchov).
local sha512 =
	"d6f8a5410aa43a99234c6440042e7c2df4e2837544a995ebcbfc7e1fef09c1966d2ebcb8a2b4308fe9ad193618dca4a097fa9b6d4acc98ddad5863f75f193f0a"

-- As Arch Linux builds it (upstream's configure, the ALSA backend, libbsd
-- as upstream requires on Linux, the sndiod systemd unit and its defaults
-- file). Split so programs linking libsndio do not get the daemon:
--   main:  libsndio.so.9 (the client library)
--   dev:   the header, libsndio.so, the pkg-config file and API pages
--   utils: sndiod, aucat, midicat, sndioctl, their pages and the unit
-- core/ffmpeg links it (the sndio input and output devices).

metadata({
	name = "sndio",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Small audio and MIDI framework from OpenBSD",
	website = "https://sndio.org/",
	git = "https://caoua.org/git/sndio",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alexandre Ratchov",
		website = "https://sndio.org/",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "aucat", "midicat", "sndioctl", "sndiod" },
	},
	sub_provides = {
		main = { "libsndio.so" },
		dev = {},
		utils = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		utils = {
			commands = { "sndiod", "aucat" },
			hints = { pacman = "sndio", apt = "sndiod" },
		},
	},
	tags = { "c", "library", "cli", "audio", "midi" },
	sources = {
		{
			url = "https://sndio.org/sndio-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/libbsd:dev",
					"zoi:@core/make",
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
					"zoi:@core/libbsd",
				},
			},
			dev = {
				required = {
					"zoi:@core/sndio",
				},
			},
			utils = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/libbsd",
					"zoi:@core/sndio",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "sndiod.service" },
	},
})

local src = "sndio-" .. version
local lib_files = { "usr/lib/libsndio.so.*" }
local dev_files = { "usr/include", "usr/lib/libsndio.so", "usr/lib/pkgconfig", "usr/share/man/man3" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr --mandir=/usr/share/man --enable-alsa
			make -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (with Arch Linux's systemd unit and defaults), then
	-- each sub-package keeps its files.
	sh.run(
		[[
		make -C "$SRC" DESTDIR="$ROOT" install
		install -D -m644 "$SRC/contrib/sndiod.service" -t "$ROOT/usr/lib/systemd/system"
		install -D -m644 "$SRC/contrib/default.sndiod" "$ROOT/etc/default/sndiod"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep(lib_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "utils" then
		files.remove(lib_files)
		files.remove(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			readelf -d "$ROOT"/usr/lib/libsndio.so.* | grep -q 'libasound'
			readelf -Ws --dyn-syms "$ROOT"/usr/lib/libsndio.so.* | grep -q ' sio_open$'
		]],
		dev = [[
			test -f "$ROOT/usr/include/sndio.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" sndio
		]],
		-- aucat converts a WAV file offline (no audio device needed).
		utils = [[
			export LD_LIBRARY_PATH="$PWD/$SRC/libsndio"
			w="$(mktemp -d "$PWD/sndio-test.XXXXXX")"
			{
				printf 'RIFF\044\000\001\000WAVEfmt \020\000\000\000\001\000\001\000\200\273\000\000\000\167\001\000\002\000\020\000data\000\000\001\000'
				head -c 65536 /dev/zero
			} > "$w/in.wav"
			"$ROOT/usr/bin/aucat" -n -i "$w/in.wav" -o "$w/out.wav"
			test -s "$w/out.wav"
			rm -rf "$w"
			test -f "$ROOT/usr/lib/systemd/system/sndiod.service"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
