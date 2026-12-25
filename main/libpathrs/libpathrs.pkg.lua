local version = ZOI.VERSION or "0.2.7"
local sh = REQUIRE("sh")
-- Upstream's release tarball, checked against its signature by Aleksa Sarai
-- (the key Arch Linux lists). The sha256 matches Arch Linux's PKGBUILD and
-- GitHub's digest of the release asset.
local sha256 = "a9ea171854601347b9472394ee003313a6b765e304843b37e05ddfef9ae1a595"
local signing_key = "C9C370B246B09F6DBCFC744C34401015D1D2D386"

-- libpathrs, a Rust library with a C interface that opens paths below a
-- directory without being tricked out of it by symbolic links. runc handles
-- the file systems of containers with it.

metadata({
	name = "libpathrs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Safe path resolution library",
	website = "https://github.com/cyphar/libpathrs",
	git = "https://github.com/cyphar/libpathrs",
	license = "MPL-2.0 OR LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Aleksa Sarai and SUSE LLC",
		website = "https://github.com/cyphar/libpathrs",
	},
	bins = {},
	provides = { "libpathrs.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libpathrs.so.0" },
		hints = { dnf = "libpathrs", pacman = "libpathrs" },
	},
	tags = { "rust", "library", "security", "containers" },
	sources = {
		{
			url = "https://github.com/cyphar/libpathrs/releases/download/v"
				.. version
				.. "/libpathrs-"
				.. version
				.. ".tar.xz",
			sha256 = sha256,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/rust",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/make",
			"zoi:@core/pkgconf",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
		},
	},
})

local src = "libpathrs-" .. version

function prepare()
	-- The crates pinned by Cargo.lock.
	sh.run([[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$SRC"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]], { SRC = src })
end

function build()
	-- What upstream's Makefile does (it edits Cargo.toml for old versions
	-- of Cargo): without LIBPATHRS_CAPI_BUILDMODE the library would have no
	-- soname and symbol versions. No static library.
	sh.run([[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$SRC"
		LIBPATHRS_CAPI_BUILDMODE=cdylib RUSTFLAGS="-C panic=abort" \
			cargo rustc --frozen --release --lib --features=capi --crate-type=cdylib
	]], { SRC = src })
end

function package()
	sh.run([[
		cd "$SRC"
		./install.sh --prefix=/usr --libdir=/usr/lib --disable-static DESTDIR="$ROOT"
	]], { SRC = src })
	zlicense(src .. "/COPYING.md")
	zlicense(src .. "/LICENSE.GPL-3.0")
	zlicense(src .. "/LICENSE.LGPL-3.0")
	zlicense(src .. "/LICENSE.MPL-2.0")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's smoke test: its C examples open a file below a directory
	-- through the staged library.
	sh.run([[
		readelf -d "$ROOT/usr/lib/libpathrs.so" | grep -qF 'soname: [libpathrs.so.0]'
		test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion pathrs)" = "$VER"
		export PKG_CONFIG_PATH="$ROOT/usr/lib/pkgconfig" PKG_CONFIG_SYSROOT_DIR="$ROOT"
		cd "$SRC/examples/c"
		LD_LIBRARY_PATH="$ROOT/usr/lib" make cat
		echo zoi > needle
		test "$(LD_LIBRARY_PATH="$ROOT/usr/lib" ./cat . needle)" = zoi
	]], { SRC = src, VER = version })
	return true
end
