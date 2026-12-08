local version = ZOI.VERSION or "2.90.2"
local sha512 = "a696dff41555d67fba4dd9f9105253886394852b2f4f654e016da87d3c0986592c6994dee3ba6c788c73769814dc5a22fec507145d54612298215144f3397dbf"
-- GNOME publishes unsigned release tarballs (Arch Linux builds the signed
-- git tag instead, which needs a checkout). The tarball, which bundles the
-- gvdb subproject Arch Linux fetches as a submodule, is pinned by hash; the
-- hash matches Alpine Linux's APKBUILD (sha512).

-- As Arch Linux's glib2 pkgbase: `main` is the library and its runtime
-- tools (Arch's glib2) and `devel` the code generators and build tools
-- (Arch's glib2-devel), built from the same source. Arch's glib2-docs (API
-- reference built with gi-docgen) is not packaged: Zoidberg has no
-- gi-docgen.
metadata({
	name = "glib2",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Low level core library",
	website = "https://gitlab.gnome.org/GNOME/glib",
	git = "https://gitlab.gnome.org/GNOME/glib",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GLib contributors",
		website = "https://gitlab.gnome.org/GNOME/glib",
	},
	bins = {
		"gapplication",
		"gdbus",
		"gi-compile-repository",
		"gi-decompile-typelib",
		"gi-inspect-typelib",
		"gio",
		"gio-querymodules",
		"glib-compile-resources",
		"glib-compile-schemas",
		"glib-gettextize",
		"gobject-query",
		"gsettings",
	},
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		devel = {
			"gdbus-codegen",
			"glib-genmarshal",
			"glib-mkenums",
			"gresource",
			"gtester",
			"gtester-report",
		},
	},
	provides = {
		"libgio-2.0.so",
		"libgirepository-2.0.so",
		"libglib-2.0.so",
		"libgmodule-2.0.so",
		"libgobject-2.0.so",
		"libgthread-2.0.so",
	},
	sub_provides = {
		devel = {},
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
			libs = {
				"libgio-2.0.so.0",
				"libgirepository-2.0.so.0",
				"libglib-2.0.so.0",
				"libgmodule-2.0.so.0",
				"libgobject-2.0.so.0",
				"libgthread-2.0.so.0",
			},
			hints = { dnf = "glib2", pacman = "glib2" },
		},
		devel = {
			commands = { "gtester" },
			hints = { dnf = "glib2-devel" },
		},
	},
	sub_packages = { "main", "devel" },
	main_subs = { "main" },
	tags = { "c", "library", "glib" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/dbus",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/libffi",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/docutils",
					"zoi:@core/python/packaging",
					"zoi:@core/tar",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		sub_packages = {
			-- Arch Linux's libsysprof-capture is left out: Zoidberg has no
			-- sysprof, so the profiler hooks are built disabled.
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
					"zoi:@core/libffi",
					"zoi:@core/pcre2",
					"zoi:@core/util-linux:libs",
					"zoi:@core/zlib",
				},
				-- Arch Linux's optional dconf (GSettings storage backend)
				-- and gvfs (most gio functionality) are left out: Zoidberg
				-- has neither.
				optional = {
					"zoi:@core/glib2:devel: development tools",
				},
			},
			devel = {
				required = {
					"zoi:@core/elfutils:libelf",
					"zoi:@core/glib2:main",
					"zoi:@core/glibc",
					"zoi:@core/python",
					"zoi:@core/python/packaging",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, SHA512 = sha512, SERIES = version:match("^(%d+%.%d+)") },
}

-- The files Arch Linux moves from glib2 to glib2-devel.
local devel_files = [[
	usr/bin/gdbus-codegen
	usr/bin/glib-genmarshal
	usr/bin/glib-mkenums
	usr/bin/gresource
	usr/bin/gtester
	usr/bin/gtester-report
	usr/share/gdb
	usr/share/glib-2.0/gdb
	usr/share/glib-2.0/codegen
	usr/share/bash-completion/completions/gresource
	usr/share/man/man1/gdbus-codegen.1
	usr/share/man/man1/glib-genmarshal.1
	usr/share/man/man1/glib-mkenums.1
	usr/share/man/man1/gresource.1
	usr/share/man/man1/gtester.1
	usr/share/man/man1/gtester-report.1
]]

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://download.gnome.org/sources/glib/$SERIES" \
				"https://ftp.gnome.org/pub/GNOME/sources/glib/$SERIES"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "glib-$VER.tar.xz"
		echo "$SHA512  glib-$VER.tar.xz" | sha512sum -c -
		tar -xf "glib-$VER.tar.xz"
		cd "glib-$VER"
		# Arch Linux's patches: quiet glib-compile-schemas deprecation
		# warnings (noise in the schema hook), and ghostty and ptyxis in the
		# list of known terminals (downstream only).
		for p in "$PKGLUADIR"/patches/00*.patch; do
			patch -Np1 -i "$p"
		done
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD (arch-meson), except: the API
	-- documentation is not built (Zoidberg has no gi-docgen), and sysprof
	-- support is disabled (Zoidberg has no libsysprof-capture, which the
	-- installed pkg-config files would require). Extra debug information
	-- for GLib's macros and fat LTO objects for the static libraries, as in
	-- Arch Linux.
	cmd(
		[[
		export CFLAGS="${CFLAGS:-} -g3 -ffat-lto-objects"
		export CXXFLAGS="${CXXFLAGS:-} -g3 -ffat-lto-objects"
		# introspection: no GIR/typelib data for GLib's own libraries, which
		# would need gobject-introspection's scanner (Arch Linux builds
		# them); libgirepository and the gi-* tools are still built.
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			-D python.bytecompile=1 \
			--default-library both \
			-D documentation=false \
			-D dtrace=disabled \
			-D glib_debug=disabled \
			-D introspection=disabled \
			-D man-pages=enabled \
			-D selinux=disabled \
			-D sysprof=disabled \
			-D systemtap=disabled \
			"glib-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package(args)
	local sub = (args and args.sub) or "main"
	local env = { VER = version, DEVEL_FILES = devel_files }
	for k, v in pairs(opts.env) do
		env[k] = v
	end
	local sub_opts = { check = true, env = env }

	-- Install into a scratch root and keep the files of this sub-package,
	-- so each sub-package can be built on its own.
	if sub == "main" or sub == "" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $DEVEL_FILES; do
				rm -rf "$f"
			done
			rm -rf usr/share/doc
			mkdir -p "$ROOT"
			cp -a usr "$ROOT/"
			cd /
			rm -rf "$TMP_DIR"

			# Directory for GIO modules of other packages, kept when empty.
			mkdir -p "$ROOT/usr/lib/gio/modules"
			touch "$ROOT/usr/lib/gio/modules/.keep"
		]],
			sub_opts
		)
		-- Arch Linux's pacman hooks: refresh the GIO module cache and the
		-- compiled GSettings schemas when other packages change them, and
		-- remove both with glib2.
		for _, hook in ipairs({
			"gio-querymodules",
			"gio-remove-module-cache",
			"glib-compile-schemas",
			"glib-remove-compiled-schemas",
		}) do
			zcp("${pkgluadir}/hooks/" .. hook .. ".hook.yaml", "${pkgstore}/hooks/" .. hook .. ".hook.yaml")
		end
	elseif sub == "devel" then
		cmd(
			[[
			TMP_DIR="$(mktemp -d)"
			meson install -C build --no-rebuild --destdir "$TMP_DIR"
			cd "$TMP_DIR"
			for f in $DEVEL_FILES; do
				mkdir -p "$ROOT/$(dirname "$f")"
				cp -a "$f" "$ROOT/$f"
			done
			cd /
			rm -rf "$TMP_DIR"

			# Byte-compiled codegen modules, as Arch Linux ships them.
			python -m compileall -d /usr/share/glib-2.0/codegen \
				"$ROOT/usr/share/glib-2.0/codegen"
			python -O -m compileall -d /usr/share/glib-2.0/codegen \
				"$ROOT/usr/share/glib-2.0/codegen"
		]],
			sub_opts
		)
	end

	-- Every sub-package carries the license.
	zlicense("glib-" .. version .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "devel" then
		cmd(
			[[
			test -x "$ROOT/usr/bin/gdbus-codegen"
			test -x "$ROOT/usr/bin/glib-mkenums"
			test -x "$ROOT/usr/bin/gresource"
		]],
			opts
		)
	else
		-- The staged libraries, not ones the build host may have installed.
		cmd(
			[[
			test -e "$ROOT/usr/lib/libgirepository-2.0.so"
			test -f "$ROOT/usr/lib/pkgconfig/glib-2.0.pc"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/gio" version
		]],
			opts
		)
	end
	return true
end
