local version = ZOI.VERSION or "0.3.0"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by Arch Linux's sha256sums, and checked
-- against its signature.
local sha256 = "6ae77cd937f9cf7d1321d35c116062c4911e8447010a6a713ac4286f7a9d5987"
-- Simon Ser, who signs libdisplay-info releases (listed by Arch Linux); the
-- committed key is keys.openpgp.org's copy, as @core/libdrm's.
local signing_keys = {
	"34FF9526CFEF0E97A340E2E40FDE7BE0E88F5E48",
}

-- As Arch Linux: the EDID and DisplayID parsing library and di-edid-decode,
-- with the PNP vendor names taken from @core/hwdata at build time.
-- Compositors (Mutter, KWin) and Mesa's Vulkan display support use it.

metadata({
	name = "libdisplay-info",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "EDID and DisplayID library",
	website = "https://gitlab.freedesktop.org/emersion/libdisplay-info",
	git = "https://gitlab.freedesktop.org/emersion/libdisplay-info",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Simon Ser and the libdisplay-info contributors",
		website = "https://gitlab.freedesktop.org/emersion/libdisplay-info",
	},
	bins = { "di-edid-decode" },
	provides = { "libdisplay-info.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "libdisplay-info", pacman = "libdisplay-info" },
	},
	tags = { "c", "library", "edid", "display", "graphics" },
	sources = {
		{
			url = "https://gitlab.freedesktop.org/emersion/libdisplay-info/-/releases/"
				.. version
				.. "/downloads/libdisplay-info-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
			sig = ".sig",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/hwdata",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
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

local src = "libdisplay-info-" .. version

function build()
	meson.setup(src, "build", {})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (as Arch Linux's check()), then the staged
	-- di-edid-decode reads one of upstream's EDID samples.
	sh.run(
		[[
		meson test -C build --no-rebuild --print-errorlogs
		edid="$(find "$SRC/test" -name '*.edid' | sort | head -1)"
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/di-edid-decode" < "$edid" | grep -q 'Base EDID'
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libdisplay-info)" = "$VER"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
