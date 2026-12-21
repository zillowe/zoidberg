local version = ZOI.VERSION or "20241231"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"0c5858f6068226afd9b3744020a3826a1236b62f90b6eff30ad17657a194017eaab9f8e090eb744902f47b997f63277b20509a27d1945c42ad9597bb734cad73"
-- Release signing key (Bruno Haible, Open Source Development), listed in
-- Arch Linux's validpgpkeys. The key expired in 2025-02, after this release
-- was signed; the signature was made while it was valid and still verifies
-- (zoi package doctor warns that the key is not valid today).

-- As Arch Linux builds it: gnulib's message catalogs, which programs built
-- with gnulib (gettext, coreutils, ...) share, and upstream's check.
local signing_key = "9001B85AF9E1B83DF1BDA942F5BE8B267C6A406D"

metadata({
	name = "gnulib-l10n",
	repo = "core",
	version = version,
	revision = "2",
	description = "The Gnulib localizations",
	website = "https://www.gnu.org/software/gnulib/",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Gnulib developers",
		website = "https://www.gnu.org/software/gnulib/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "i18n" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/gnulib/gnulib-l10n-" .. version .. ".tar.gz",
				"https://ftp.gnu.org/gnu/gnulib/gnulib-l10n-" .. version .. ".tar.gz",
				"https://mirrors.kernel.org/gnu/gnulib/gnulib-l10n-" .. version .. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gettext",
					"zoi:@core/make",
					"zoi:@core/tar",
				},
			},
		},
	},
})

local src = "gnulib-l10n-" .. version

function build()
	autotools.configure(src)
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, as Arch Linux runs it; then the staged catalogs,
	-- compiled for many languages and readable.
	autotools.check(src)
	sh.run([[
		test "$(find "$ROOT/usr/share/locale" -name gnulib.mo | wc -l)" -gt 10
		msgunfmt "$ROOT/usr/share/locale/de/LC_MESSAGES/gnulib.mo" | grep -q '^msgstr "..*"'
	]])
	return true
end
