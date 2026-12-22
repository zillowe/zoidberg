local version = ZOI.VERSION or "2.12.2"
local sha512 = "8ec95f7cd215ab310d569fb2dc63fb822d93d24cf93dd34c829b620b313c6912f82b33228d6d377beb47e63d430b0314e220febb47b1400ec90bbe89742dd8c1"
-- Upstream signs releases with a DSA key (Jouni Malinen,
-- EC4AA0A991A5F2464582D52D2B6EF432EFC895FA, as listed by Arch Linux) and
-- SHA-1 signatures, which Zoi's signature policy (Sequoia's standard policy)
-- rejects. The release is pinned by the hash instead, of a download whose
-- signature gpg verified with that key (Alpine was still on 2.12.1).

metadata({
	name = "wpa_supplicant",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "A utility providing key negotiation for WPA wireless networks",
	website = "https://w1.fi/wpa_supplicant/",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jouni Malinen and the hostap contributors",
		website = "https://w1.fi/",
	},
	bins = { "wpa_supplicant", "wpa_cli", "wpa_passphrase", "eapol_test" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "wpa_supplicant" },
		hints = { dnf = "wpa_supplicant", pacman = "wpa_supplicant" },
	},
	tags = { "c", "daemon", "wireless", "networking" },
	sources = {
		{
			url = "https://w1.fi/releases/wpa_supplicant-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/dbus",
					-- The manual pages are generated from DocBook SGML
					-- (docbook2man, the DocBook DTD and sgmlspl).
					"zoi:@core/docbook-sgml",
					"zoi:@core/docbook-utils",
					"zoi:@core/gcc",
					"zoi:@core/libnl",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pcsclite",
					"zoi:@core/perl/sgmls",
					"zoi:@core/pkgconf",
					"zoi:@core/readline",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/glibc",
			"zoi:@core/libnl",
			"zoi:@core/openssl",
			"zoi:@core/pcsclite",
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag of hostap;
	-- the tarball holds its src/ and wpa_supplicant/ trees, all the patches
	-- touch).
	cmd(
		[[
		cd "wpa_supplicant-$VER"

		# Arch Linux's patches: a more permissive TLS fallback (0001, 0003),
		# no -Werror for eapol_test (0002, from Debian), unit and D-Bus
		# activation tweaks (0004-0006, from Ubuntu and Debian), extra IEs
		# only where the driver allows them (0007) and a revert fixing
		# authentication on Broadcom brcmfmac devices (0008).
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done

		# Arch Linux's build configuration, with PC/SC smartcard support
		# (EAP-SIM/AKA through a SIM card reader).
		cp "$PKGLUADIR/files/wpa_supplicant_config" wpa_supplicant/.config
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "wpa_supplicant-$VER/wpa_supplicant"
		make BINDIR=/usr/bin LIBDIR=/usr/lib
		make BINDIR=/usr/bin LIBDIR=/usr/lib eapol_test
		# The manual pages, regenerated from the DocBook SGML sources as
		# Arch Linux does (docbook2man writes over the release's copies).
		# No central SGML catalog is registered (see sgml-common): jw,
		# behind docbook2man, uses every catalog under /usr/share/sgml.
		make -C doc/docbook man
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "wpa_supplicant-$VER/wpa_supplicant"
		make BINDIR=/usr/bin LIBDIR=/usr/lib DESTDIR="$ROOT" install

		install -Dm755 eapol_test "$ROOT/usr/bin/eapol_test"

		install -dm755 "$ROOT/etc/wpa_supplicant"
		install -Dm644 wpa_supplicant.conf -t "$ROOT/usr/share/doc/wpa_supplicant"

		install -Dm644 dbus/fi.w1.wpa_supplicant1.service \
			-t "$ROOT/usr/share/dbus-1/system-services"
		install -Dm644 dbus/dbus-wpa_supplicant.conf \
			"$ROOT/usr/share/dbus-1/system.d/wpa_supplicant.conf"

		# The manual pages made in build().
		install -Dm644 doc/docbook/*.5 -t "$ROOT/usr/share/man/man5"
		install -Dm644 doc/docbook/*.8 -t "$ROOT/usr/share/man/man8"
		# wpa_priv and wpa_gui are not built.
		rm "$ROOT"/usr/share/man/man8/wpa_priv.8 "$ROOT"/usr/share/man/man8/wpa_gui.8

		install -Dm644 systemd/*.service -t "$ROOT/usr/lib/systemd/system"
	]],
		opts
	)

	-- The license text is the top-level README.
	zlicense("wpa_supplicant-" .. version .. "/README")
end

function test()
	-- Associating needs a wireless device. The staged wpa_passphrase derives
	-- the WPA pre-shared key for a network (PBKDF2, checked against a value
	-- computed elsewhere); wpa_cli and eapol_test are installed.
	cmd(
		[[
		B="$ROOT/usr/bin"
		"$B/wpa_supplicant" -v | grep -qF "v$VER"
		"$B/wpa_passphrase" zoinet zoidberg123 > wpa-test.conf
		grep -qx '	psk=5a808d5282a73559c1f9578c0ba144eacb95bda8f1284efa2a32200ca908927c' wpa-test.conf
		test -x "$B/wpa_cli"
		test -x "$B/eapol_test"
		test -s "$ROOT/usr/share/man/man8/wpa_supplicant.8"
		test -s "$ROOT/usr/share/man/man5/wpa_supplicant.conf.5"
		rm -f wpa-test.conf
	]],
		opts
	)
	return true
end
