local version = ZOI.VERSION or "0.13.1"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (Codeberg release asset); the hash matches
-- Fedora's sources file and Alpine Linux's APKBUILD (sha512), and the
-- tarball is checked against its signature with the key Arch Linux lists
-- (the committed key is upstream's release.pgp from the tagged tree; the
-- signature is made by its signing subkey
-- 8F4F7AFC2075410D22EE29E2B51BA9A9E9A5AD37).
local sha512 =
	"85e68957a495e5f4b0c10a2552c5fdae08ba30c182ba92592329dd8c4275e4d5046a46bee1e43a7f9f7ca96d50a0a5ce1e6aa3771e9496fb12ad4aeb9d989020"
-- The Libchewing Signing Key <release@chewing.im>.
local signing_keys = { "083B3CAB64267E5BAB7159673EF0C673DADCC30C" }

-- libchewing, the intelligent Zhuyin (Bopomofo) input method library for
-- Traditional Chinese, as Arch Linux builds it: since 0.7 its engine is
-- written in Rust (built through Corrosion, @main/corrosion) behind the
-- same C API, with SQLite for the user phrases, the dictionaries built
-- by its chewing-cli tool, the manual pages and the Info manual. The
-- crates come from Cargo.lock: build() fetches them and then builds
-- offline. Fcitx 5's Chewing engine
-- (@main/fcitx5-chewing) is built on it. Upstream's tests run in test(),
-- one at a time, as Arch Linux's check() runs them (in parallel they
-- fail; upstream's issue 293).
-- Split into main (the library, its dictionaries, chewing-cli and the
-- manuals) and dev (headers, .so link, pkg-config file and CMake package;
-- Arch keeps them in the one package).

metadata({
	name = "libchewing",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Intelligent Chinese phonetic input method",
	website = "https://chewing.im/",
	git = "https://codeberg.org/chewing/libchewing",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Chewing Project",
		website = "https://chewing.im/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "chewing-cli" },
		dev = {},
	},
	sub_provides = {
		main = { "libchewing.so" },
		dev = {},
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
			libs = { "libchewing.so.3" },
			hints = { dnf = "libchewing", pacman = "libchewing", apt = "libchewing3" },
		},
	},
	tags = { "rust", "c", "library", "input-method", "i18n", "chinese" },
	sources = {
		{
			url = "https://codeberg.org/chewing/libchewing/releases/download/v"
				.. version
				.. "/libchewing-"
				.. version
				.. ".tar.zst",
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
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/sqlite",
					"zoi:@core/texinfo",
					"zoi:@main/corrosion",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/sqlite",
				},
			},
			dev = {
				required = {
					"zoi:@main/libchewing",
				},
			},
		},
	},
})

local src = "libchewing-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/cmake",
	"usr/lib/libchewing.so",
	"usr/lib/pkgconfig",
}
-- Cargo's home in the build directory: the crates cargo fetch downloads,
-- which Corrosion's cargo metadata and cargo build then read offline.
local cargo_env = [[
export CARGO_HOME="$PWD/cargo-home"
export CARGO_NET_OFFLINE=true
]]

function build()
	once.run("built", function()
		sh.run(
			[[
			export CARGO_HOME="$PWD/cargo-home"
			# Upstream's Cargo.lock lacks libsqlite3-sys' dependency on cc
			# (the sqlite-bundled feature), so --locked refuses it. cc itself
			# is locked: only that line may change.
			cp "$SRC/Cargo.lock" Cargo.lock.orig
			cargo fetch --manifest-path "$SRC/Cargo.toml" \
				--target "$(rustc -vV | sed -n 's/host: //p')"
			diff -u Cargo.lock.orig "$SRC/Cargo.lock" || true
			for f in Cargo.lock.orig "$SRC/Cargo.lock"; do
				grep -E '^(name|version|checksum) = ' "$f" > "$(basename "$f").pins"
			done
			cmp Cargo.lock.orig.pins Cargo.lock.pins
		]],
			{ SRC = src }
		)
		sh.run(
			cargo_env
				.. [[
			# As Arch Linux: the Info manual, and ncurses.h named by hand
			# (FindCurses does not find it) for the test tools. The build
			# directory is in the source tree, where the tests' cargo test
			# finds Cargo.toml.
			cmake -S "$SRC" -B "$SRC/build" -G Ninja -DCMAKE_INSTALL_PREFIX=/usr \
				-DCMAKE_INSTALL_LIBDIR=lib -DCMAKE_BUILD_TYPE=None \
				-DBUILD_INFO=ON -DCURSES_HAVE_NCURSES_H=ON -DUSE_VALGRIND=OFF
			cmake --build "$SRC/build" -j"$(nproc)"
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install(src .. "/build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests, one at a time (as Arch Linux's check()), then
		-- the staged library opens its staged dictionaries.
		main = cargo_env .. [[
			ctest --test-dir "$SRC/build" --output-on-failure -j1
			test -e "$ROOT/usr/lib/libchewing.so.3"
			"$ROOT/usr/bin/chewing-cli" --version
			test -n "$(ls -A "$ROOT/usr/share/libchewing")"
			test -s "$ROOT/usr/share/info/libchewing.info"
			cat > chewing-test.c <<'EOF'
#include <chewing.h>
#include <stdlib.h>
int main(void) {
	ChewingContext *ctx = chewing_new2(getenv("CHEWING_DATA"), "chewing-test.db", NULL, NULL);
	if (!ctx) return 1;
	chewing_delete(ctx);
	return 0;
}
EOF
			cc -o chewing-test chewing-test.c -I"$SRC/capi/include" -L"$ROOT/usr/lib" -l:libchewing.so.3
			CHEWING_DATA="$ROOT/usr/share/libchewing" LD_LIBRARY_PATH="$ROOT/usr/lib" ./chewing-test
		]],
		dev = [[
			test -f "$ROOT/usr/include/chewing/chewing.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion chewing)" = "$VER"
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
