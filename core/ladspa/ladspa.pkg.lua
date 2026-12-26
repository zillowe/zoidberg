local version = ZOI.VERSION or "1.17"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature.
local sha512 =
	"c096e70d245c50ffad379f2c9aab2735c205dfe7c27b5710cad6e43b39f8accc7b8bd2cd7ebbea2c399ad76018b3d4c701ed271de552d098b12ab218a58f0497"

-- The LADSPA SDK, as Arch Linux builds it: upstream's Makefile with Arch
-- Linux's patches (patches/, matching its sha512sums: the plugin scanner's
-- memory leak, plugin underlinking, the distribution's LDFLAGS), the
-- example plugins and the analyseplugin, applyplugin and listplugins tools.
-- Split:
--   main: the example plugins in /usr/lib/ladspa and the tools
--   dev:  ladspa.h
-- core/rubberband (its LADSPA plugin) and core/ffmpeg (--enable-ladspa,
-- the ladspa filter, which loads plugins at run time) build against it.

metadata({
	name = "ladspa",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Linux Audio Developer's Simple Plugin API (LADSPA) SDK",
	website = "https://www.ladspa.org/",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Furse",
		website = "https://www.ladspa.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "analyseplugin", "applyplugin", "listplugins" },
		dev = {},
	},
	sub_provides = {
		main = {},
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
			commands = { "listplugins", "analyseplugin" },
			hints = { dnf = "ladspa", pacman = "ladspa", apt = "ladspa-sdk" },
		},
	},
	tags = { "c", "audio", "plugin", "headers" },
	sources = {
		{
			url = "https://www.ladspa.org/download/ladspa_sdk_" .. version .. ".tgz",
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
					"zoi:@core/libsndfile:dev",
					"zoi:@core/make",
					"zoi:@core/patch",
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
					"zoi:@core/libsndfile",
				},
			},
		},
	},
})

local src = "ladspa_sdk_" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			for p in fix-memleak-in-plugin-scanning plugin_underlinking distribution-flags; do
				patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/ladspa-1.17-$p.patch"
			done
		]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		-- Zoi's source bundle leaves out the tarball's empty directories.
		sh.run([[mkdir -p "$SRC/bin" "$SRC/plugins"; make -C "$SRC/src" -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole (Arch Linux's install directories), then each
	-- sub-package keeps its files.
	sh.run(
		[[
		make -C "$SRC/src" INSTALL_PLUGINS_DIR="$ROOT/usr/lib/ladspa/" \
			INSTALL_INCLUDE_DIR="$ROOT/usr/include/" INSTALL_BINARY_DIR="$ROOT/usr/bin/" install
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.keep({ "usr/lib/ladspa", "usr/bin" })
	elseif sub == "dev" then
		files.keep({ "usr/include" })
	end

	zlicense(src .. "/doc/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools find and describe the staged example plugins.
		main = [[
			export LADSPA_PATH="$ROOT/usr/lib/ladspa"
			"$ROOT/usr/bin/listplugins" | grep -q 'amp.so'
			"$ROOT/usr/bin/analyseplugin" "$ROOT/usr/lib/ladspa/amp.so" | grep -qi 'amplifier'
		]],
		dev = [[
			grep -q 'LADSPA_Descriptor' "$ROOT/usr/include/ladspa.h"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub])
	end
	return true
end
