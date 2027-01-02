local version = ZOI.VERSION or "2026.12.31"
local sha512 = "fd7281557203b77796483aa6a53a79f3559c4d30cb46bae223b9b7b0e7a1228dd04bec3d12ecc3b58df3a8cee56803de23c56ddf8a55b4a2e06264f3f8b803ac"
-- Release signing key (Chen-Yu Tsai), as listed by Arch Linux; kernel.org
-- release tarballs are signed with its signing subkey.
local signing_key = "B3F2469D78D78BD09D366F37C94035C21B4F2AEB"

metadata({
	name = "wireless-regdb",
	repo = "core",
	version = version,
	revision = "1",
	description = "Central Regulatory Domain Database",
	website = "https://wireless.wiki.kernel.org/en/developers/regulatory/wireless-regdb",
	-- The LICENSE file is the ISC license (Arch lists a custom license).
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The wireless-regdb contributors",
		website = "https://git.kernel.org/pub/scm/linux/kernel/git/wens/wireless-regdb.git",
	},
	-- Arch Linux's replaces/provides/conflicts on crda are left out: crda
	-- (obsolete since the kernel reads regulatory.db itself) is not packaged.
	bins = { "set-wireless-regdom" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "set-wireless-regdom" },
		hints = { pacman = "wireless-regdb" },
	},
	backup = {
		"${usrroot}/etc/conf.d/wireless-regdom",
	},
	tags = { "data", "wireless", "regulatory" },
	sources = {
		-- The release tarball (Arch Linux builds the signed git tag; the
		-- tarball holds the same tree, with the signed regulatory.db).
		-- kernel.org signs the uncompressed tar.
		{
			url = {
				"https://cdn.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.xz",
				"https://www.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.xz",
				"https://mirrors.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.xz",
			},
			sha512 = sha512,
			sig = {
				"https://cdn.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.sign",
				"https://www.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.sign",
				"https://mirrors.kernel.org/pub/software/network/wireless-regdb/wireless-regdb-" .. version .. ".tar.sign",
			},
			sig_decompressed = true,
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gzip",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/iw",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function package()
	-- As Arch Linux's PKGBUILD: the kernel loads regulatory.db (and checks
	-- regulatory.db.p7s) from /usr/lib/firmware; udev sets the configured
	-- regulatory domain when cfg80211 loads.
	cmd(
		[[
		files="$PKGLUADIR/files"
		install -Dm644 "$files/wireless-regdom" -t "$ROOT/etc/conf.d"
		install -Dm644 "$files/85-regulatory.rules" -t "$ROOT/usr/lib/udev/rules.d"
		install -Dm755 "$files/set-wireless-regdom" -t "$ROOT/usr/bin"

		cd "wireless-regdb-$VER"
		make install DESTDIR="$ROOT" MANDIR=usr/share/man FIRMWARE_PATH=usr/lib/firmware

		# Every country in the database, commented out, to pick one from.
		for dom in $(grep ^country db.txt | cut -d' ' -f2 | sed 's|:||g'); do
			echo "#WIRELESS_REGDOM=\"${dom}\"" >> "$ROOT/etc/conf.d/wireless-regdom.tmp"
		done
		sort -u "$ROOT/etc/conf.d/wireless-regdom.tmp" >> "$ROOT/etc/conf.d/wireless-regdom"
		rm "$ROOT/etc/conf.d/wireless-regdom.tmp"
	]],
		opts
	)

	zlicense("wireless-regdb-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -s "$ROOT/usr/lib/firmware/regulatory.db"
		test -s "$ROOT/usr/lib/firmware/regulatory.db.p7s"
		grep -q '^#WIRELESS_REGDOM="US"$' "$ROOT/etc/conf.d/wireless-regdom"
	]],
		opts
	)
	return true
end
