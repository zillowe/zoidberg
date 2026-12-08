local version = ZOI.VERSION or "2.12.0"
local sha512 = "8fcbffbdfdea96309026c13d9a7f5e54447a31ce38c24c798221883752379b611f7a85e592f045fc5cfa58265a064da19e8f69646e3bd351f48e7f1513cd33ab"
-- Upstream publishes no signatures. The release tarball is pinned by hash,
-- which matches Gentoo's Manifest (sha512); Arch Linux builds the git tag.
-- The library's own version (SO_MAJOR.SO_MINOR.SO_PATCH in
-- CMakeLists.txt) differs from the release version; package() fails if
-- it is out of date.
local sover = "3.3.0"

metadata({
	name = "utf8proc",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C library for processing UTF-8 encoded Unicode strings",
	website = "https://juliastrings.github.io/utf8proc/",
	git = "https://github.com/JuliaStrings/utf8proc",
	license = "MIT AND Unicode-DFS-2015",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jan Behrens and the JuliaStrings contributors",
		website = "https://github.com/JuliaStrings/utf8proc",
	},
	-- Arch Linux names the package libutf8proc.
	provides = { "libutf8proc", "libutf8proc.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libutf8proc.so.3" },
		hints = { dnf = "utf8proc", pacman = "libutf8proc" },
		-- Where the host lacks it, Zoi (1.31+) installs only its libraries,
		-- privately (lib/zoi-private), for the programs that need them.
		private = true,
	},
	tags = { "c", "library", "unicode" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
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
local opts = {
	check = true,
	env = { VER = version, SOVER = sover, SHA512 = sha512 },
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/JuliaStrings/utf8proc/releases/download/v$VER/utf8proc-$VER.tar.gz" \
			-o "utf8proc-$VER.tar.gz"
		echo "$SHA512  utf8proc-$VER.tar.gz" | sha512sum -c -
		tar -xf "utf8proc-$VER.tar.gz"
		sed "s#@VERSION@#$VER#" "$PKGLUADIR/files/libutf8proc.pc.in" > libutf8proc.pc
	]],
		opts
	)
end

function build()
	-- Options follow Arch Linux's PKGBUILD.
	cmd(
		[[
		cmake \
			-B build \
			-DCMAKE_BUILD_TYPE=Release \
			-DCMAKE_INSTALL_LIBDIR=lib \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DBUILD_SHARED_LIBS=ON \
			-S "utf8proc-$VER"
		make -C build -j"$(nproc)"
	]],
		opts
	)
end

function package()
	-- As Arch Linux, the files are installed by hand (with Arch's
	-- pkg-config file) instead of with cmake --install. The links are
	-- relative here, which resolve the same once installed.
	cmd(
		[[
		install -Dm644 "utf8proc-$VER/utf8proc.h" "$ROOT/usr/include/utf8proc.h"
		install -Dm644 libutf8proc.pc "$ROOT/usr/lib/pkgconfig/libutf8proc.pc"
		install -Dm755 "build/libutf8proc.so.$SOVER" "$ROOT/usr/lib/libutf8proc.so.$SOVER"
		ln -s "libutf8proc.so.$SOVER" "$ROOT/usr/lib/libutf8proc.so.${SOVER%%.*}"
		ln -s "libutf8proc.so.$SOVER" "$ROOT/usr/lib/libutf8proc.so"
	]],
		opts
	)

	zlicense("utf8proc-" .. version .. "/LICENSE.md")
end

function test()
	cmd(
		[[
		test -e "$ROOT/usr/lib/libutf8proc.so"
		test -e "$ROOT/usr/include/utf8proc.h"
	]],
		opts
	)
	return true
end
