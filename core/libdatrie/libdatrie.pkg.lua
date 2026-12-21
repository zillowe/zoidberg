local version = ZOI.VERSION or "0.2.14"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- libdatrie releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 =
	"c5df387a1c9b5fae65eff69102651f4f054d873194d97faa8e329282353156fa4fb41a1ea771b24ade3f0ad2a548d85d7950a4aa6ed4e5c356bc504720e792d1"

-- As Arch Linux builds it, with the Doxygen API documentation (doxygen is
-- packaged now) and upstream's tests.
metadata({
	name = "libdatrie",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Implementation of double-array structure for representing trie",
	website = "https://linux.thai.net/projects/libdatrie",
	git = "https://github.com/tlwg/libdatrie",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Theppitak Karoonboonyanan",
		website = "https://github.com/tlwg",
	},
	bins = { "trietool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libdatrie.so.1" },
		hints = { dnf = "libdatrie", pacman = "libdatrie" },
	},
	provides = { "libdatrie.so" },
	tags = { "c", "library", "trie" },
	sources = {
		{
			url = "https://github.com/tlwg/libdatrie/releases/download/v" .. version .. "/libdatrie-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- the API documentation
					"zoi:@core/doxygen",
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

local src = "libdatrie-" .. version

function build()
	-- Arch Linux's options; the documentation must build (it is skipped
	-- quietly when doxygen is missing).
	autotools.configure(src, {
		"--sysconfdir=/etc",
		"--localstatedir=/var",
		"--disable-static",
		"--enable-doxygen-doc",
	})
	autotools.make(src)
end

function package()
	autotools.install(src)
	sh.run([[
		rm -f "$ROOT"/usr/lib/*.la
		test -f "$ROOT/usr/share/doc/datrie/html/index.html"
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux runs them; then a trie made, filled
	-- and queried with the staged trietool.
	autotools.check(src)
	sh.run([[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		t="$ROOT/usr/bin/trietool"
		w="$(mktemp -d "$PWD/datrie-test.XXXXXX")"
		cd "$w"
		printf '[0x0061,0x007a]\n' > words.abm
		"$t" words add apple 1
		"$t" words add apricot 2
		"$t" words add banana 3
		test "$("$t" words query apricot)" = 2
		"$t" words query cherry 2>&1 | grep -q 'not found'

		test "$("$t" words list | wc -l)" = 3
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
