local version = ZOI.VERSION or "1.2.1"
-- The crate from crates.io: unlike GitHub's archive of the tag (which
-- Arch Linux and Gentoo build), it carries upstream's Cargo.lock, so the
-- dependencies are pinned. No distribution publishes a sha512 of the crate;
-- this one was computed from the download, whose sha256 matches the
-- crates.io index (5e5a009cbd422d4114190fcb244491d4ba508f5f2d0b3c55719ede5fa18dda1e).
local sha512 = "d3db1aa1fc401d6a760fbd60684005f69048d1f8c7c0237ea59c275e465725430ce3f047c7a69b7d9267064cfded1b06cfc5eeb06ef6ad503ff0388656a9e11c"

metadata({
	name = "zram-generator",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Systemd unit generator for zram devices",
	website = "https://github.com/systemd/zram-generator",
	git = "https://github.com/systemd/zram-generator",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zbigniew Jędrzejewski-Szmek and the zram-generator contributors",
		website = "https://github.com/systemd/zram-generator",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/lib/systemd/system-generators/zram-generator" },
		hints = { dnf = "zram-generator", pacman = "zram-generator" },
	},
	tags = { "rust", "systemd", "zram", "swap" },
	sources = {
		{
			url = "https://static.crates.io/crates/zram-generator/zram-generator-" .. version .. ".crate",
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
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					-- the man pages
					"zoi:@core/ruby/ronn-ng",
					"zoi:@core/rust",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/systemd",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		tar -xf "zram-generator-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "zram-generator-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	-- As Arch Linux: upstream's Makefile, which asks systemd's pkg-config
	-- file for the generator and unit directories and for systemd-makefs,
	-- and makes the man pages with ronn.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "zram-generator-$VER"
		make CARGOFLAGS="--frozen" build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "zram-generator-$VER"
		make NOBUILD=1 DESTDIR="$ROOT" install
	]],
		opts
	)

	zlicense("zram-generator-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's test suite (as Arch Linux's check()), then the installed
	-- generator in its test mode: from the example configuration it writes
	-- the swap unit for zram0 into the target directory.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "zram-generator-$VER"
		make CARGOFLAGS="--frozen" check

		gen="$ROOT/usr/lib/systemd/system-generators/zram-generator"
		test -x "$gen"
		test -s "$ROOT/usr/share/man/man8/zram-generator.8"
		test -s "$ROOT/usr/share/man/man5/zram-generator.conf.5"
		test -f "$ROOT/usr/lib/systemd/system/systemd-zram-setup@.service"
		grep -F "/usr/lib/systemd/system-generators/zram-generator" \
			"$ROOT/usr/lib/systemd/system/systemd-zram-setup@.service"

		tmp="$(mktemp -d)"
		mkdir -p "$tmp/root/etc/systemd" "$tmp/root/proc" "$tmp/out"
		printf '[zram0]\nzram-size = 512\n' > "$tmp/root/etc/systemd/zram-generator.conf"
		printf 'MemTotal: 4194304 kB\n' > "$tmp/root/proc/meminfo"
		: > "$tmp/root/proc/cmdline"
		ZRAM_GENERATOR_ROOT="$tmp/root" "$gen" "$tmp/out"
		test -f "$tmp/out/dev-zram0.swap"
		rm -rf "$tmp"
	]],
		opts
	)
	return true
end
