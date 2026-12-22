local version = ZOI.VERSION or "0.1.3"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums (and Alpine Linux's). The release is
-- signed with Alan Coopersmith's older key
-- (4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E, listed by Arch Linux), which is
-- bound only with SHA-1 self-signatures that Zoi's verifier rejects, so the
-- hash is pinned without a signature check.
local sha512 =
	"2fecc784375e69b6e8e46608618a5f5a8ad20ecd5229fd093883fe401dd6ea231d8b77c6753756fff01f3040bef2db60a042d40fc349769ef5348e5cd9ed1f28"

-- As Arch Linux: libxcvt, the X server's VESA CVT modeline generator as a
-- library (used by Xwayland, Mutter and KWin), and the cvt command.

metadata({
	name = "libxcvt",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "VESA CVT standard timing modelines generator",
	website = "https://gitlab.freedesktop.org/xorg/lib/libxcvt",
	git = "https://gitlab.freedesktop.org/xorg/lib/libxcvt",
	license = "MIT AND HPND-sell-variant",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "cvt" },
	provides = { "libxcvt.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libxcvt.so.0" },
		hints = { dnf = "libxcvt", pacman = "libxcvt", apt = "libxcvt0" },
	},
	tags = { "c", "library", "x11", "xorg", "display" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/lib/libxcvt-" .. version .. ".tar.xz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "libxcvt-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged cvt
	-- prints the standard 1920x1080 60 Hz modeline.
	sh.run(
		[[
		meson test -C build --print-errorlogs
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cvt" 1920 1080 60 | grep -q '^Modeline "1920x1080_60.00"  173.00'
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libxcvt)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
