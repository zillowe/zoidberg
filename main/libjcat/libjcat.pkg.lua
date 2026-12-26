local version = ZOI.VERSION or "0.2.6"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release), as Arch Linux downloads it;
-- the hash matches Fedora's sources file (sha512), and the tarball is checked
-- against its signature with the key Arch Linux lists.
local sha512 =
	"575a01fb78b76ba7458ab20cea33a115fec77da63a5689f2adbdec71973add6697f53010174693ee0c490f710aa23c374d7f3793ec36aaeea66aabbff43cf8fd"
-- Richard Hughes, who signs the releases (listed by Arch Linux).
local signing_keys = { "163EB50119225DB3DF8F49EA17ACBA8DFA970E17" }

-- Reading and writing Jcat files (the signed catalogues of fwupd's
-- metadata and firmware), as Arch Linux builds it: GnuPG (GPGME), PKCS#7
-- (GnuTLS) and ED25519 signatures, GObject introspection data, the Vala API,
-- the gtk-doc reference and the jcat-tool manual page (help2man), without
-- installed tests. Split into:
--   main: libjcat.so.1, its typelib and jcat-tool
--   dev:  its headers, libjcat.so, pkg-config file, GIR and Vala API
--   docs: the API reference

metadata({
	name = "libjcat",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for reading and writing Jcat files",
	website = "https://github.com/hughsie/libjcat",
	git = "https://github.com/hughsie/libjcat",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the libjcat contributors",
		website = "https://github.com/hughsie/libjcat",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "jcat-tool" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libjcat.so" },
		dev = {},
		docs = {},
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
			libs = { "libjcat.so.1" },
			hints = { dnf = "libjcat", pacman = "libjcat", apt = "libjcat1" },
		},
	},
	tags = { "c", "library", "signing", "glib", "firmware" },
	sources = {
		{
			url = "https://github.com/hughsie/libjcat/releases/download/" .. version .. "/libjcat-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnupg",
					"zoi:@core/gnutls",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gpgme",
					"zoi:@core/gtk-doc",
					-- the manual page
					"zoi:@core/help2man",
					"zoi:@core/json-glib:dev",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/gpgme",
					"zoi:@core/json-glib",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@core/json-glib:dev",
					"zoi:@main/libjcat",
				},
			},
			docs = {},
		},
	},
})

local src = "libjcat-" .. version
local dev_files = { "usr/include", "usr/lib/libjcat.so", "usr/lib/pkgconfig", "usr/share/gir-1.0", "usr/share/vala" }
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	once.run("prepared", function()
		-- The post-quantum self test signs with a timestamp, which GnuTLS
		-- cannot do (https://gitlab.com/gnutls/gnutls/-/issues/1982): it
		-- signs and verifies without one.
		sh.run(
			[[
			f="$SRC/libjcat/jcat-self-test.c"
			grep -q 'JCAT_SIGN_FLAG_ADD_TIMESTAMP | JCAT_SIGN_FLAG_USE_PQ' "$f"
			sed -i 's/JCAT_SIGN_FLAG_ADD_TIMESTAMP | JCAT_SIGN_FLAG_USE_PQ/JCAT_SIGN_FLAG_USE_PQ/' "$f"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dgtkdoc=true",
			"-Dintrospection=true",
			"-Dvapi=true",
			"-Dgpg=true",
			"-Dgnutls_pkcs7=true",
			"-Dgnutls_ed25519=true",
			"-Dman=true",
			"-Dtests=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	-- As Arch Linux: no installed tests.
	files.remove({ "usr/lib/installed-tests", "usr/share/installed-tests" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged tool.
		main = [[
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			"$ROOT/usr/bin/jcat-tool" --version | grep -F "$VER"
			readelf -d "$ROOT/usr/lib/libjcat.so.1" | grep -q 'libgpgme'
			readelf -d "$ROOT/usr/lib/libjcat.so.1" | grep -q 'libgnutls'
			test -s "$ROOT/usr/lib/girepository-1.0/Jcat-1.0.typelib"
			ls "$ROOT"/usr/share/man/man1/jcat-tool.1* >/dev/null
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" jcat
			test -s "$ROOT/usr/share/gir-1.0/Jcat-1.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libjcat"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
