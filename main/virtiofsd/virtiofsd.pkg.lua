local version = ZOI.VERSION or "1.15.0"
-- Upstream publishes no signature. The source is the crates.io crate; the
-- hash matches Fedora's sources file (sha512), and its sha256 crates.io's.
local sha512 =
	"e54728180ded786c607e9c106d990b61ed4ed09832d63df6b6f6af9539d76fca0cc136c4171818917a9afbd2854a3f882cba4542c35b1c56728b793257d7d32a"

-- Folders of this computer inside virtual machines (virtiofs), for QEMU.
-- libvirt finds it through the JSON file and starts one for each folder:
-- Add Hardware > Filesystem in virt-manager, then in the machine
--   mount -t virtiofs <target name> /mnt
-- Built with Fedora's features (seccomp, and migration after the copy), in
-- /usr/lib as Arch Linux. @core/selinux-policy has its label.

metadata({
	name = "virtiofsd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Shares folders with virtual machines (virtiofs)",
	website = "https://virtio-fs.gitlab.io/",
	git = "https://gitlab.com/virtio-fs/virtiofsd",
	license = "Apache-2.0 AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Virtiofs Project Developers",
		website = "https://virtio-fs.gitlab.io/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		files = { "/usr/share/qemu/vhost-user/50-virtiofsd.json" },
		hints = { dnf = "virtiofsd", pacman = "virtiofsd", apt = "virtiofsd" },
	},
	tags = { "rust", "virtualization", "filesystem", "qemu" },
	sources = {
		{
			url = "https://static.crates.io/crates/virtiofsd/virtiofsd-" .. version .. ".crate",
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
					"zoi:@core/libcap-ng",
					"zoi:@core/libseccomp",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libseccomp",
			-- newuidmap and newgidmap, for machines without root
			"zoi:@core/shadow",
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
		tar -xf "virtiofsd-$VER.crate"
		export CARGO_HOME="$PWD/cargo-home"
		cd "virtiofsd-$VER"
		sed -i 's|/usr/libexec/|/usr/lib/|' 50-virtiofsd.json
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "virtiofsd-$VER"
		cargo build --frozen --release --no-default-features --features seccomp,postcopy
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "virtiofsd-$VER"
		install -Dm755 target/release/virtiofsd -t "$ROOT/usr/lib"
		install -Dm644 50-virtiofsd.json -t "$ROOT/usr/share/qemu/vhost-user"
		install -Dm644 README.md doc/*.md -t "$ROOT/usr/share/doc/virtiofsd"
	]],
		opts
	)
	zlicense("virtiofsd-" .. version .. "/LICENSE-APACHE")
	zlicense("virtiofsd-" .. version .. "/LICENSE-BSD-3-Clause")
end

function test()
	-- Upstream's tests, then the program at the path libvirt reads.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "virtiofsd-$VER" && cargo test --frozen --release --no-default-features --features seccomp,postcopy)
		grep -q '"binary": "/usr/lib/virtiofsd"' "$ROOT/usr/share/qemu/vhost-user/50-virtiofsd.json"
		"$ROOT/usr/lib/virtiofsd" --version | grep -qF "$VER"
		"$ROOT/usr/lib/virtiofsd" --print-capabilities | grep -q '"type": "fs"'
	]],
		opts
	)
	return true
end
