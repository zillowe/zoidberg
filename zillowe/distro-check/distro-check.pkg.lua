-- distro-check ships in Zoi's source tree (scripts/distro-check) and is
-- released with it, so it takes Zoi's version and release tarball.
local version = ZOI.VERSION or "1.35.3"
local sha512 = "d949c354bda449ea27eee749227920186c4b49322cbab73ed2997f3cffb652002e940819570c8008cfbbdf7c2ff79232313a1c820ddc990965e946c326d77d7f"
-- The release's checksums.txt, which lists every asset's SHA-512 (the
-- tarball's above among them) and is the file releases sign (since 1.35.2).
local sums_sha512 = "a3f1740047c5185473a2368450e904d3eacb20424fa81974043208ad47533e04bb8f7cc2589e35d5dc2faa4f42fe71fe14e238e0289214d9e9a4eda23c864401"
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
