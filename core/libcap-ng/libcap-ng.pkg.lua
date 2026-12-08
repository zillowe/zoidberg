local version = ZOI.VERSION or "1.0"
-- Upstream publishes no release tarball or signature, so the GitHub archive
-- of the release tag is used. This hash matches Arch Linux's sha512sums for
-- the same archive.
local sha512 = "01c2a5dd1058af9d44663b0058d9f118f48b16a64edaad2327682a4140ef3927cf6e84ad53108ae5ce39052583de8880346264c8a3e09f8c15f872d4bbedc474"

metadata({
	name = "libcap-ng",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A library for Linux that makes using posix capabilities easy",
	website = "https://people.redhat.com/sgrubb/libcap-ng/",
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steve Grubb",
		website = "https://people.redhat.com/sgrubb/libcap-ng/",
	},
	bins = { "filecap", "netcap", "pscap" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		python = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libcap-ng.so.0", "libdrop_ambient.so.0" },
			hints = { dnf = "libcap-ng", pacman = "libcap-ng" },
		},
	},
	sub_packages = { "main", "python" },
	main_subs = { "main" },
	tags = { "c", "library", "cli", "capabilities", "security" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Arch packaging assumes the base-devel group
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/python",
					"zoi:@core/swig",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			-- Python bindings (capng), split like Arch Linux's python-capng.
			python = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libcap-ng",
					"zoi:@core/python",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/stevegrubb/libcap-ng/archive/refs/tags/v$VER.tar.gz" \
			-o "libcap-ng-$VER.tar.gz"
		echo "$SHA512  libcap-ng-$VER.tar.gz" | sha512sum -c -
		tar -xf "libcap-ng-$VER.tar.gz"
		cd "libcap-ng-$VER"
		# The tag archive ships no configure script; NEWS is required by automake
		touch NEWS
		autoreconf -fiv
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "libcap-ng-$VER"
		./configure \
			--enable-static=no \
			--prefix=/usr \
			--sysconfdir=/etc \
			--with-python3 \
			--without-python
		make -j"$(nproc)"
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" or sub == "" then
		cmd(
			[[
			make -C "libcap-ng-$VER" DESTDIR="$ROOT" install
			# The Python bindings go to the python subpackage
			rm -rf "$ROOT"/usr/lib/python3*
		]],
			opts
		)
	elseif sub == "python" then
		cmd(
			[[
			mkdir -p "$ROOT"/usr/lib
			# Install into a scratch root and keep only the Python bindings.
			TMP_DIR="$(mktemp -d)"
			make -C "libcap-ng-$VER" DESTDIR="$TMP_DIR" install
			cp -a "$TMP_DIR"/usr/lib/python3* "$ROOT"/usr/lib/
			rm -rf "$TMP_DIR"
		]],
			opts
		)
	end

	zlicense("libcap-ng-" .. version .. "/COPYING")
	zlicense("libcap-ng-" .. version .. "/COPYING.LIB")
end

function test(args)
	local sub = (args and args.sub) or "main"
	-- The python sub-package has only the bindings, not the library.
	if sub == "python" then
		cmd([[ls "$ROOT"/usr/lib/python3*/site-packages/capng.py]], { check = true })
	else
		cmd([[test -e "$ROOT/usr/lib/libcap-ng.so.0"]], { check = true })
	end
	return true
end
