local version = ZOI.VERSION or "0.52.25"
local sha512 = "5507cf32d35976a084d083cfb0563d0767a80ee280e222c029de6c64248e435aef170df2481999cece2dd1f727d9b353814d298219e0f6fb6c8fac20176fa97a"
-- Upstream publishes no release tarball (releases.pagure.org no longer
-- serves them) nor signatures: this is GitHub's archive of the
-- r<major>-<minor>-<patch> tag in the maintainer's repository, as Gentoo
-- builds it. The hash matches Gentoo's Manifest (sha512).
-- Upstream tags releases as r0-52-25.
local tag = "r" .. string.gsub(version, "%.", "-")

-- Arch Linux's libnewt; the name follows upstream (and Gentoo, Fedora and
-- Alpine Linux).
metadata({
	name = "newt",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Not Erik's Windowing Toolkit - text mode windowing with slang",
	website = "https://pagure.io/newt",
	git = "https://github.com/mlichvar/newt",
	-- COPYING is the GNU Library General Public License, version 2 (Arch
	-- Linux lists GPL-2.0-only; Gentoo and Fedora the LGPL).
	license = "LGPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Red Hat, Inc. and the newt contributors",
		website = "https://github.com/mlichvar/newt",
	},
	bins = { "whiptail" },
	provides = { "libnewt.so", "libnewt" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libnewt.so.0.52" },
		hints = { dnf = "newt", pacman = "libnewt" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "tui", "slang" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					-- msgfmt and xgettext, for the translations.
					"zoi:@core/gettext",
					"zoi:@core/gpm",
					"zoi:@core/make",
					"zoi:@core/popt",
					"zoi:@core/slang",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/gpm",
			"zoi:@core/popt",
			"zoi:@core/slang",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, TAG = tag, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/mlichvar/newt/archive/refs/tags/$TAG.tar.gz" \
			-o "newt-$VER.tar.gz"
		echo "$SHA512  newt-$VER.tar.gz" | sha512sum -c -
		tar -xf "newt-$VER.tar.gz"
		cd "newt-$TAG"
		# The archive has no generated configure: upstream's autogen.sh
		# (autoheader, autoconf, and the translation template), as Arch Linux.
		sh ./autogen.sh
	]],
		opts
	)
end

function build()
	-- As Arch Linux's PKGBUILD (with GPM mouse support), except that the
	-- Python (snack) and Tcl (whiptcl) bindings are not built: nothing in
	-- Zoidberg uses them, and they would tie newt to the Python and Tcl
	-- versions.
	cmd(
		[[
		cd "newt-$TAG"
		./configure \
			--prefix=/usr \
			--with-gpm-support \
			--without-python \
			--without-tcl
		make
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "newt-$TAG" DESTDIR="$ROOT" install
		# No static library (as with Arch's !staticlibs).
		rm "$ROOT/usr/lib/libnewt.a"
	]],
		opts
	)

	zlicense("newt-" .. tag .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libnewt.so.0.52"
		test -e "$ROOT/usr/lib/libnewt.so"
		test -f "$ROOT/usr/include/newt.h"
		test -f "$ROOT/usr/lib/pkgconfig/libnewt.pc"
		nm -D --defined-only "$ROOT/usr/lib/libnewt.so.0.52" | grep -qw newtInit
		LD_LIBRARY_PATH="$ROOT/usr/lib" ldd "$ROOT/usr/bin/whiptail" | grep -qF libnewt.so.0.52
	]],
		opts
	)
	return true
end
