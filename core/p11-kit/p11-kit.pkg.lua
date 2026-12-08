local version = ZOI.VERSION or "0.26.6"
local sha512 = "bba7e5fdb6ad9805bfecf813b1308e7723c6d611e889864bd374a91db1a7100e001aa29fc635fe2dbc90975d32bc067e09d5310fabab0b3972fc50b763533838"
-- Release signing key (Zoltan Fridrich), from upstream's published keys.
local signing_key = "5D46CB0F763405A7053556F47A75A648B3F9220C"

metadata({
	name = "p11-kit",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Loads and enumerates PKCS#11 modules, and provides the system trust store",
	website = "https://p11-glue.github.io/p11-glue/p11-kit.html",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The p11-glue project",
		website = "https://p11-glue.github.io/p11-glue/",
	},
	bins = { "p11-kit", "trust" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libp11-kit.so.0" },
		hints = { dnf = "p11-kit", pacman = "p11-kit" },
	},
	tags = { "c", "library", "cli", "pkcs11", "certificates" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libffi",
					"zoi:@core/libtasn1",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libffi",
			"zoi:@core/libtasn1",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "p11-kit-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://github.com/p11-glue/p11-kit/releases/download/$VER"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "p11-kit-$VER.tar.xz"
		fetch "p11-kit-$VER.tar.xz.sig"
		echo "$SHA512  p11-kit-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "p11-kit-$VER.tar.xz"]], opts)
end

function build()
	cmd(
		[[
		cd "p11-kit-$VER"
		meson setup _build \
			--prefix=/usr \
			--buildtype=plain \
			--libexecdir=lib \
			-Dtrust_paths=/etc/ca-certificates/trust-source:/usr/share/ca-certificates/trust-source \
			-Dlibffi=enabled \
			-Dsystemd=disabled \
			-Dbash_completion=disabled \
			-Dzsh_completion=disabled \
			-Dgtk_doc=false \
			-Dman=false \
			-Dtest=false
		meson compile -C _build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "p11-kit-$VER"
		meson install -C _build --destdir "$ROOT"
		ln -sf ../../bin/update-ca-trust "$ROOT/usr/lib/p11-kit/trust-extract-compat"
	]],
		opts
	)

	zlicense("p11-kit-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libp11-kit.so.0"
		test -f "$ROOT/usr/include/p11-kit-1/p11-kit/p11-kit.h"
		grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/p11-kit-1.pc"
		test -x "$ROOT/usr/bin/trust"
		test -e "$ROOT/usr/lib/pkcs11/p11-kit-trust.so"
		nm -D --defined-only "$ROOT/usr/lib/libp11-kit.so.0" | grep -qw p11_kit_modules_load
	]],
		opts
	)
	return true
end
