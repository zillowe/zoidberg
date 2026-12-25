local version = ZOI.VERSION or "2.6.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The samba.org release tarball, as Arch Linux downloads it; the hash is the
-- one in Arch Linux's PKGBUILD (sha512sums). samba.org signs the uncompressed tar (.tar.asc), which Zoi cannot verify
-- against the compressed download.
local sha512 =
	"b2cab89809203f2ba789c40fac82c2ce162087b34349874abc2cd5e1c0677e4013c952a011043bf142257a885a7005027ce3dae40f521832a6e7a9cfac8b7975"

-- Samba's hierarchical, pool-based memory allocator with destructors, as Arch
-- Linux builds it: no bundled libraries, the replacement library built in
-- (with core/libbsd for the BSD string functions, as Arch Linux), the
-- talloc 1 compatibility library and the Python bindings (pytalloc).
-- Split into:
--   main: libtalloc.so.2, the compat library, pytalloc and libpytalloc-util
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "talloc",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Hierarchical pool based memory allocator with destructors",
	website = "https://talloc.samba.org/",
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
		main = { "libtalloc.so" },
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
			libs = { "libtalloc.so.2" },
			hints = { dnf = "libtalloc", pacman = "talloc", apt = "libtalloc2" },
		},
	},
	tags = { "c", "library", "memory", "samba" },
	sources = {
		{
			url = "https://www.samba.org/ftp/talloc/talloc-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual page.
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libbsd:dev",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libbsd",
					"zoi:@core/libxcrypt",
				},
				optional = {
					"zoi:@core/python:for the Python bindings",
				},
			},
			dev = {
				required = {
					"zoi:@main/talloc",
				},
			},
		},
	},
})

local src = "talloc-" .. version
local dev_files = { "usr/include", "usr/lib/libtalloc.so", "usr/lib/libpytalloc-util*.so", "usr/lib/pkgconfig" }
local flags = { "--bundled-libraries=NONE", "--builtin-libraries=replace", "--enable-talloc-compat1" }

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
	zlicense(src .. "/talloc.h")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged library.
		main = [[
			make -C "$SRC" check
			test -e "$ROOT/usr/lib/libtalloc.so.2"
			readelf -d "$ROOT/usr/lib/libtalloc.so.2" | grep -q 'libbsd'
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$ROOT/usr/lib" PYTHONPATH="$site" python3 -c 'import talloc'
		]],
		-- pytalloc-util's file is named after the Python ABI.
		dev = [[
			py="$(basename "$ROOT"/usr/lib/pkgconfig/pytalloc-util*.pc .pc)"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" talloc "$py"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
