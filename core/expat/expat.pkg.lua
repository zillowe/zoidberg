local version = ZOI.VERSION or "2.11.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
local tag = "R_" .. string.gsub(version, "%.", "_")
local sha512 =
	"9a820eba2d2fc966d891e60e38c832a1477e16aa2f35c2f0e9cec36b10a70cccbf6b94dd2750b74925b74210543c57acb22b344ce522b7d03bfdadeeacbcca03"
-- Release signing key (Sebastian Pipping), matching Arch Linux's validpgpkeys.
local signing_key = "3176EF7DB2367F1FCA4F306B1F9B0E909AF37285"

-- As Arch Linux builds it, with its tests, and upstream's fix for
-- CVE-2026-137992 (a denial of service through duplicate attribute
-- declarations; libexpat pull request 1537, after 2.11.0), which Rocky
-- Linux backports (patches/). Rocky's other patches are fixes 2.11.0 has.

metadata({
	name = "expat",
	repo = "core",
	version = version,
	revision = "2",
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
					"zoi:@core/ninja",
					"zoi:@core/patch",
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
local src = "expat-" .. version

function prepare()
	sh.run(
		[[
		cd "$SRC"
		patch -Np2 -i "$PKGLUADIR/patches/0001-CVE-2026-137992-attribute-list-duplicate-detection.patch"
	]],
		{ SRC = src }
	)
end

function build()
	cmake.configure(src, "build", { "-Wno-dev" })
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/AUTHORS")
	zdoc(src .. "/Changes")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then the staged xmlwf
	-- accepts a well-formed document and rejects a document that
	-- declares an attribute twice in one element.
	cmake.test("build")
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		x="$ROOT/usr/bin/xmlwf"
		"$x" -v | grep -F "$VER"
		printf '<a b="1"><c/></a>\n' > good.xml
		test -z "$("$x" good.xml)"
		printf '<a b="1" b="2"/>\n' > bad.xml
		"$x" bad.xml | grep -q 'duplicate attribute'
		rm good.xml bad.xml
	]],
		{ VER = version }
	)
	return true
end
