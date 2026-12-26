local version = ZOI.VERSION or "0.5.12"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no signed release tarball; this is GitHub's archive of
-- the 0.5.12 tag (the one Arch Linux builds), pinned by hash. The hash
-- matches Alpine Linux's APKBUILD and Fedora's sources file (sha512).
local sha512 =
	"19ffd1755e9ebfc645555e248020f9025ae81e93e73cbbb2583bff4495f7794b02ab1ef8ce944fa28e7604f5abf3e7e327c4966d21789648bd38f3d1c2cccecd"

-- As Arch Linux builds it (release mode): the environment, GNOME, KDE,
-- sysconfig and XDG desktop portal configuration modules, the Duktape PAC
-- runner, PAC downloads with libcurl, the introspection data, the Vala API
-- and the API reference (gi-docgen), with upstream's tests.
-- Split into main (libproxy, the typelib and the proxy program), dev
-- (headers, .so link, pkg-config file, GIR and vapi) and docs (Arch's
-- libproxy-docs).

metadata({
	name = "libproxy",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Automatic proxy configuration management library",
	website = "https://libproxy.github.io/libproxy/",
	git = "https://github.com/libproxy/libproxy",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan-Michael Brummer and the libproxy contributors",
		website = "https://libproxy.github.io/libproxy/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "proxy" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libproxy.so" },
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
			libs = { "libproxy.so.1" },
			hints = { dnf = "libproxy", pacman = "libproxy", apt = "libproxy1v5" },
		},
	},
	tags = { "c", "library", "proxy", "network", "pac" },
	sources = {
		{
			url = "https://github.com/libproxy/libproxy/archive/refs/tags/" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/duktape",
					"zoi:@core/gcc",
					"zoi:@core/gi-docgen",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/vala",
					-- The GNOME configuration module's schemas.
					"zoi:@main/gsettings-desktop-schemas:dev",
					"zoi:@main/gsettings-desktop-schemas:system",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/duktape",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libproxy",
				},
			},
			docs = {},
		},
	},
})

local src = "libproxy-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libproxy.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
	"usr/share/vala",
}

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Drelease=true",
			"-Ddocs=true",
			"-Dtests=true",
			"-Dintrospection=true",
			"-Dvapi=true",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
		files.remove({ "usr/share/doc" })
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep({ "usr/share/doc" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the proxy program
		-- answers from the environment configuration module. The build
		-- environment runs no hooks, so its schemas are not compiled.
		main = [[
			export GSETTINGS_SCHEMA_DIR="$PWD/schemas"
			mkdir "$GSETTINGS_SCHEMA_DIR"
			glib-compile-schemas --targetdir="$GSETTINGS_SCHEMA_DIR" /usr/share/glib-2.0/schemas
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib:$ROOT/usr/lib/libproxy"
			test -e "$ROOT/usr/lib/libproxy.so.1"
			readelf -d "$ROOT/usr/lib/libproxy/libpxbackend-1.0.so" | grep -q 'libduktape'
			test -s "$ROOT/usr/lib/girepository-1.0/Libproxy-1.0.typelib"
			out="$(PX_FORCE_CONFIG=config-env http_proxy=http://proxy.invalid:3128 \
				"$ROOT/usr/bin/proxy" http://example.invalid/)"
			echo "$out" | grep -q 'http://proxy.invalid:3128'
		]],
		dev = [[
			test -f "$ROOT/usr/include/libproxy/proxy.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libproxy-1.0)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/Libproxy-1.0.gir"
		]],
		docs = [[ls "$ROOT"/usr/share/doc/*/index.html >/dev/null]],
	}
	if checks[sub] then
		sh.run(checks[sub], { VER = version })
	end
	return true
end
