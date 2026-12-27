local version = ZOI.VERSION or "1.4.0"
-- Upstream publishes no signature. The source is the crates.io crate, whose
-- hash matches Fedora's sources file (sha512).
local sha512 =
	"e51a6750dce2075380679a444c809c8c532ae4a5a0a1938988c7da6000e3c18305792e18bc92572a424829b9d2021d07ed00fe57371f4f5fd6d4859314d217f7"

-- Mediated devices (parts of a graphics card or another device that a
-- virtual machine gets for itself): lists, makes and keeps them. libvirt
-- drives it for "node devices". Installed as Fedora does, with upstream's
-- Makefile: the udev rule that starts the kept devices, the directories for
-- scripts, the manual pages and Bash completions.

metadata({
	name = "mdevctl",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Management of mediated devices for virtual machines",
	website = "https://github.com/mdevctl/mdevctl",
	git = "https://github.com/mdevctl/mdevctl",
	license = "LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alex Williamson, Jonathon Jongsma and the mdevctl contributors",
		website = "https://github.com/mdevctl/mdevctl",
	},
	bins = { "lsmdev", "mdevctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "mdevctl" },
		hints = { dnf = "mdevctl", pacman = "mdevctl", apt = "mdevctl" },
	},
	tags = { "rust", "cli", "virtualization", "vfio" },
	sources = {
		{
			url = "https://static.crates.io/crates/mdevctl/mdevctl-" .. version .. ".crate",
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
					-- rst2man
					"zoi:@core/python/docutils",
					"zoi:@core/rust",
					-- udev's pkg-config file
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
			-- logger, for the udev rule
			"zoi:@core/util-linux",
		},
		optional = {
			"zoi:@core/bash-completion:for the bash completion",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		CARGO_PROFILE_RELEASE_DEBUG = "2",
		CARGO_PROFILE_RELEASE_STRIP = "false",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		tar -xf "mdevctl-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "mdevctl-$VER"
		sed -i 's|/usr/sbin/mdevctl|/usr/bin/mdevctl|g' 60-mdevctl.rules
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "mdevctl-$VER"
		cargo build --frozen --release
	]],
		opts
	)
end

function package()
	-- cargo's build script writes the Makefile.
	cmd([[make -C "mdevctl-$VER" DESTDIR="$ROOT" SBINDIR=/usr/bin install]], opts)
	zlicense("mdevctl-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "mdevctl-$VER" && cargo test --frozen --release)
		# It first checks that its directories exist: here, the staged ones.
		MDEVCTL_ENV_ROOT="$ROOT" "$ROOT/usr/bin/mdevctl" --version | grep -qF "$VER"
		test "$(readlink "$ROOT/usr/bin/lsmdev")" = mdevctl
		grep -q '/usr/bin/mdevctl start-parent-mdevs' "$ROOT/usr/lib/udev/rules.d/60-mdevctl.rules"
		test -s "$ROOT/usr/share/man/man8/mdevctl.8"
		test -d "$ROOT/usr/lib/mdevctl/scripts.d/callouts"
	]],
		opts
	)
	return true
end
