local version = ZOI.VERSION or "2.11.0"
local tag = "R_" .. string.gsub(version, "%.", "_")
local sha512 = "9a820eba2d2fc966d891e60e38c832a1477e16aa2f35c2f0e9cec36b10a70cccbf6b94dd2750b74925b74210543c57acb22b344ce522b7d03bfdadeeacbcca03"
-- Release signing key (Sebastian Pipping), matching Arch Linux's validpgpkeys.
local signing_key = "3176EF7DB2367F1FCA4F306B1F9B0E909AF37285"

metadata({
	name = "expat",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An XML parser library",
	website = "https://libexpat.github.io/",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Expat developers",
		website = "https://libexpat.github.io/",
	},
	bins = { "xmlwf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xmlwf" },
		hints = { dnf = "expat", pacman = "expat" },
	},
	tags = { "c", "library", "xml", "parser" },
	sources = {
		{
			url = "https://github.com/libexpat/libexpat/releases/download/" .. tag .. "/expat-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TAG = tag } }

function build()
	cmd(
		[[
		cmake \
			-B build \
			-D CMAKE_BUILD_TYPE=None \
			-D CMAKE_INSTALL_PREFIX=/usr \
			-S "expat-$VER" \
			-W no-dev
		cmake --build build --verbose -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		mkdir -p "$ROOT"
		DESTDIR="$ROOT" cmake --install build
	]],
		opts
	)

	local src = "expat-" .. version
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/Changes")
	zdoc(src .. "/README.md")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/xmlwf" -v
	]],
		{ check = true }
	)
	return true
end
