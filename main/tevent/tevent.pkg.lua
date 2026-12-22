local version = ZOI.VERSION or "0.17.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The samba.org release tarball, as Arch Linux downloads it; the hash
-- matches Alpine Linux's APKBUILD (sha512). samba.org signs the uncompressed tar (.tar.asc), which Zoi cannot verify
-- against the compressed download.
local sha512 =
	"51ed2d29f1966adeaaa12a4e54a218cc908a23780aab1b25b532521b413ffe2e77aec1fec42a8672b3e718d5776e82d0e70c6ce7b1c02568344770f78db09af2"

-- Samba's event loop library built on talloc, as Arch Linux builds it: no
-- bundled libraries, the replacement library built in, the Python bindings,
-- and upstream's tests with cmocka. Split into:
--   main: libtevent.so.0 and the Python module
--   dev:  the header, .so link and pkg-config file

metadata({
	name = "tevent",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Event system based on the talloc memory management library",
	website = "https://tevent.samba.org/",
	git = "https://git.samba.org/samba.git",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Samba Team",
		website = "https://www.samba.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libtevent.so" },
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
			libs = { "libtevent.so.0" },
			hints = { dnf = "libtevent", pacman = "tevent", apt = "libtevent0t64" },
		},
	},
	tags = { "c", "library", "events", "samba" },
	sources = {
		{
			url = "https://www.samba.org/ftp/tevent/tevent-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmocka",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@main/talloc:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/talloc",
				},
				optional = {
					"zoi:@core/python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/talloc:dev",
					"zoi:@main/tevent",
				},
			},
		},
	},
})

local src = "tevent-" .. version
local dev_files = { "usr/include", "usr/lib/libtevent.so", "usr/lib/pkgconfig" }
local flags = { "--bundled-libraries=NONE", "--builtin-libraries=replace" }

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure --prefix=/usr \
				--sysconfdir=/etc/samba \
				--localstatedir=/var \
				--disable-rpath-install \
				]] .. sh.words(flags),
			{ SRC = src }
		)
		sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	-- The tarball has no licence file; the header carries the notice.
	zlicense(src .. "/tevent.h")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libtevent.so.0"
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" tevent]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
