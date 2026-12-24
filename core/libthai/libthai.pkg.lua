local version = ZOI.VERSION or "0.1.30"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- libthai releases are not signed. The hash matches Gentoo's Manifest and
-- Alpine Linux's APKBUILD.
local sha512 =
	"c84d575b6855d54b1ea1d9878a94153ba7807cc736f7bf01327d17a6444c6fd4b18deae2ab5a2612847892c9d94ed4ceb54fbf25244aa6eb88a3605260ad328e"

-- As Arch Linux builds it, with the Doxygen API documentation (doxygen is
-- packaged now) and upstream's tests.
metadata({
	name = "libthai",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Thai language support routines",
	website = "https://linux.thai.net/projects/libthai",
	git = "https://github.com/tlwg/libthai",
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
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libthai.so.0" },
		hints = { dnf = "libthai", pacman = "libthai" },
	},
	provides = { "libthai.so" },
	tags = { "c", "library", "i18n", "thai" },
	sources = {
		{
			url = "https://github.com/tlwg/libthai/releases/download/v" .. version .. "/libthai-" .. version .. ".tar.xz",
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
					"zoi:@core/libdatrie",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libdatrie",
		},
	},
})

local src = "libthai-" .. version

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
		ls "$ROOT"/usr/share/doc/libthai/html/index.html >/dev/null
	]])
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (word breaking, character classes, Windows-874 and
	-- TIS-620 conversion), as Arch Linux runs them; then the staged
	-- dictionary.
	autotools.check(src)
	sh.run([[test -s "$ROOT/usr/share/libthai/thbrk.tri"]])
	return true
end
