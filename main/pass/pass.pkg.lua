local version = ZOI.VERSION or "1.7.4"
-- Upstream publishes no release tarballs, only signed git tags (Arch Linux
-- builds the tag 1.7.4, signed by Jason A. Donenfeld,
-- AB9942E6D4A4CFC3412620A749FC7012A5DE03AE). The source is cgit's snapshot
-- of the tag, which has no signature of its own, so it is pinned by hash.
-- cgit regenerates snapshots and their xz compression varies, so the hash
-- is of the uncompressed tar: it equals `git archive` of the tag (whose
-- signature was checked with Sequoia when the hash was pinned) and the
-- decompressed tarball Gentoo's Manifest pins.
local sha512 = "94b16a68907b2ab14a730d8ef8b592bd7c8850aeca5f2c8b8f796ac16707dde082bedabb85f9dbf42f5b9ce6c8e7a31f7946a2f8c27dfdba5b953e84b8f217af"

metadata({
	name = "pass",
	repo = "main",
	version = version,
	revision = "2",
	description = "Stores, retrieves, generates, and synchronizes passwords securely",
	website = "https://www.passwordstore.org/",
	git = "https://git.zx2c4.com/password-store",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jason A. Donenfeld",
		website = "https://www.zx2c4.com",
	},
	bins = { "pass", "passmenu" },
	provides = { "passmenu" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "pass" },
		hints = { dnf = "pass", pacman = "pass" },
	},
	tags = { "shell", "cli", "password" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					-- gpg, for test()
					"zoi:@core/gnupg",
					"zoi:@core/make",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/gnupg",
			"zoi:@main/tree",
		},
		-- Arch's other optional dependencies (dmenu and xdotool/ydotool for
		-- passmenu, xclip, wl-clipboard, the GUI pinentry toolkits) are not
		-- in Zoidberg.
		optional = {
			"zoi:@core/git: for Git support",
			"zoi:@core/qrencode: for QR code support (pass show --qrcode)",
			"zoi:@core/vim: for redact_pass.vim",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Gentoo's distfiles mirror carries the same snapshot.
	cmd(
		[[
		file="password-store-$VER.tar.xz"
		for url in \
			"https://git.zx2c4.com/password-store/snapshot/$file" \
			"https://distfiles.gentoo.org/distfiles/6b/$file"; do
			curl -sSfL --retry 3 --retry-all-errors "$url" -o "$file" && break
			rm -f "$file"
		done
		xz -dc "$file" > "password-store-$VER.tar"
		echo "$SHA512  password-store-$VER.tar" | sha512sum -c -
		tar -xf "password-store-$VER.tar"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: every shell completion, plus passmenu and the vim
	-- plugin from contrib.
	cmd(
		[[
		cd "password-store-$VER"
		make DESTDIR="$ROOT" WITH_ALLCOMP=yes install
		install -Dm755 contrib/dmenu/passmenu -t "$ROOT/usr/bin/"
		install -Dm644 contrib/vim/redact_pass.vim -t "$ROOT/usr/share/vim/vimfiles/plugin/"
	]],
		opts
	)

	zlicense("password-store-" .. version .. "/COPYING")
end

function test()
	-- The staged pass, with a keyring and store of its own: a throwaway key
	-- (no passphrase), the store initialised for it, a secret inserted and
	-- shown again.
	cmd(
		[=[
		P="$ROOT/usr/bin/pass"
		"$P" version | grep -q "v$VER"
		w="$(mktemp -d /tmp/zoi-pass.XXXXXX)"
		export GNUPGHOME="$w/gnupg" PASSWORD_STORE_DIR="$w/store"
		mkdir -m700 "$GNUPGHOME"
		gpg --batch --pinentry-mode loopback --passphrase '' --quick-gen-key 'Zoi Test <zoi@test.invalid>' default default never 2>/dev/null
		"$P" init zoi@test.invalid >/dev/null
		echo 'zoidberg-secret' | "$P" insert -e zoi/berg >/dev/null
		test "$("$P" show zoi/berg)" = zoidberg-secret
		gpgconf --kill gpg-agent
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
