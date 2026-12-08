local version = ZOI.VERSION or "20250524"
-- As Arch Linux: the root zone's key-signing keys (KSK-2017 and KSK-2024)
-- as DNSKEY records, which Arch Linux extracts from IANA's root anchors
-- with unbound-anchor and keeps in its packaging repository. Both files in
-- files/ are Arch Linux's (trusted-key-20250524.notkey and
-- upstream-LICENSE), whose sha256 match its PKGBUILD.

metadata({
	name = "dnssec-anchors",
	repo = "core",
	version = version,
	revision = "1",
	description = "DNSSEC trust anchors for the root zone",
	website = "https://data.iana.org/root-anchors/",
	-- Arch Linux's custom:none: the records are not eligible for copyright.
	license = "LicenseRef-scancode-public-domain",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Internet Assigned Numbers Authority (IANA)",
		website = "https://www.iana.org/dnssec",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "data", "dns", "dnssec" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The trust anchors are kept next to this recipe.
end

function build()
	-- Nothing to build.
end

function package()
	cmd(
		[[
		install -Dm644 "$PKGLUADIR/files/trusted-key-$VER.notkey" "$ROOT/etc/trusted-key.key"
	]],
		opts
	)

	zlicense("${pkgluadir}/files/upstream-LICENSE", "LICENSE")
end

function test()
	cmd(
		[[
		test -f "$ROOT/etc/trusted-key.key"
		grep -q '^\. IN DNSKEY 257 3 8 ' "$ROOT/etc/trusted-key.key"
	]],
		opts
	)
	return true
end
