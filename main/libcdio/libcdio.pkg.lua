local version = ZOI.VERSION or "2.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Gentoo's
-- Manifest. Arch Linux builds the git tag signed by Rocky Bernstein; the
-- tarball has no signature.
local sha512 =
	"fd7d397298ab8a8c8e8d2aab5e63d2a7da5b6bb39ab1a6176afe994f56967a0e0bd80b1ad3c8479063a6f49fc706269a76f14cee52e42b1ae5570764b4c7a148"

-- As Arch Linux builds it: the C++ bindings (without the C++ example
-- programs, which are not installed and do not link), the manual pages
-- (help2man), without CDDB lookups (libcddb, not packaged in Arch either)
-- or the VCD info tool, upstream's tests. main has libcdio, libcdio++,
-- libiso9660, libiso9660++, libudf and the cd-* and iso-* tools; dev the
-- headers, .so links and pkg-config files.

metadata({
	name = "libcdio",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GNU Compact Disc Input and Control library",
	website = "https://www.gnu.org/software/libcdio/",
	git = "https://github.com/libcdio/libcdio",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rocky Bernstein, Herbert Valerio Riedel and the libcdio developers",
		website = "https://www.gnu.org/software/libcdio/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "cd-drive", "cd-info", "cd-read", "iso-info", "iso-read" },
		dev = {},
	},
	sub_provides = {
		main = { "libcdio.so", "libcdio++.so", "libiso9660.so", "libiso9660++.so", "libudf.so" },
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
			libs = { "libcdio.so.21", "libiso9660.so.13" },
			hints = { dnf = "libcdio", pacman = "libcdio", apt = "libcdio19t64" },
		},
	},
	tags = {
		"c",
		"library",
		"cd",
		"iso9660",
	},
	sources = {
		{
			url = "https://github.com/libcdio/libcdio/releases/download/" .. version .. "/libcdio-" .. version .. ".tar.bz2",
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
					"zoi:@core/help2man",
					"zoi:@core/make",
					"zoi:@core/ncurses",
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
					"zoi:@core/ncurses",
				},
			},
			dev = {
				required = {
					"zoi:@main/libcdio",
				},
			},
		},
	},
})

local src = "libcdio-" .. version
local dev_files = { "usr/include", "usr/lib/lib*.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--localstatedir=/var",
			"--disable-cddb",
			"--disable-static",
			"--disable-vcd-info",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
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
		-- Upstream's tests (as Arch Linux's check()), then iso-info on an
		-- ISO 9660 image from the test data.
		main = [[
			make -C "$SRC/test" check
			test -e "$ROOT/usr/lib/libcdio.so.21"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/iso-info" --version | grep -q "$VER"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/iso-info" -i "$SRC/test/data/copying.iso" -l | grep -qi 'copying'
		]],
		dev = [[
			test -f "$ROOT/usr/include/cdio/cdio.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libcdio)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
