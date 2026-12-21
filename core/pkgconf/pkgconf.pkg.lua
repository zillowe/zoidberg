local version = ZOI.VERSION or "3.0.11"
-- Upstream does not sign releases. The same tarball is published on
-- distfiles.ariadne.space and as a GitHub release asset; the hash matches
-- Gentoo's Manifest and the GitHub release asset digest (sha256).
local sha512 = "4265c81027fea6ff4a193adb232d8e8c73d259743f172b2185457376ed0207e15cae17979dfae61c0306e814b58f575a5437743c474d6efcb40a4b197c7e3575"

metadata({
	name = "pkgconf",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Package compiler and linker metadata toolkit",
	website = "https://github.com/pkgconf/pkgconf",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The pkgconf developers",
		website = "https://github.com/pkgconf/pkgconf",
	},
	bins = {
		"pkgconf",
		"pkg-config",
		"x86_64-pc-linux-gnu-pkg-config",
		"i686-pc-linux-gnu-pkg-config",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpkgconf.so.8" },
		hints = { pacman = "pkgconf" },
	},
	provides = { "pkg-config", "pkgconfig" },
	tags = { "c", "build-tool", "pkg-config" },
	sources = {
		{
			url = {
				"https://distfiles.ariadne.space/pkgconf/pkgconf-" .. version .. ".tar.xz",
				"https://github.com/pkgconf/pkgconf/releases/download/pkgconf-" .. version .. "/pkgconf-" .. version .. ".tar.xz",
			},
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- Same defaults as a distribution meson build
	cmd(
		[[
		rm -rf build
		meson setup \
			--prefix /usr \
			--libexecdir lib \
			--sbindir bin \
			--buildtype plain \
			--auto-features enabled \
			--wrap-mode nodownload \
			-D b_pie=true \
			"pkgconf-$VER" build
		meson compile -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		meson install -C build --destdir "$ROOT"

		for p in "$PKGLUADIR"/files/*.personality; do
			name="$(basename "$p")"
			install -Dm644 "$p" -t "$ROOT/usr/share/pkgconfig/personality.d"
			ln -sf pkgconf "$ROOT/usr/bin/${name%.*}-pkg-config"
		done

		ln -sf pkgconf "$ROOT/usr/bin/pkg-config"
		ln -sf pkgconf.1 "$ROOT/usr/share/man/man1/pkg-config.1"
	]],
		opts
	)

	zlicense("pkgconf-" .. version .. "/COPYING")
end

function test()
	-- Upstream's tests (the library's API and the command-line test
	-- cases), as Arch Linux's check() runs them; then the staged pkgconf
	-- (and its pkg-config link) resolves two .pc files of its own: flags
	-- through Requires, version constraints, and private libraries with
	-- --static.
	cmd(
		[[
		meson test -C build --print-errorlogs
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		P="$ROOT/usr/bin/pkg-config"
		"$P" --version | grep -qxF "$VER"
		w="$(mktemp -d "$PWD/pkgconf-test.XXXXXX")"
		cat > "$w/zoibase.pc" <<'EOF'
prefix=/opt/zoi
libdir=${prefix}/lib
includedir=${prefix}/include
Name: zoibase
Description: base
Version: 1.2.0
Cflags: -I${includedir}/base
Libs: -L${libdir} -lzoibase
Libs.private: -lm
EOF
		cat > "$w/zoi.pc" <<'EOF'
prefix=/opt/zoi
Name: zoi
Description: top
Version: 1.36.1
Requires: zoibase >= 1.0
Cflags: -I${prefix}/include/zoi -DZOI
Libs: -L${prefix}/lib -lzoi
EOF
		export PKG_CONFIG_PATH="$w" PKG_CONFIG_LIBDIR="$w"
		test "$("$P" --cflags zoi)" = '-I/opt/zoi/include/zoi -DZOI -I/opt/zoi/include/base'
		test "$("$P" --libs zoi)" = '-L/opt/zoi/lib -lzoi -lzoibase'
		"$P" --static --libs zoi | grep -q -- '-lm'
		test "$("$P" --modversion zoi)" = 1.36.1
		"$P" --exists 'zoi >= 1.36' 'zoibase < 2'
		if "$P" --exists 'zoi >= 2'; then
			echo "pkgconf accepted an unmet version constraint" >&2
			exit 1
		fi
		rm -rf "$w"
	]],
		opts
	)
	return true
end
