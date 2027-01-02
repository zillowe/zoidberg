local version = ZOI.VERSION or "2026.12.26"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The hash matches Arch Linux's PKGBUILD and Gentoo's Manifest.
local sha512 =
	"fc20331a1784fabfef92632c6e963247a26454623e56987b15eb21fd8609f3ae845ad5c9319c1d861b11ed5454def7f067661a666fa59b3c19d7a368ea0dd96c"
-- 1A4F63A13A4649B632F65EE141BC28FE99089D72: Peter Simons, the Autoconf Archive's maintainer; listed as a valid key by Arch Linux.
local signing_keys = { "1A4F63A13A4649B632F65EE141BC28FE99089D72" }

-- As Arch Linux builds it, with its test suite; as Rocky Linux, without the
-- info directory file (the info tools keep it).

metadata({
	name = "autoconf-archive",
	repo = "core",
	version = version,
	revision = "1",
	description = "A collection of freely re-usable Autoconf macros",
	website = "https://www.gnu.org/software/autoconf-archive/",
	license = "GPL-3.0-or-later WITH Autoconf-exception-3.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Autoconf Archive authors",
		website = "https://www.gnu.org/software/autoconf-archive/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "build-tool", "autoconf" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/autoconf-archive/autoconf-archive-" .. version .. ".tar.xz",
				"https://ftp.gnu.org/gnu/autoconf-archive/autoconf-archive-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/autoconf",
		},
	},
})

local src = "autoconf-archive-" .. version

function build()
	once.run("built", function()
		autotools.configure(src, {})
		autotools.make(src)
	end)
end

function package()
	autotools.install(src)
	sh.run([[rm -f "$ROOT/usr/share/info/dir"]])
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.EXCEPTION")
end

function test()
	-- Upstream's checks (as Arch Linux), and the macros are where aclocal
	-- looks.
	autotools.check(src)
	sh.run([[test -f "$ROOT/usr/share/aclocal/ax_cxx_compile_stdcxx.m4"]])
	return true
end
