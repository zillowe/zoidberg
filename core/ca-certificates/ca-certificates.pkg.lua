local version = ZOI.VERSION or "20240618"
local sh = REQUIRE("sh")

-- As Arch Linux's ca-certificates-utils: Fedora's update-ca-trust, which
-- extracts the trust store with p11-kit, its manual, the trust-source and
-- extracted directories with their READMEs (files/, matching Arch's
-- b2sums), the compatibility links to the TLS bundle, and a transaction
-- hook running update-ca-trust when trust sources change (hooks/, Arch's
-- pacman hook). The certificates come from nss:ca-certificates (Arch's
-- ca-certificates-mozilla). Rocky Linux's ca-certificates ships Mozilla's
-- bundle itself with its own scripts; not taken.

metadata({
	name = "ca-certificates",
	repo = "core",
	version = version,
	revision = "7",
	description = "Common CA certificates and trust management utilities",
	website = "https://src.fedoraproject.org/rpms/ca-certificates",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Fedora ca-certificates contributors",
		website = "https://src.fedoraproject.org/rpms/ca-certificates",
	},
	bins = {
		"update-ca-trust",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "update-ca-trust" },
		hints = { dnf = "ca-certificates", pacman = "ca-certificates" },
	},
	tags = { "shell", "certificates", "tls" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoc",
					"zoi:@core/coreutils",
					"zoi:@core/p11-kit",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/nss:ca-certificates",
			"zoi:@core/coreutils",
			"zoi:@core/findutils",
			"zoi:@core/p11-kit",
		},
	},
})

hooks({
	post_install = {
		[[
		/usr/bin/update-ca-trust
		]],
	},
})

function prepare()
	-- No upstream source: the files are kept beside the recipe (files/).
end

function build()
	sh.run([[a2x -v -f manpage -D . "$PKGLUADIR/files/update-ca-trust.8.txt"]])
end

function package()
	sh.run([[
		files="$PKGLUADIR/files"
		install -Dm755 "$files/update-ca-trust" "$ROOT/usr/bin/update-ca-trust"
		install -Dm644 update-ca-trust.8 "$ROOT/usr/share/man/man8/update-ca-trust.8"

		etcdir="$ROOT/etc/ca-certificates"
		ssldir="$ROOT/etc/ssl"
		usrdir="$ROOT/usr/share/ca-certificates"

		# Trust source directories.
		install -Dm644 "$files/README.etc" "$etcdir/README"
		install -Dm644 "$files/README.src" "$etcdir/trust-source/README"
		install -Dm644 "$files/README.usr" "$usrdir/trust-source/README"
		install -d "$etcdir/trust-source/anchors" "$etcdir/trust-source/blocklist" \
			"$usrdir/trust-source/anchors" "$usrdir/trust-source/blocklist"

		# Directories update-ca-trust writes.
		install -Dm644 "$files/README.etcssl" "$ssldir/README"
		install -Dm644 "$files/README.java" "$ssldir/certs/java/README"
		install -Dm644 "$files/README.extr" "$etcdir/extracted/README"

		# Relative links (as Arch Linux), so they also resolve in a system
		# root other than /: OpenSSL's /etc/ssl/cert.pem, Debian's
		# ca-certificates.crt and Fedora's ca-bundle.crt.
		ln -sr "$etcdir/extracted/tls-ca-bundle.pem" "$ssldir/cert.pem"
		ln -sr "$etcdir/extracted/tls-ca-bundle.pem" "$ssldir/certs/ca-certificates.crt"
		ln -sr "$etcdir/extracted/tls-ca-bundle.pem" "$ssldir/certs/ca-bundle.crt"
	]])

	zcp("${pkgluadir}/hooks/update-ca-trust.hook.yaml", "${pkgstore}/hooks/update-ca-trust.hook.yaml")

	-- update-ca-trust and the READMEs come from the Fedora / Arch Linux
	-- ca-certificates packaging (GPL-2.0-or-later), which ships no license
	-- file: a copy of the GPL-2.0 text (from gnu.org) is kept next to this
	-- recipe.
	zlicense("${pkgluadir}/files/LICENSE.GPL-2.0", "LICENSE")
end

function test()
	-- The staged update-ca-trust extracts every store format into a
	-- scratch directory with the build host's p11-kit (an empty trust store
	-- still yields every file), and the compatibility links point at the
	-- extracted TLS bundle.
	sh.run([[
		bash -n "$ROOT/usr/bin/update-ca-trust"
		test -f "$ROOT/usr/share/man/man8/update-ca-trust.8"
		out="$(mktemp -d "$PWD/extracted.XXXXXX")"
		"$ROOT/usr/bin/update-ca-trust" extract -o "$out"
		for f in tls-ca-bundle.pem email-ca-bundle.pem objsign-ca-bundle.pem \
			ca-bundle.trust.crt edk2-cacerts.bin java-cacerts.jks; do
			test -f "$out/$f"
		done
		test -d "$out/cadir"
		# p11-kit makes the hashed directory read-only.
		chmod -R u+w "$out"
		rm -rf "$out"
		for l in cert.pem certs/ca-certificates.crt certs/ca-bundle.crt; do
			target="$(readlink "$ROOT/etc/ssl/$l")"
			case "$target" in
				/*) echo "absolute link: /etc/ssl/$l -> $target" >&2; exit 1 ;;
			esac
			test "$(realpath -m "$ROOT/etc/ssl/$(dirname "$l")/$target")" = "$ROOT/etc/ca-certificates/extracted/tls-ca-bundle.pem"
		done
	]])
	return true
end
