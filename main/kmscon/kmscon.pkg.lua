local version = ZOI.VERSION or "10.1.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v10.1.3 tag (Arch Linux builds the same tag
-- from git); the hash matches Gentoo's Manifest (sha512). Upstream signs
-- nothing.
local sha512 =
	"7419e69d69a8be6df0feb2c7e44c6ff0cbb799e0880715430155ecf50de5f2989c440482789e36b10054dae618e2169b8d82e14c3b5f724be2238bcab325330e"

-- kmscon, a virtual console on KMS/DRM instead of the kernel's fbcon
-- (Fedora 45's new default VT console): full Unicode with Pango or
-- FreeType fonts, xkbcommon keymaps, hardware-accelerated rendering
-- (DRM 3D with GBM, EGL and GLES 2), multi-seat through systemd, with
-- kmsconvt@.service to take over getty on a VT. Built as Arch Linux
-- builds it (every video, renderer and font backend whose libraries are
-- in Zoidberg, D-Bus, the manual pages, upstream's tests) and split as
-- Arch: kmscon and its terminfo entry (terminfo), which other hosts can
-- install alone. The font and video backends are modules loaded at run
-- time, so Pango, fontconfig and Mesa are optional, as in Arch.
-- libseat stays off (upstream's default, and Arch's): kmscon would then
-- run as a PAM session from /usr/lib/pam.d/kmscon, a directory
-- Zoidberg's PAM (@core/pam, built without a vendor directory) does not
-- read.

metadata({
	name = "kmscon",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "KMS/DRM based virtual console emulator",
	website = "https://github.com/kmscon/kmscon",
	git = "https://github.com/kmscon/kmscon",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Herrmann and the kmscon contributors",
		website = "https://github.com/kmscon/kmscon",
	},
	sub_packages = { "main", "terminfo" },
	main_subs = { "main" },
	sub_bins = {
		main = { "kmscon", "kmscon-launch-gui" },
		terminfo = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "kmscon" },
			hints = { dnf = "kmscon", pacman = "kmscon" },
		},
	},
	tags = { "c", "terminal", "console", "drm" },
	sources = {
		{
			url = "https://github.com/kmscon/kmscon/archive/v" .. version .. ".tar.gz",
			name = "kmscon-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/check",
					"zoi:@core/dbus",
					"zoi:@core/docbook/xsl",
					"zoi:@core/fontconfig",
					"zoi:@core/freetype2",
					"zoi:@core/gcc",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/libxslt",
					"zoi:@core/linux/api-headers",
					"zoi:@core/meson",
					-- tic, for the terminfo entry
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@core/zlib",
					-- a font for upstream's tests
					"zoi:@main/fonts/ttf-dejavu",
					"zoi:@main/libglvnd",
					"zoi:@main/libtsm:dev",
					"zoi:@main/mesa",
					"zoi:@main/pango:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					-- kmscon-launch-gui is a shell script
					"zoi:@core/bash",
					"zoi:@core/dbus",
					"zoi:@core/glibc",
					"zoi:@core/libdrm",
					"zoi:@core/libxkbcommon",
					"zoi:@core/systemd:libs",
					"zoi:@core/zlib",
					"zoi:@main/kmscon:terminfo",
					"zoi:@main/libtsm",
				},
				optional = {
					"zoi:@core/fontconfig:for FreeType font rendering",
					"zoi:@main/libglvnd:for accelerated video output",
					"zoi:@main/mesa:for accelerated video output (GBM and EGL drivers)",
					"zoi:@main/pango:for Pango font rendering",
				},
			},
			terminfo = {},
		},
	},
})

-- A restart would end what runs on the console.
service({
	units = {
		systemd = { "kmscon.service" },
	},
	restart = false,
})

local src = "kmscon-" .. version
local terminfo_files = { "usr/share/terminfo" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "terminfo" then
		-- As Arch Linux: the entry compiled with tic -x.
		sh.run(
			[[
			mkdir -p "$ROOT/usr/share/terminfo"
			tic -x "$SRC/scripts/terminfo/kmscon.ti" -o "$ROOT/usr/share/terminfo/"
		]],
			{ SRC = src }
		)
	else
		meson.install("build")
		files.remove(terminfo_files)
	end
	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "terminfo" then
		sh.run([[
			ls "$ROOT"/usr/share/terminfo/k/kmscon >/dev/null
			infocmp -A "$ROOT/usr/share/terminfo" kmscon | grep -q 'colors#'
		]])
		return true
	end
	-- Upstream's unit tests (Arch Linux runs none), then the staged
	-- console: its help, the backend modules built, and the units.
	meson.test("build")
	sh.run([[
		K="$ROOT/usr/bin/kmscon"
		out="$("$K" --help 2>&1 || true)"
		printf '%s\n' "$out" | grep -q -- '--font-engine'
		# The loadable backends (DRM 2D, fbdev and the GL renderer are
		# built into kmscon itself).
		for m in drm3d pango freetype unifont psf; do
			ls "$ROOT"/usr/lib/kmscon/*"$m"*.so >/dev/null ||
				{ echo "missing backend $m" >&2; exit 1; }
		done
		test -f "$ROOT/usr/lib/systemd/system/kmsconvt@.service"
		test -f "$ROOT/usr/lib/systemd/system/kmscon.service"
		test -f "$ROOT/etc/kmscon/kmscon.conf.example"
		test ! -e "$ROOT/usr/share/terminfo"
		ls "$ROOT"/usr/share/man/man1/kmscon.1* >/dev/null
	]])
	return true
end
