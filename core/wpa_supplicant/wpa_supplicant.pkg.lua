local version = ZOI.VERSION or "2.12.1"
local sha512 = "85d2dca545b725cf1b4f5a97eea911ed2285944acb22f583a4ae8e504624dd68b67f252c5ff19303dff5a6e7d10d77471c9ae3df651fdecbe00ab250fb6837f0"
-- Upstream signs releases with a DSA key (Jouni Malinen,
-- EC4AA0A991A5F2464582D52D2B6EF432EFC895FA, as listed by Arch Linux) and
-- SHA-1 signatures, which Zoi's signature policy (Sequoia's standard policy)
-- rejects. The release is pinned by the hash instead, which Alpine Linux's
-- APKBUILD lists.

metadata({
	name = "wpa_supplicant",
	repo = "core",
	version = version,
	revision = "1",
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
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/dbus",
					-- The manual pages are generated from DocBook SGML.
					"zoi:@core/gcc",
					"zoi:@core/libnl",
					"zoi:@core/make",
					"zoi:@core/openssl",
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
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- The release tarball (Arch Linux builds the signed git tag of hostap;
	-- the tarball holds its src/ and wpa_supplicant/ trees, all the patches
	-- touch).
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://w1.fi/releases/wpa_supplicant-$VER.tar.gz" \
			-o "wpa_supplicant-$VER.tar.gz"
		echo "$SHA512  wpa_supplicant-$VER.tar.gz" | sha512sum -c -
		tar -xf "wpa_supplicant-$VER.tar.gz"
		cd "wpa_supplicant-$VER"

		# Arch Linux's patches: a more permissive TLS fallback (0001, 0003),
		# no -Werror for eapol_test (0002, from Debian), unit and D-Bus
		# activation tweaks (0004-0006, from Ubuntu and Debian), extra IEs
		# only where the driver allows them (0007) and a revert fixing
		# authentication on Broadcom brcmfmac devices (0008).
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done

		# Arch Linux's build configuration, without PC/SC smartcard support:
		# pcsclite is not packaged (EAP-SIM/AKA remain, through an external
		# SIM over the control interface).
		cp "$PKGLUADIR/files/wpa_supplicant_config" wpa_supplicant/.config
		sed -i 's/^CONFIG_PCSC=y$/#CONFIG_PCSC=y/' wpa_supplicant/.config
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

		# The man pages the release ships, as Alpine Linux and Gentoo install
		# them (Arch Linux regenerates them with the SGML DocBook tools).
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
	cmd([["$ROOT/usr/bin/wpa_supplicant" -v]], opts)
	return true
end
