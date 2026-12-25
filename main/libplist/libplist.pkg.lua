local version = ZOI.VERSION or "2.7.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Alpine Linux's APKBUILD and Fedora's sources file
-- (sha512). Upstream signs nothing (Arch Linux builds the git tag).
local sha512 =
	"83d0398b75ea9e610e49b4b96a7675b854c7551d4faf3e82e74c5c45cf04bbd95478cc40688f0995742e6a50601744d2a36641d0673aa7cc413f5ce2ec42f2d4"

-- Apple property list (binary, XML, JSON, OpenStep) library of the
-- libimobiledevice project, as Arch Linux builds it: libplist and libplist++,
-- the plistutil tool and the Python bindings (Cython), with a fix for
-- dictionaries with str keys (patches/0001). Split into:
--   main:   libplist-2.0.so.4, libplist++-2.0.so.4 and plistutil
--   dev:    their headers, .so links and pkg-config files
--   python: the plist Python module (optional in Arch Linux)

metadata({
	name = "libplist",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to handle Apple Property List files",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/libplist",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libimobiledevice project",
		website = "https://libimobiledevice.org/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "plistutil" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libplist-2.0.so", "libplist++-2.0.so" },
		dev = {},
		python = {},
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
			libs = { "libplist-2.0.so.4" },
			commands = { "plistutil" },
			hints = { dnf = "libplist", pacman = "libplist", apt = "libplist-2.0-4" },
		},
	},
	tags = { "c", "library", "apple", "plist" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/libplist/releases/download/" .. version .. "/libplist-" .. version .. ".tar.bz2",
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
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/cython",
					"zoi:@core/python/setuptools",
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
					"zoi:@main/libplist",
				},
			},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/libplist",
				},
			},
		},
	},
})

local src = "libplist-" .. version
local dev_files = { "usr/include", "usr/lib/libplist-2.0.so", "usr/lib/libplist++-2.0.so", "usr/lib/pkgconfig" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-cython-encode-str-dictionary-keys.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--sysconfdir=/etc", "--localstatedir=/var" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/lib/python*" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep({ "usr/lib/python*" })
	end

	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then plistutil.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			printf '<?xml version="1.0"?><plist version="1.0"><dict><key>zoi</key><true/></dict></plist>' > plist-test.xml
			"$ROOT/usr/bin/plistutil" -i plist-test.xml -o plist-test.bin -f bin
			"$ROOT/usr/bin/plistutil" -i plist-test.bin -f xml | grep -q '<key>zoi</key>'
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libplist-2.0 libplist++-2.0]],
		-- (The dictionary is kept: its items point into its memory.)
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/src/.libs" PYTHONPATH="$site" python3 -c 'import plist; d = plist.loads(plist.dumps({"a": 1})); assert d["a"] == 1'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
