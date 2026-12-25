local version = ZOI.VERSION or "0.3.30"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release); the hash matches Fedora's
-- sources file (sha512). Arch Linux builds the git tag signed by Richard
-- Hughes (163EB50119225DB3DF8F49EA17ACBA8DFA970E17), which needs a checkout.
local sha512 =
	"e881b7941b2882f4cef35f8b1453a12eb772d918a0786b54b17034c25bf4dd61780e2e8b35c8d8f42ecfc2599ca020fe89a2e421c65b735e7d49e8f52eacf150"

-- Binary XML blobs that can be queried quickly (fwupd's metadata, AppStream
-- catalogues), as Arch Linux builds it: LZMA and zstd compressed sources,
-- stemming of search tokens (libstemmer, @main/snowball), GObject
-- introspection data and the gtk-doc reference, without installed tests.
-- Split into:
--   main: libxmlb.so.2, its typelib and the xb-tool program
--   dev:  its headers, libxmlb.so, pkg-config file and GIR
--   docs: the API reference

metadata({
	name = "libxmlb",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Library to help create and query binary XML blobs",
	website = "https://github.com/hughsie/libxmlb",
	git = "https://github.com/hughsie/libxmlb",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Richard Hughes and the libxmlb contributors",
		website = "https://github.com/hughsie/libxmlb",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "xb-tool" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libxmlb.so" },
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
			libs = { "libxmlb.so.2" },
			hints = { dnf = "libxmlb", pacman = "libxmlb", apt = "libxmlb2" },
		},
	},
	tags = { "c", "library", "xml", "glib" },
	sources = {
		{
			url = "https://github.com/hughsie/libxmlb/releases/download/" .. version .. "/libxmlb-" .. version .. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gtk-doc",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/xz",
					"zoi:@core/zstd",
					"zoi:@main/snowball:dev",
					-- upstream's tests look up content types
					"zoi:@main/shared-mime-info",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/xz",
					"zoi:@core/zstd",
					"zoi:@main/snowball:libstemmer",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/libxmlb",
				},
			},
			docs = {},
		},
	},
})

local src = "libxmlb-" .. version
local dev_files = { "usr/include", "usr/lib/libxmlb.so", "usr/lib/pkgconfig", "usr/share/gir-1.0" }
local docs_files = { "usr/share/gtk-doc" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dstemmer=true",
			"-Dlzma=enabled",
			"-Dzstd=enabled",
			"-Dintrospection=true",
			"-Dgtkdoc=true",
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
			printf '<components><component><id>zoi</id></component></components>' > xb-test.xml
			"$ROOT/usr/bin/xb-tool" compile xb-test.xmlb xb-test.xml
			"$ROOT/usr/bin/xb-tool" query xb-test.xmlb 'components/component/id' | grep -q 'zoi'
			test -s "$ROOT/usr/lib/girepository-1.0/Xmlb-2.0.typelib"
			readelf -d "$ROOT"/usr/lib/libxmlb.so.2 | grep -qF '[libstemmer.so.0]'
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" xmlb
			test -s "$ROOT/usr/share/gir-1.0/Xmlb-2.0.gir"
		]],
		docs = [[test -d "$ROOT/usr/share/gtk-doc/html/libxmlb"]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
