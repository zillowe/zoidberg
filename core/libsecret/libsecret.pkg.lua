local version = ZOI.VERSION or "0.21.8.2"
local sha512 = "0a2ae5d86dc635df0a126f1483d917c8fd41cc0c534869ae0612291394b76fb1b2ab6ba27d2f020e123de979338a970d6653fa574d000826b4792be4c1075150"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the git tag
-- signed by Niels De Graef, A7C626E13F9AD776776BD9CA1D8A57CF2E8D36A3, which
-- needs a checkout). The tarball is pinned by hash; the hash matches
-- Gentoo's Manifest (sha512).
local series = version:match("^(%d+%.%d+)")

metadata({
	name = "libsecret",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library for storing and retrieving passwords and other secrets",
	website = "https://gnome.pages.gitlab.gnome.org/libsecret/",
	git = "https://gitlab.gnome.org/GNOME/libsecret",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libsecret contributors",
		website = "https://gitlab.gnome.org/GNOME/libsecret",
	},
	bins = { "secret-tool" },
	provides = { "libsecret-1.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libsecret-1.so.0" },
		hints = { dnf = "libsecret", pacman = "libsecret" },
	},
	tags = { "c", "library", "secrets", "security" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					-- The manual page (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libgcrypt",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/tpm2-tss",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libgcrypt",
			"zoi:@core/tpm2-tss",
		},
		-- Arch Linux's optional org.freedesktop.secrets (a secret storage
		-- backend such as gnome-keyring or KeePassXC) is left out: Zoidberg
		-- has none yet.
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, SERIES = series } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.gnome.org/sources/libsecret/$SERIES" \
				"https://ftp.gnome.org/pub/GNOME/sources/libsecret/$SERIES"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "libsecret-$VER.tar.xz"
		echo "$SHA512  libsecret-$VER.tar.xz" | sha512sum -c -
		tar -xf "libsecret-$VER.tar.xz"
		cd "libsecret-$VER"
		# As Arch Linux: secure memory tests fail in containers.
		sed -ri '/test-(secmem|dh-length)/d' egg/meson.build
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson), with TPM2 support,
	-- except that the API reference (Arch's libsecret-docs, built with
	-- gi-docgen) is not built: Zoidberg has no gi-docgen. Nor are the GIR
	-- data and the Vala bindings (gobject-introspection and Vala are GNOME
	-- binding tools Parlex does not carry).
	cmd(
		[[
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			-D python.bytecompile=1 \
			-D gtk_doc=false \
			-D introspection=false \
			-D vapi=false \
			-D test_setup=disabled \
			-D tpm2=true \
			"libsecret-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --no-rebuild --destdir "$ROOT"
		rm -rf "$ROOT/usr/share/doc"
	]],
		opts
	)

	zlicense("libsecret-" .. version .. "/COPYING")
end

function test()
	-- secret-tool needs a running Secret Service, so only the staged files
	-- are checked.
	cmd(
		[[
		test -L "$ROOT/usr/lib/libsecret-1.so"
		test -f "$ROOT/usr/lib/libsecret-1.so.0"
		test -f "$ROOT/usr/lib/pkgconfig/libsecret-1.pc"
		test -x "$ROOT/usr/bin/secret-tool"
	]],
		opts
	)
	return true
end
