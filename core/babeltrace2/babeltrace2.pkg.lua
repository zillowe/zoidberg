local version = ZOI.VERSION or "2.1.2"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- EfficiOS' release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's sha512sums (SHA512), and the release is checked against
-- its signature, made with Jérémie Galarneau's key (Fedora's copy, which
-- Fedora refreshed from the keyservers for its SHA-256/SHA-512
-- self-signatures; it expires on 2027-06-05 unless he extends it).
local sha512 =
	"5e6b1c5c91478f5323007a6e61dff88c53062f89e58c069803ccd12ed19bb2372d6d869ee3cf51d6138b9edcebff7c09e6898c0079867aa6372a49723fa6fbbb"
local signing_keys = {
	"7F49314A26E0DE78427680E05F1B2A0789F12B11", -- Jérémie Galarneau
}

-- Babeltrace 2, the trace conversion library and babeltrace2 command
-- (CTF, LTTng and text sources and sinks), with libbabeltrace2-ctf-writer,
-- which perf (@core/linux-tools) links for `perf data convert --to-ctf`
-- (since Linux 7.3; earlier perf used Babeltrace 1's writer). Built as Arch
-- Linux builds babeltrace2 (debug-info support through elfutils, the
-- Python bindings and Python plugin support), at the release Fedora and
-- Alpine Linux ship (Arch Linux is still at 2.0.6), with Fedora's patch
-- for SWIG 4.5 (patches/; it touches only the bindings' sources, so the
-- shipped configure is used). Linked without --as-needed, as Alpine Linux
-- does: the plugins rely on initialisation functions --as-needed drops.
-- Upstream's test suite (make check) runs in test(), as Arch Linux's and
-- Fedora's check() run it.
--   main:   babeltrace2, the libraries, the plugins and the man pages
--   dev:    the headers, .so links and pkg-config files
--   python: the bt2 Python bindings

metadata({
	name = "babeltrace2",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Trace manipulation toolkit and Common Trace Format (CTF) library",
	website = "https://babeltrace.org/",
	git = "https://github.com/efficios/babeltrace",
	license = "MIT AND GPL-2.0-only AND LGPL-2.1-only AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "EfficiOS and the Babeltrace contributors",
		website = "https://www.efficios.com/",
	},
	sub_packages = { "main", "dev", "python" },
	main_subs = { "main" },
	sub_bins = {
		main = { "babeltrace2" },
		dev = {},
		python = {},
	},
	sub_provides = {
		main = { "libbabeltrace2.so", "libbabeltrace2-ctf-writer.so" },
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
			commands = { "babeltrace2" },
			libs = { "libbabeltrace2.so.0", "libbabeltrace2-ctf-writer.so.0" },
			hints = { dnf = "babeltrace2", pacman = "babeltrace2", apt = "babeltrace2" },
		},
	},
	tags = { "c", "library", "cli", "tracing", "ctf", "lttng" },
	sources = {
		{
			url = "https://www.efficios.com/files/babeltrace/babeltrace2-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bison",
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/setuptools",
					"zoi:@core/swig",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/grep",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/elfutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					-- the Python plugin provider
					"zoi:@core/python",
				},
			},
			dev = {
				required = {
					"zoi:@core/babeltrace2",
					"zoi:@core/glib2:devel",
				},
			},
			python = {
				required = {
					"zoi:@core/babeltrace2",
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "babeltrace2-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libbabeltrace2.so",
	"usr/lib/libbabeltrace2-ctf-writer.so",
	"usr/lib/pkgconfig",
}
local python_files = { "usr/lib/python3*" }
-- The license texts: the summary, then the ones it names.
local licenses = { "MIT", "GPL-2.0-only", "LGPL-2.1-only", "BSD-2-Clause" }

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-fix-build-with-swig-4.5.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export LDFLAGS="${LDFLAGS:-} -Wl,--no-as-needed"
			./configure --prefix=/usr --disable-static --disable-Werror \
				--enable-debug-info --enable-python-bindings --enable-python-plugins
		]],
			{ SRC = src }
		)
		autotools.make(src, {})
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -rf "$ROOT/usr/share/doc"
	]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(python_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "python" then
		files.keep(python_files)
	end

	zlicense(src .. "/LICENSE")
	for _, l in ipairs(licenses) do
		zlicense(src .. "/LICENSES/" .. l .. ".txt")
	end
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests; then the staged babeltrace2 lists its plugins
		-- (the CTF ones among them) and the CTF writer library is there.
		main = [[
			make -C "$SRC" -j"$(nproc)" check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libbabeltrace2-ctf-writer.so.0"
			"$ROOT/usr/bin/babeltrace2" --version | grep -qF "$VER"
			"$ROOT/usr/bin/babeltrace2" --plugin-path="$ROOT/usr/lib/babeltrace2/plugins" \
				--omit-system-plugin-path list-plugins | grep -q 'ctf'
			ls "$ROOT"/usr/share/man/man1/babeltrace2.1* >/dev/null
			test ! -e "$ROOT/usr/include"
		]],
		dev = [[
			test -f "$ROOT/usr/include/babeltrace2/babeltrace.h"
			test -f "$ROOT/usr/include/babeltrace2-ctf-writer/writer.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion babeltrace2)" = "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion babeltrace2-ctf-writer)" = "$VER"
		]],
		python = [[
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			test -d "$site/bt2"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
