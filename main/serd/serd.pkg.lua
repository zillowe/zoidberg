local version = ZOI.VERSION or "0.32.10"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"1ceb7caaa97195e829bec0436930c090698a6be8ba1b7ee0ef3f013c817dd7ae472bb9bcc271e55e8b6e12d110b2d1d3d8fe20c36672d6e63c53f151173cd897"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it (the library, serdi and its manual page), with the
-- headers and pkg-config file in dev, and the API documentation (Doxygen,
-- sphinxygen and Sphinx) and HTML manual page (mandoc) in docs (Arch's
-- serd-docs).

metadata({
	name = "serd",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Lightweight C library for reading and writing RDF in Turtle and NTriples",
	website = "https://drobilla.net/software/serd.html",
	git = "https://gitlab.com/drobilla/serd",
	license = "ISC AND (0BSD OR ISC) AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "David Robillard",
		website = "https://drobilla.net/",
	},
	-- main: libserd-0.so.0, serdi and its manual page
	-- dev: the headers, libserd-0.so and pkg-config file
	-- docs: the API documentation and HTML manual page
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "serdi" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libserd-0.so" },
		dev = {},
		docs = {},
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
			libs = { "libserd-0.so.0" },
			commands = { "serdi" },
			hints = { dnf = "serd", pacman = "serd", apt = "libserd-0-0" },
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
			url = "https://download.drobilla.net/serd-" .. version .. ".tar.xz",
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
					"zoi:@core/pkgconf",
					-- the documentation
					"zoi:@core/doxygen",
					"zoi:@core/mandoc",
					"zoi:@core/python/sphinx",
					"zoi:@main/python/sphinxygen",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/serd",
				},
			},
			docs = {},
		},
	},
})

local src = "serd-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=enabled",
			"-Dhtml=enabled",
			"-Dsinglehtml=enabled",
			"-Dman_html=enabled",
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
		files.remove({ "usr/include", "usr/lib/libserd-0.so", "usr/lib/pkgconfig", "usr/share/doc" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libserd-0.so", "usr/lib/pkgconfig" })
	elseif sub == "docs" then
		-- As Arch Linux: without the version suffix.
		files.keep({ "usr/share/doc" })
		sh.run([[mv "$ROOT/usr/share/doc/serd-0" "$ROOT/usr/share/doc/serd"]])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()), then serdi on a
		-- small Turtle document.
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libserd-0.so.0"
			printf '<http://a> <http://b> "c" .\n' > t.ttl
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/serdi" -o ntriples t.ttl | grep -q '<http://b>'
			rm t.ttl
		]],
		dev = [[
			test -f "$ROOT/usr/include/serd-0/serd/serd.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion serd-0)" = "$VER"
		]],
		docs = [[
			find "$ROOT/usr/share/doc/serd" -name index.html | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
