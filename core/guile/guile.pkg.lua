local version = ZOI.VERSION or "3.0.12"
local sha512 = "05e1ffd14ac6f9119f3945f224d299367503a6a63a739cdbe7ca753120debec1330a7e49c3b981e9e40db96de7e20c6826a9ef813192322cefbf9dc95f946134"
-- Arch Linux builds the .tar.gz of the same release; upstream signs both,
-- and the .tar.xz is smaller.
-- Release signing key (Olivier Dion), one of Arch Linux's validpgpkeys;
-- 3.0.12 is signed by it. Earlier releases were signed by Ludovic Courtès
-- (3CE464558A84FDC69DB40CFB090B11993D9AEBB5).
local signing_key = "295C02464AC192F1FFDD7550FCC088CE07A04DAE"
local series = version:match("^(%d+%.%d+)")

metadata({
	name = "guile",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable, embeddable Scheme implementation written in C",
	website = "https://www.gnu.org/software/guile/",
	-- libguile and the Scheme modules are LGPL-3.0-or-later, the programs
	-- GPL-3.0-or-later (Arch Linux lists the legacy "GPL").
	license = "LGPL-3.0-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = {
		"guild",
		"guile",
		"guile-config",
		"guile-snarf",
		"guile-tools",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libguile-3.0.so.1" },
		hints = { dnf = "guile30", pacman = "guile" },
	},
	tags = { "c", "runtime", "interpreter", "scheme" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gc",
					"zoi:@core/gcc",
					"zoi:@core/gmp",
					"zoi:@core/libffi",
					"zoi:@core/libunistring",
					"zoi:@core/libxcrypt",
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/readline",
					"zoi:@core/tar",
					"zoi:@core/texinfo",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gc",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/libffi",
			"zoi:@core/libunistring",
			"zoi:@core/libxcrypt",
			"zoi:@core/ncurses",
			-- The (ice-9 readline) extension links libreadline; Arch Linux
			-- leaves it out of depends because readline is always there.
			"zoi:@core/readline",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512, SERIES = series } }

function prepare()
	local tarball = "guile-" .. version .. ".tar.xz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://ftpmirror.gnu.org/gnu/guile" \
				"https://mirrors.kernel.org/gnu/guile" \
				"https://ftp.gnu.org/gnu/guile"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "guile-$VER.tar.xz"
		fetch "guile-$VER.tar.xz.sig"
		echo "$SHA512  guile-$VER.tar.xz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "guile-$VER.tar.xz"]], opts)
end

function build()
	-- Options follow Arch Linux's PKGBUILD; the libtool edit prevents
	-- overlinking.
	cmd(
		[[
		cd "guile-$VER"
		./configure \
			--prefix=/usr \
			--disable-static \
			--disable-error-on-warning
		sed -i -e 's/ -shared / -Wl,-O1,--as-needed\0/g' libtool
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux, without the GDB helper script next to the library,
	-- libtool archives (makepkg's !libtool) and the info directory file,
	-- which texinfo's hook regenerates.
	cmd(
		[[
		make -C "guile-$VER" DESTDIR="$ROOT" install
		rm "$ROOT"/usr/lib/libguile-$SERIES.so.*-gdb.scm
		find "$ROOT/usr/lib" -name '*.la' -delete
		rm -f "$ROOT/usr/share/info/dir"
	]],
		opts
	)

	local src = "guile-" .. version
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test()
	-- The staged library and modules, not ones the build host may have
	-- installed.
	cmd(
		[[
		export LD_LIBRARY_PATH="$ROOT/usr/lib"
		export GUILE_LOAD_PATH="$ROOT/usr/share/guile/$SERIES"
		export GUILE_LOAD_COMPILED_PATH="$ROOT/usr/lib/guile/$SERIES/ccache"
		"$ROOT/usr/bin/guile" --no-auto-compile -c '(display (+ 1 2))' | grep -qx 3
	]],
		opts
	)
	return true
end
