local version = ZOI.VERSION or "1.7.6"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The ASF's release tarball; the hash matches Fedora's sources file
-- (sha512), and the tarball is checked against its signature with the key
-- of Graham Leggett, who signed this release (listed by Arch Linux).
local sha512 = "629b60680d1244641828019db903a1b199e8a19c8f27a5132b93faacb381ce561f88463345ab019258f1f1e8cfdf8aa986ac815153a8e7e04a22b3932f9fedd2"
local signing_keys = { "CBA1525BAA7A47BE28FF23DDD3B13FCA2CE60BED" }

-- The Apache Portable Runtime, as Arch Linux builds it: libapr-1 with
-- non-portable atomics and /dev/urandom, apr-1-config, the build files
-- other APR users (apr-util, httpd, apxs) need, and Arch Linux's patches
-- (apr-config without build paths, the pkg-config file and find_apr.m4
-- fixed and shipped, no extra libraries in the link line, the
-- distribution's build flags kept). Built with --as-needed linking.
-- Upstream's tests (make check) run in test() as Arch Linux runs them.
--   main: the library
--   dev:  headers, apr-1-config, .so link, pkg-config file, build files

metadata({
	name = "apr",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The Apache Portable Runtime",
	website = "https://apr.apache.org/",
	git = "https://github.com/apache/apr",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Apache Software Foundation",
		website = "https://apr.apache.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = { "apr-1-config" },
	},
	sub_provides = {
		main = { "libapr-1.so" },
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
			libs = { "libapr-1.so.0" },
			hints = { dnf = "apr", pacman = "apr", apt = "libapr1t64" },
		},
	},
	tags = { "c", "library", "apache", "portability" },
	sources = {
		{
			url = {
				"https://archive.apache.org/dist/apr/apr-" .. version .. ".tar.bz2",
				"https://downloads.apache.org/apr/apr-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
		{ path = "patches/fix_apr-config.patch" },
		{ path = "patches/fix-apr.pc.patch" },
		{ path = "patches/ship_find_apr.m4.patch" },
		{ path = "patches/omit_extra_libs.patch" },
		{ path = "patches/dont_override_external_buildflags.patch" },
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
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/util-linux",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/util-linux:libs",
				},
			},
			dev = {
				required = {
					"zoi:@main/apr",
				},
			},
		},
	},
})

local src = "apr-" .. version
local dev_files = {
	"usr/bin/apr-1-config",
	"usr/include",
	"usr/lib/libapr-1.so",
	"usr/lib/pkgconfig",
	"usr/lib/apr.exp",
	"usr/share/apr-1",
}

function prepare()
	once.run("prepared", function()
		sh.run([[
			cd "$SRC"
			for p in fix_apr-config fix-apr.pc ship_find_apr.m4 omit_extra_libs \
				dont_override_external_buildflags; do
				patch -Np1 -i "../$p.patch"
			done
			sed -i '/Libtool was configured on host/d' configure build/libtool.m4
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--includedir=/usr/include/apr-1",
			"--with-installbuilddir=/usr/share/apr-1/build",
			"--enable-nonportable-atomics",
			"--with-devrandom=/dev/urandom",
			"--disable-static",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT/usr/lib" -maxdepth 1 -name '*.la' -delete]])
	if sub == "main" then
		files.remove(dev_files)
	else
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (serially, as Arch Linux), then the staged
		-- library.
		main = [[
			make -C "$SRC" -j1 check
			test -e "$ROOT/usr/lib/libapr-1.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/apr-1/apr.h"
			"$ROOT/usr/bin/apr-1-config" --version | grep -qF "$VER"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion apr-1)" = "$VER"
			test -f "$ROOT/usr/share/apr-1/build/apr_rules.mk"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
