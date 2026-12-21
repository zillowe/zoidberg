local version = ZOI.VERSION or "3.0.0"
local sha512 = "ba732b4e4ba38a404bb4c12ca8ded6cb820eb426d907958f1e5761f6815712a412ca10a9c2d737df8e692f7c25791fe612288e417549bba96a3d230bb99eb171"
-- Upstream publishes no signature or source tarball. This is GitHub's
-- archive of the v3.0.0 tag, pinned by the sha512 Fedora's `sources`
-- publishes for it (Arch Linux clones the tag).

-- mold, the fast linker (rewritten in Rust for 3.0), built as Arch Linux
-- builds it: the mold-cli crate with the system zlib and zstd, installed
-- by upstream's install-mold.sh with Arch's layout (patches/0001: the `ld`
-- link for gcc -B in /usr/lib/mold), with ld.mold, mold-wrapper.so (for
-- `mold -run`) and the man page. Upstream's tests run in test(), as Arch's
-- check(). The crates are fetched (pinned by Cargo.lock) in prepare(), so
-- the build is offline.

metadata({
	name = "mold",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A modern, high-performance linker",
	website = "https://github.com/rui314/mold",
	git = "https://github.com/rui314/mold",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rui Ueyama and the mold contributors",
		website = "https://github.com/rui314/mold",
	},
	bins = { "mold", "ld.mold" },
	scope = "system",
	-- Compilers find it by its system paths (-fuse-ld=mold, -B/usr/lib/mold).
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "mold", "ld.mold" },
		hints = { dnf = "mold", pacman = "mold", apt = "mold" },
	},
	tags = { "rust", "cli", "linker", "development" },
	sources = {
		{
			url = "https://github.com/rui314/mold/archive/v" .. version .. "/mold-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/git",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/zlib",
			"zoi:@core/zstd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- The system zstd, as Arch Linux.
local opts = {
	check = true,
	env = {
		VER = version,
		ZSTD_SYS_USE_PKG_CONFIG = "1",
	},
}

function prepare()
	-- Arch Linux's layout, then the crates (and the mimalloc fork upstream
	-- pins by commit) into the build directory, so the build is offline.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "mold-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-no-libexec.patch"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "mold-$VER"
		cargo build --frozen --release --package mold-cli
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "mold-$VER"
		DESTDIR="$ROOT" PREFIX=/usr ./install-mold.sh
		# The license goes where zlicense() puts it.
		rm -f "$ROOT/usr/share/doc/mold/LICENSE"
		rmdir --ignore-fail-on-non-empty "$ROOT/usr/share/doc/mold"
	]],
		opts
	)
	zlicense("mold-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged mold links a
	-- program through gcc (by -fuse-ld=mold and by -B), which runs and
	-- carries mold's mark in its .comment section.
	cmd(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "mold-$VER" && cargo test --frozen)

		M="$ROOT/usr/bin/mold"
		"$M" --version | grep -qF "mold $VER"
		test "$(readlink "$ROOT/usr/bin/ld.mold")" = mold
		test -f "$ROOT/usr/lib/mold/mold-wrapper.so"
		test -L "$ROOT/usr/lib/mold/ld"
		test -s "$ROOT/usr/share/man/man1/mold.1"
		w="$(mktemp -d "$PWD/mold-test.XXXXXX")"
		printf '#include <stdio.h>\nint main(void) { puts("zoidberg"); return 0; }\n' > "$w/hello.c"
		gcc -B"$ROOT/usr/lib/mold" -o "$w/hello-b" "$w/hello.c"
		test "$("$w/hello-b")" = zoidberg
		readelf -p .comment "$w/hello-b" | grep -q mold
		mkdir "$w/bin"
		ln -s "$M" "$w/bin/ld.mold"
		gcc -fuse-ld=mold -B"$w/bin" -o "$w/hello" "$w/hello.c"
		test "$("$w/hello")" = zoidberg
		readelf -p .comment "$w/hello" | grep -q mold
		rm -rf "$w"
	]=],
		opts
	)
	return true
end
