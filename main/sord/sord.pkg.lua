local version = ZOI.VERSION or "0.16.22"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"3821500f810e3b1cdbd763db419445c931d8b61de571f475646f11a5740c521c93c47ecab2e81a580a0d94bf432faa0de78fe3be1138c87bf9baca8fe23bb0cd"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it (the library, the C++ wrapper header, sordi and
-- sord_validate with their manual pages), with the headers and pkg-config
-- file in dev. Not built: the API documentation (Arch's sord-docs), which
-- needs Sphinx, not packaged.

metadata({
	name = "sord",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight C library for storing RDF data in memory",
	website = "https://drobilla.net/software/sord.html",
	git = "https://gitlab.com/drobilla/sord",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	-- main: libsord-0.so.0, sordi and sord_validate
	-- dev: the headers, libsord-0.so and pkg-config file
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "sord_validate", "sordi" },
		dev = {},
	},
	sub_provides = {
		main = { "libsord-0.so" },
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
			libs = { "libsord-0.so.0" },
			commands = { "sordi" },
			hints = { dnf = "sord", pacman = "sord", apt = "libsord-0-0" },
		},
	},
	tags = {
		"c",
		"library",
		"rdf",
		"lv2",
	},
	sources = {
		{
			url = "https://download.drobilla.net/sord-" .. version .. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@main/serd:dev",
					"zoi:@main/zix:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/pcre2",
					"zoi:@main/serd",
					"zoi:@main/zix",
				},
			},
			dev = {
				required = {
					"zoi:@main/serd:dev",
					"zoi:@main/sord",
					"zoi:@main/zix:dev",
				},
			},
		},
	},
})

local src = "sord-" .. version
local dev_files = { "usr/include", "usr/lib/libsord-0.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dbindings_cpp=enabled",
			"-Ddocs=disabled",
			"-Dman=enabled",
			"-Dtools=enabled",
			"-Dtests=enabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSES/ISC.txt")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then sordi on a
		-- small Turtle document.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libsord-0.so.0"
			printf '<http://a> <http://b> "c" .\n' > t.ttl
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/sordi" t.ttl | grep -q '<http://b>'
			rm t.ttl
		]],
		dev = [[
			test -f "$ROOT/usr/include/sord-0/sord/sord.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sord-0)" = "$VER"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
