local version = ZOI.VERSION or "1.1.45"
-- GNOME releases are not signed. The hash matches Gentoo's Manifest.
local sha512 = "8f0608aad7250ccfe62808169d464a1641535b41a73b4fbbc1eeec9c9e785bbd8f4860d571eb567ee1e7abbd89ac3d707a5f3e3a9e836ecaf38155793ce47d78"

metadata({
	name = "libxslt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "XML stylesheet transformation library",
	website = "https://gitlab.gnome.org/GNOME/libxslt/-/wikis/home",
	git = "https://gitlab.gnome.org/GNOME/libxslt",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libxslt authors",
		website = "https://gitlab.gnome.org/GNOME/libxslt",
	},
	bins = { "xslt-config", "xsltproc" },
	sub_bins = { docs = {} },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libexslt.so.0", "libxslt.so.1" },
			hints = { dnf = "libxslt", pacman = "libxslt" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	provides = { "libxslt.so", "libexslt.so" },
	tags = { "c", "library", "cli", "xml", "xslt" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libxml2",
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	-- Upstream fixes after the release (security fixes among them), as Arch
	-- Linux applies them.
	cmd(
		[[
		series="${VER%.*}"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://download.gnome.org/sources/libxslt/$series/libxslt-$VER.tar.xz" \
			-o "libxslt-$VER.tar.xz"
		echo "$SHA512  libxslt-$VER.tar.xz" | sha512sum -c -
		tar -xf "libxslt-$VER.tar.xz"
		cd "libxslt-$VER"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	-- Without the Python bindings, which need libxml2's (@core/libxml2 is
	-- built without them).
	cmd(
		[[
		cd "libxslt-$VER"
		./configure \
			--prefix=/usr \
			--sysconfdir=/etc \
			--localstatedir=/var \
			--disable-static \
			--without-python
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make
	]],
		opts
	)
end

function package(args)
	-- The documentation is its own sub-package, as in Arch Linux.
	cmd(
		[[
		cd "libxslt-$VER"
		make DESTDIR="$ROOT" install
		if [ "$SUB" = docs ]; then
			find "$ROOT/usr" -mindepth 1 -maxdepth 1 ! -name share -exec rm -rf {} +
			find "$ROOT/usr/share" -mindepth 1 -maxdepth 1 ! -name doc ! -name gtk-doc -exec rm -rf {} +
		else
			rm -rf "$ROOT/usr/share/doc" "$ROOT/usr/share/gtk-doc"
		fi
	]],
		{ check = true, env = { VER = version, SUB = args.sub or "" } }
	)
	zlicense("libxslt-" .. version .. "/Copyright")
end

function test(args)
	if args.sub == "docs" then
		return true
	end
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/xsltproc" --version | grep -F "libxslt"
	]],
		opts
	)
	return true
end
