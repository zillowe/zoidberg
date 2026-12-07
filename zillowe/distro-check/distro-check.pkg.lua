-- distro-check ships in Zoi's source tree (scripts/distro-check) and is
-- released with it, so it takes Zoi's version and release tarball.
local version = ZOI.VERSION or "1.29.44"
local sha512 = "3227cbfdb31021c82ef0f62e5d3af6ca42aef888ecc4db8d32b1ce9441a38a6005dc5590c54945c34ecd5dfad87fa8de0f8a80b8f042e3b67a0c5c6dd70b0130"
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
	local tarball = "zoi-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "$RELEASE/$TARBALL" -o "$TARBALL"
		curl -sSfL --retry 3 --retry-all-errors "$RELEASE/$TARBALL.asc" -o "$TARBALL.asc"
		echo "$SHA512  $TARBALL" | sha512sum -c -
	]],
		{ check = true, env = { RELEASE = release, TARBALL = tarball, SHA512 = sha512 } }
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad release signature on " .. tarball)
	end
	cmd(
		[[tar -xf "$TARBALL" "zoi-$VER/LICENSE" "zoi-$VER/scripts/distro-check"]],
		{ check = true, env = { TARBALL = tarball, VER = version } }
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
