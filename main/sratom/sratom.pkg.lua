local version = ZOI.VERSION or "0.6.22"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums; the release is also checked against its
-- signature.
local sha512 =
	"bb3a46e88faf1596d2f10ac9d22f063e52f7c068a0712b0234168346727f179ea236280dae89e4136e97c243d0815444af1dcc6b86d70b99f5f88008481288b0"
-- David Robillard, who signs his releases (listed by Arch Linux).
local signing_keys = {
	"907D226E7E13FA337F014A083672782A9BF368F3",
}

-- As Arch Linux builds it, with the headers and pkg-config file in dev, and
-- the API documentation (Doxygen, sphinxygen and Sphinx with the LV2 theme)
-- in docs (Arch's sratom-docs).

metadata({
	name = "sratom",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for serialising LV2 atoms to and from RDF",
	website = "https://drobilla.net/software/sratom.html",
	git = "https://gitlab.com/lv2/sratom",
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
	-- main: libsratom-0.so.0
	-- dev: its headers, libsratom-0.so and pkg-config file
	-- docs: the API documentation
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libsratom-0.so" },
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
			libs = { "libsratom-0.so.0" },
			hints = { dnf = "sratom", pacman = "sratom", apt = "libsratom-0-0" },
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
			url = "https://download.drobilla.net/sratom-" .. version .. ".tar.xz",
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
					"zoi:@main/lv2",
					"zoi:@main/serd:dev",
					"zoi:@main/sord:dev",
					-- the documentation
					"zoi:@core/doxygen",
					"zoi:@core/python/sphinx",
					"zoi:@main/python/sphinx-lv2-theme",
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
					"zoi:@main/lv2",
					"zoi:@main/serd",
					"zoi:@main/sord",
				},
			},
			dev = {
				required = {
					"zoi:@main/lv2",
					"zoi:@main/serd:dev",
					"zoi:@main/sord:dev",
					"zoi:@main/sratom",
				},
			},
			docs = {},
		},
	},
})

local src = "sratom-" .. version
local dev_files = { "usr/include", "usr/lib/libsratom-0.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Ddocs=enabled",
			"-Dhtml=enabled",
			"-Dsinglehtml=enabled",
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
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		-- As Arch Linux: without the version suffix.
		files.keep({ "usr/share/doc" })
		sh.run([[mv "$ROOT/usr/share/doc/sratom-0" "$ROOT/usr/share/doc/sratom"]])
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, as Arch Linux's check().
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libsratom-0.so.0"
		]],
		dev = [[
			test -f "$ROOT/usr/include/sratom-0/sratom/sratom.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion sratom-0)" = "$VER"
		]],
		docs = [[
			find "$ROOT/usr/share/doc/sratom" -name index.html | grep -q .
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
