-- distro-check ships in Zoi's source tree (scripts/distro-check) and is
-- released with it, so it takes Zoi's version and release tarball.
local version = ZOI.VERSION or "1.35.9"
local sha512 = "0565b76345dd23db04eefa4146429d0b23ca19703ad8c46b0b9cb4d971f78cee31686230b11b3d290581784f7bf4c5b26ec76539eca0a8d906596abcb9ad17bd"
-- The signed list of every release file's SHA-512: SHA512SUMS (signed
-- SHA512SUMS.asc and SHA512SUMS.sig.pq) since 1.35.7, checksums.txt before.
local function sums_file(v)
	local major, minor, patch = string.match(v, "^(%d+)%.(%d+)%.(%d+)")
	major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
	if not major then
		return "SHA512SUMS"
	end
	if major ~= 1 then
		return major > 1 and "SHA512SUMS" or "checksums.txt"
	end
	if minor ~= 35 then
		return minor > 35 and "SHA512SUMS" or "checksums.txt"
	end
	return patch >= 7 and "SHA512SUMS" or "checksums.txt"
end
local sums = sums_file(version)
-- Its hash: it lists every asset's SHA-512 (the tarball's above among them)
-- and is the file releases sign (since 1.35.2).
local sums_sha512 = "2c3f57d3c1999ee6153f88825638beb2a49d02379d14a570e121e3f1858899f31e0888bfda990c6993df3a814356427d4674c6801da4402081986866f3e9ed35"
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
			url = release .. "/" .. sums,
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
		grep -E "^[0-9a-f]{128}  (\./)?zoi-$VER\.tar\.gz$" "$SUMS" \
			| sed "s|  \./|  |" | sha512sum --check -
		tar -xf "zoi-$VER.tar.gz" "zoi-$VER/LICENSE" "zoi-$VER/scripts/distro-check"
	]],
		{ check = true, env = { VER = version, SUMS = sums } }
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
