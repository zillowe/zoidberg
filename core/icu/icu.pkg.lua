-- ICU follows Arch Linux's version (not upstream's latest): Zoidberg builds
-- on Arch, so packages linking ICU (libxml2, ...) are built against Arch's
-- libicu*.so.<major>, which this package has to provide.
local version = ZOI.VERSION or "78.3"
local sh = REQUIRE("sh")
local sha512 =
	"04a49455e1489030c520a4bfd2664fa2171e7938d08f2acdbbcb1fda976639fd8b1f0704f2eec89ba59a7b6d118ceaab6ec5a096e40d9085a0895d91ce225245"
-- Release signing key (ICU Release Robot), matching Arch Linux's
-- validpgpkeys. The hash is upstream's, from the release's SHASUM512.txt,
-- whose signature by this key was checked when it was recorded.
local signing_key = "E52F07877A5805F9AF4AB0ACD46C5610D06E7001"

-- As Arch Linux builds it, with upstream's test suite. (Arch's ICU-22132
-- patch for Thunderbird is commented out in its PKGBUILD; not applied.)

metadata({
	name = "icu",
	repo = "core",
	version = version,
	-- 79.1 was published before ICU was aligned with Arch.
	epoch = 1,
	revision = "2",
	debug = { sub_package = true },
	description = "International Components for Unicode library",
	website = "https://icu.unicode.org",
	license = "Unicode-3.0 AND BSD-2-Clause AND BSD-3-Clause AND NAIST-2003",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Unicode, Inc.",
		website = "https://github.com/unicode-org/icu",
	},
	bins = {
		"derb",
		"genbrk",
		"gencfu",
		"gencnval",
		"gendict",
		"genrb",
		"icuexportdata",
		"icuinfo",
		"makeconv",
		"pkgdata",
		"uconv",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = {
			"libicudata.so.78",
			"libicui18n.so.78",
			"libicuio.so.78",
			"libicutest.so.78",
			"libicutu.so.78",
			"libicuuc.so.78",
		},
		hints = { dnf = "libicu", pacman = "icu" },
	},
	tags = { "cpp", "library", "unicode", "i18n" },
	sources = {
		{
			url = "https://github.com/unicode-org/icu/releases/download/release-" .. version .. "/icu4c-" .. version .. "-sources.tgz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
		},
	},
})

-- ICU's makefiles use $(TARGET); a TARGET in the environment (CI sets one)
-- would replace it and break the build, so every step unsets it.
local unset_target = "unset TARGET\n"

function build()
	-- Arch Linux's options.
	sh.run(unset_target .. [[
		cd icu/source
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--mandir=/usr/share/man \
			--sbindir=/usr/bin
		make -j"$(nproc)"
	]])
end

function package()
	sh.run(unset_target .. [[make -C icu/source DESTDIR="$ROOT" install]])
	zlicense("icu/LICENSE")
end

function test()
	-- Upstream's test suite (the C and C++ API tests, the data tests and
	-- the tools' tests), as Arch Linux runs it; then the staged tools:
	-- converting between encodings, transliterating, and the version
	-- icuinfo reports.
	sh.run(unset_target .. [[make -C icu/source -j"$(nproc)" check]])
	sh.run(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		B="$ROOT/usr/bin"
		"$B/icuinfo" | grep -qF "\"version\">$VER"
		test "$(printf 'caf\303\251' | "$B/uconv" -f UTF-8 -t ISO-8859-1 | od -An -tx1 | tr -d ' \n')" = 636166e9
		test "$(printf '\316\261\316\262\316\263' | "$B/uconv" -x 'Greek-Latin')" = abg
		test "$(printf 'Stra\303\237e' | "$B/uconv" -x 'Upper')" = STRASSE
	]],
		{ VER = version }
	)
	return true
end
