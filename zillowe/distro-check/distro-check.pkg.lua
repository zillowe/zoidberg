-- distro-check ships in Zoi's source tree (scripts/distro-check) and is
-- released with it, so it takes Zoi's version and release tarball.
local version = ZOI.VERSION or "1.35.2"
local sha512 = "c8a055e53d391e12762550c8fd410453733a7e06217f5183f9fb3203e924ba42ab35d835087dfe9eaa82c5fe075d30266b305002be5223029a33a863ec3331fb"
-- The release's checksums.txt, which lists every asset's SHA-512 (the
-- tarball's above among them) and is the file releases sign (since 1.35.2).
local sums_sha512 = "4e2a9d0091e641666ef7941d50f1719a7031772d0a56a359df88579d6f12237a0a72197d43482c2cde5c79ba4e5df21336fe8300acd30c2bdbf65051de41b0d0"
local release = "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-" .. version .. "/downloads"
-- Zillowe release signing key, as published at
-- https://zillowe.pages.dev/keys/zillowe-main.asc.
local signing_key = "B2DF6A70FAEBAF2F43D9D68B79590A44041642E9"

metadata({
	name = "distro-check",
	repo = "zillowe",
	version = version,
	revision = "1",
	description = "Checks a Linux distribution against freedesktop.org, FHS 3.0, POSIX.1-2024 and common practice",
	website = "https://zillowe.qzz.io/zds/zoi",
	git = "https://gitlab.com/zillowe/zillwen/zusty/zoi.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	bins = { "distro-check" },
	types = { "source" },
	scope = "system",
	scopes = { "system" },
	zoios = true,
	platforms = { "linux-amd64" },
	tags = { "zillowe", "linux", "distribution", "posix", "cli" },
	sources = {
		{
			url = release .. "/zoi-" .. version .. ".tar.gz",
			sha512 = sha512,
			-- Only distro-check and the license are unpacked, in prepare().
			extract = false,
		},
		{
			url = release .. "/checksums.txt",
			sha512 = sums_sha512,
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
					-- prepare() unpacks the two files it needs.
					"zoi:@core/gzip",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		-- A POSIX shell and the utilities the script itself runs; every
		-- other tool it looks for is what it checks, not what it needs.
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/glibc",
			"zoi:@core/grep",
			"zoi:@core/sed",
		},
		optional = {
			"zoi:@core/gcc:main:for the C library and header checks (cc)",
			"zoi:@core/curl:main:for the HTTPS check (--network)",
		},
	},
})

function prepare()
	-- The pinned tarball is also the one the signed checksums list.
	cmd(
		[[
		grep -E "^[0-9a-f]{128}  (\./)?zoi-$VER\.tar\.gz$" checksums.txt \
			| sed "s|  \./|  |" | sha512sum --check -
		tar -xf "zoi-$VER.tar.gz" "zoi-$VER/LICENSE" "zoi-$VER/scripts/distro-check"
	]],
		{ check = true, env = { VER = version } }
	)
end

function package()
	-- The script compiles its C helper from syscheck.c in its own
	-- directory (inside the checked root with --root), so both stay
	-- together and /usr/bin gets a small wrapper.
	local src = "zoi-" .. version .. "/scripts/distro-check/"
	zcp(src .. "distro-check.sh", "${usrroot}/usr/lib/distro-check/distro-check.sh")
	zcp(src .. "syscheck.c", "${usrroot}/usr/lib/distro-check/syscheck.c")
	zcp("${pkgluadir}/files/distro-check", "${usrroot}/usr/bin/distro-check")
	zchmod("${usrroot}/usr/lib/distro-check/distro-check.sh", "0755")
	zchmod("${usrroot}/usr/lib/distro-check/syscheck.c", "0644")
	zchmod("${usrroot}/usr/bin/distro-check", "0755")
	zlicense("zoi-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -x "$ROOT/usr/bin/distro-check"
		test -f "$ROOT/usr/lib/distro-check/syscheck.c"
		sh "$ROOT/usr/lib/distro-check/distro-check.sh" --help | grep -q "POSIX.1-2024"
	]],
		{ check = true }
	)
	return true
end
