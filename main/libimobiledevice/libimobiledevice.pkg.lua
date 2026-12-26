local version = ZOI.VERSION or "1.4.0"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Alpine
-- Linux's APKBUILD and Fedora's sources file (sha512). Upstream signs nothing
-- (Arch Linux builds the git tag).
local sha512 =
	"b71ad9ce9c79e13e5b0e39f451770399bf71837581ab4a5e5c695f3c33511b45df79e8ad58d71bde28a97c3f032b64669e078e6d1417f3db006f4afd74c48c89"

-- Talks to iOS devices with their native protocols (gvfs-afc, KDE's
-- kio-extras, upower's battery readings, the idevice* tools), as Arch Linux
-- builds it: OpenSSL, readline, libtatsu, the Python bindings (Cython) and
-- the doxygen API reference. Split into:
--   main:   libimobiledevice-1.0.so.6, the idevice* tools and their manual
--           pages
--   dev:    the headers, .so link and pkg-config file
--   docs:   the HTML API reference
--   python: the imobiledevice Python module (optional in Arch Linux)

metadata({
	name = "libimobiledevice",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library to communicate with services on iOS devices using native protocols",
	website = "https://libimobiledevice.org/",
	git = "https://github.com/libimobiledevice/libimobiledevice",
	-- The library LGPL-2.1-or-later, the tools GPL-2.0-or-later.
	license = "LGPL-2.1-or-later AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libimobiledevice project",
		website = "https://libimobiledevice.org/",
	},
	sub_packages = { "main", "dev", "docs", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"idevice_id",
			"ideviceinfo",
			"idevicepair",
			"idevicebackup2",
			"idevicescreenshot",
			"idevicesyslog",
		},
		dev = {},
		docs = {},
		python = {},
	},
	sub_provides = {
		main = { "libimobiledevice-1.0.so" },
		dev = {},
		docs = {},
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
			libs = { "libimobiledevice-1.0.so.6" },
			commands = { "ideviceinfo" },
			hints = { dnf = "libimobiledevice", pacman = "libimobiledevice", apt = "libimobiledevice-1.0-6" },
		},
	},
	tags = { "c", "library", "apple", "ios", "cli" },
	sources = {
		{
			url = "https://github.com/libimobiledevice/libimobiledevice/releases/download/" .. version .. "/libimobiledevice-" .. version .. ".tar.bz2",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The API reference.
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/cython",
					"zoi:@core/python/setuptools",
					"zoi:@core/readline",
					"zoi:@main/libimobiledevice-glue:dev",
					"zoi:@main/libplist:dev",
					"zoi:@main/libtatsu:dev",
					"zoi:@main/libusbmuxd:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/readline",
					"zoi:@main/libimobiledevice-glue",
					"zoi:@main/libplist",
					"zoi:@main/libtatsu",
					"zoi:@main/libusbmuxd",
				},
			},
			dev = {
				required = {
					"zoi:@main/libplist:dev",
					"zoi:@main/libusbmuxd:dev",
					"zoi:@main/libimobiledevice",
				},
			},
			docs = {},
			python = {
				required = {
					"zoi:@core/python",
					"zoi:@main/libimobiledevice",
					"zoi:@main/libplist:python",
				},
			},
		},
	},
	-- The staged Python module imports plist.
	test = {
		required = {
			"zoi:@main/libplist:python",
		},
	},
})

local src = "libimobiledevice-" .. version
local dev_files = { "usr/include", "usr/lib/libimobiledevice-1.0.so", "usr/lib/pkgconfig" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--sysconfdir=/etc", "--localstatedir=/var" })
		autotools.as_needed(src)
		autotools.make(src)
		-- As Arch Linux: the doxygen API reference.
		autotools.make(src, { "docs" })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	sh.run(
		[[
		install -dm755 "$ROOT/usr/share/doc/libimobiledevice"
		cp -r "$SRC/docs/html" "$ROOT/usr/share/doc/libimobiledevice/"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
		files.remove({ "usr/lib/python*" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	elseif sub == "python" then
		files.keep({ "usr/lib/python*" })
	end

	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, then the staged tools.
		main = [[
			make -C "$SRC" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/ideviceinfo" --version | grep -F "$VER"
			readelf -d "$ROOT/usr/lib/libimobiledevice-1.0.so.6" | grep -q 'libssl'
			ls "$ROOT"/usr/share/man/man1/ideviceinfo.1* >/dev/null
		]],
		dev = [[pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libimobiledevice-1.0]],
		docs = [[test -s "$ROOT/usr/share/doc/libimobiledevice/html/index.html"]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			LD_LIBRARY_PATH="$SRC/src/.libs" PYTHONPATH="$site" python3 -c 'import imobiledevice'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
