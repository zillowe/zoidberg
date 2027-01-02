local version = ZOI.VERSION or "0.8.9.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by hash: the sources are those of the
-- release's git tag, which Arch Linux and Fedora build. Upstream publishes no
-- signature.
local sha512 =
	"880e10154fd367ee24ace53ca7e32a5c1fee7dfff1f934e6499944c12779427da63e2f55f8d6ce25db0a42a5b4424053bf64305b31dbfc4ef6a8909924d655fd"

-- As Arch Linux builds it: its patch (patches/, matching its sha256sums)
-- that drops -ffast-math, which otherwise leaks into programs loading the
-- library, then regenerated autotools; shared only.
-- core/ffmpeg links it (--enable-libmodplug).

metadata({
	name = "libmodplug",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "MOD, S3M, XM and IT music module decoding library",
	website = "https://modplug-xmms.sourceforge.net/",
	git = "https://github.com/Konstanty/libmodplug",
	license = "LicenseRef-PublicDomain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Olivier Lapicque, Kenton Varda and the ModPlug-XMMS project",
		website = "https://modplug-xmms.sourceforge.net/",
	},
	-- main: libmodplug.so.1
	-- dev: the headers, libmodplug.so and the pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libmodplug.so" },
		dev = {},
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
			libs = { "libmodplug.so.1" },
			hints = { dnf = "libmodplug", pacman = "libmodplug", apt = "libmodplug1" },
		},
	},
	tags = { "c++", "library", "audio", "music", "tracker" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/modplug-xmms/libmodplug-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/libmodplug/libmodplug-" .. version .. ".tar.gz/sha512/" .. sha512 .. "/libmodplug-" .. version .. ".tar.gz",
			},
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
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/libmodplug",
				},
			},
		},
	},
})

local src = "libmodplug-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/no-fast-math.patch"
			cd "$SRC" && autoreconf -vfi
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libmodplug.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libmodplug.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged library: its soname, its API, and no -ffast-math
		-- start-up code (crtfastmath) linked in.
		main = [[
			readelf -d "$ROOT/usr/lib/libmodplug.so.1" | grep -q 'SONAME.*libmodplug.so.1'
			readelf -Ws --dyn-syms "$ROOT/usr/lib/libmodplug.so.1" | grep -q ' ModPlug_Load$'
			! readelf -Ws "$ROOT/usr/lib/libmodplug.so.1" | grep -q 'set_fast_math'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libmodplug/modplug.h"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmodplug
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
