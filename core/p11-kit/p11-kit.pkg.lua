local version = ZOI.VERSION or "0.26.6"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sha512 = "bba7e5fdb6ad9805bfecf813b1308e7723c6d611e889864bd374a91db1a7100e001aa29fc635fe2dbc90975d32bc067e09d5310fabab0b3972fc50b763533838"
-- Release signing key (Zoltan Fridrich), from upstream's published keys.
local signing_key = "5D46CB0F763405A7053556F47A75A648B3F9220C"

-- Built as Arch Linux builds it for the parts below (the manual pages made
-- with xsltproc, the gtk-doc API reference), split into:
--   main: the library, the trust module, p11-kit and trust
--   docs: the API reference (Arch's p11-kit-docs)
-- systemd units and shell completions stay off as before.

metadata({
	name = "p11-kit",
	repo = "core",
	version = version,
	revision = "3",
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
	sub_compat = {
		main = {
			libs = { "libp11-kit.so.0" },
			hints = { dnf = "p11-kit", pacman = "p11-kit" },
		},
	},
	sub_packages = { "main", "docs" },
	main_subs = { "main" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = { docs = {} },
	tags = { "c", "library", "cli", "pkcs11", "certificates" },
	sources = {
		{
			url = "https://github.com/p11-glue/p11-kit/releases/download/" .. version .. "/p11-kit-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					-- The API reference.
					"zoi:@core/gtk-doc",
					"zoi:@core/libffi",
					"zoi:@core/libtasn1",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libffi",
					"zoi:@core/libtasn1",
				},
			},
			docs = {},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	once.run("built", function()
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
				-Dgtk_doc=true \
				-Dglib_prefix=/usr \
				-Dman=true \
				-Dtest=true
			meson compile -C _build
		]],
			opts
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	cmd(
		[[
		cd "p11-kit-$VER"
		meson install -C _build --destdir "$ROOT"
		ln -sf ../../bin/update-ca-trust "$ROOT/usr/lib/p11-kit/trust-extract-compat"
	]],
		opts
	)
	if sub == "docs" then
		files.keep({ "usr/share/gtk-doc" })
	else
		files.remove({ "usr/share/gtk-doc" })
	end

	zlicense("p11-kit-" .. version .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docs" then
		cmd([[test -s "$ROOT/usr/share/gtk-doc/html/p11-kit/index.html"]], opts)
		return true
	end
	-- Upstream's test suite (built, not installed), as Arch Linux's check()
	-- runs it; then the staged library, trust module and tool.
	cmd(
		[[
		meson test -C "p11-kit-$VER/_build" --print-errorlogs
		test -e "$ROOT/usr/lib/libp11-kit.so.0"
		test -f "$ROOT/usr/include/p11-kit-1/p11-kit/p11-kit.h"
		grep -qx "Version: $VER" "$ROOT/usr/lib/pkgconfig/p11-kit-1.pc"
		test -x "$ROOT/usr/bin/trust"
		test -e "$ROOT/usr/lib/pkcs11/p11-kit-trust.so"
		nm -D --defined-only "$ROOT/usr/lib/libp11-kit.so.0" | grep -qw p11_kit_modules_load
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/p11-kit" --help >/dev/null
		ls "$ROOT"/usr/share/man/man1/trust.1* "$ROOT"/usr/share/man/man5/pkcs11.conf.5* >/dev/null
	]],
		opts
	)
	return true
end
