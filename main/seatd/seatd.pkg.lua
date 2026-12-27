local version = ZOI.VERSION or "0.9.3"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- SourceHut's archive of the 0.9.3 tag; the hash matches Alpine Linux's
-- APKBUILD (sha512). Arch Linux builds the same archive (sha256). Upstream
-- signs nothing.
local sha512 =
	"8cb21cfbd9aa25966fe3f586de75d24a8625142ffb49e6ec357875c347d3e92d535467b817d79fdc704f80858a145f1107c488adbf22a1c337dbc6ccccc8b00a"

-- As Arch Linux builds it: the seatd daemon, the seatd-launch helper and
-- libseat, with the systemd-logind backend (libseat talks to logind when
-- it runs, to seatd otherwise), the built-in backend and the manual pages
-- (scdoc), without the examples; upstream's systemd unit, and Arch's
-- sysusers entry for the "seat" group whose members may use seatd.
-- Weston's DRM backend (and other wlroots-style compositors) open their
-- seat through libseat.

metadata({
	name = "seatd",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Minimal seat management daemon, and a universal seat management library",
	website = "https://sr.ht/~kennylevinsen/seatd/",
	git = "https://git.sr.ht/~kennylevinsen/seatd",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Kenny Levinsen",
		website = "https://sr.ht/~kennylevinsen/seatd/",
	},
	bins = { "seatd", "seatd-launch" },
	provides = { "libseat.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "seatd" },
		libs = { "libseat.so.1" },
		hints = { dnf = "seatd", pacman = "seatd", apt = "seatd" },
	},
	tags = { "c", "daemon", "seat", "wayland", "library" },
	sources = {
		{
			url = "https://git.sr.ht/~kennylevinsen/seatd/archive/" .. version .. ".tar.gz",
			name = "seatd-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/scdoc",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- A restart would take the screen and input devices from the running
-- compositors.
service({
	units = {
		systemd = { "seatd.service" },
	},
	restart = false,
})

local src = "seatd-" .. version

function build()
	meson.setup(src, "build", {
		"-Dexamples=disabled",
		"-Dserver=enabled",
		"-Dlibseat-logind=systemd",
		"-Dman-pages=enabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run([[
		install -Dm644 "$SRC/contrib/systemd/seatd.service" -t "$ROOT/usr/lib/systemd/system/"
		install -dm755 "$ROOT/usr/lib/sysusers.d"
		printf 'g seat - -\n' > "$ROOT/usr/lib/sysusers.d/seatd.conf"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()); then the staged daemon,
	-- library, unit and group.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		"$ROOT/usr/bin/seatd" -v 2>&1 | grep -q "$VER"
		readelf -d "$ROOT"/usr/lib/libseat.so.1 | grep -q libsystemd
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libseat)" = "$VER"
		test -f "$ROOT/usr/lib/systemd/system/seatd.service"
		grep -q '^g seat' "$ROOT/usr/lib/sysusers.d/seatd.conf"
		ls "$ROOT"/usr/share/man/man1/seatd.1* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
