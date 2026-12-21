local version = ZOI.VERSION or "2.0.2"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's PKGBUILD (sha512). Upstream signs nothing.
local sha512 =
	"89cecd9d78f4de84ada97a3e33fd67b86dfd259880da15c0ecbfad0fceb8c3b0e93790f3c0bff0cc375959bdf6921b01d1f3646e27c3f961715219a349017556"

-- MyPaint's brush collection (version 2.0 of the brush set, for
-- libmypaint 1.6), as Arch Linux builds it: the brush files under
-- /usr/share/mypaint-data/2.0 and the mypaint-brushes-2.0 pkg-config file
-- GIMP finds them with. The configure script is generated from the tag's
-- autotools files, as Arch Linux does.

metadata({
	name = "mypaint-brushes",
	repo = "main",
	version = version,
	revision = "1",
	description = "Brushes used by MyPaint and other software using libmypaint",
	website = "https://github.com/mypaint/mypaint-brushes",
	git = "https://github.com/mypaint/mypaint-brushes",
	license = "CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The MyPaint contributors",
		website = "https://mypaint.app/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = { dnf = "mypaint-brushes", pacman = "mypaint-brushes", apt = "mypaint-brushes" },
	},
	tags = { "graphics", "painting", "brushes", "data" },
	sources = {
		{
			url = "https://github.com/mypaint/mypaint-brushes/archive/v"
				.. version
				.. "/mypaint-brushes-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@main/libmypaint",
		},
	},
})

local src = "mypaint-brushes-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src)
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The brush set is installed with its order file and every brush has
	-- its settings and preview; the pkg-config file points at it.
	sh.run(
		[[
		d="$ROOT/usr/share/mypaint-data/2.0/brushes"
		test -s "$d/order.conf"
		n=0
		for b in "$d"/*/*.myb; do
			test -s "${b%.myb}_prev.png"
			n=$((n + 1))
		done
		test "$n" -gt 50
		pc="$(find "$ROOT/usr" -name mypaint-brushes-2.0.pc | head -n1)"
		test -n "$pc"
		test "$(pkg-config --with-path="$(dirname "$pc")" --modversion mypaint-brushes-2.0)" = "$VER"
	]],
		{ VER = version }
	)
	return true
end
