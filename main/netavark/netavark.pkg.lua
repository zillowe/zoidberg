local version = ZOI.VERSION or "2.1.0"
-- Upstream publishes no source tarball or signature (only a vendored-crates
-- archive). This is GitHub's archive of the v2.1.0 tag, pinned by hash; it
-- matches Fedora's sources and Alpine Linux's APKBUILD (sha512). The crates
-- come from crates.io, locked by Cargo.lock.
local sha512 =
	"d1fdfa398415e07fe9a653bcf92f74a6ebb0549f86240d2042af9874ce5135e9aecb16c54359ec3a0d600ce546f96901ea276da3a3379ebbe87faeed6bef9068"

-- netavark, podman's network stack (bridges, port forwarding and firewall
-- rules for containers), as Arch Linux builds it: the program in
-- /usr/lib/podman, its manual pages (go-md2man), and the DHCP proxy and
-- firewall reload units. aardvark-dns answers the containers' DNS.
-- Firewall rules go through nftables (the default since netavark 1.13).

metadata({
	name = "netavark",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Container network stack",
	website = "https://github.com/containers/netavark",
	git = "https://github.com/containers/netavark",
	-- As Fedora: netavark is Apache-2.0; the crates linked in add BSD-3-Clause
	-- and MIT.
	license = "Apache-2.0 AND BSD-3-Clause AND MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Containers Organization",
		website = "https://github.com/containers/netavark",
	},
	provides = { "container-network-stack" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "netavark", pacman = "netavark", apt = "netavark" },
	},
	tags = { "rust", "containers", "networking" },
	sources = {
		{
			url = "https://github.com/containers/netavark/archive/v" .. version .. "/netavark-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/rust",
					"zoi:@main/go-md2man",
					"zoi:@main/protobuf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/nftables",
			"zoi:@main/aardvark-dns",
		},
	},
})

local src = "netavark-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }
local cargo_env = [[
	export CARGO_HOME="$PWD/cargo-home"
	export PROTOC=/usr/bin/protoc
]]

function prepare()
	cmd(
		cargo_env .. [[
		cd "$SRC"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		# The unit files' .in templates, filled in by hand as Arch Linux does
		# (upstream's Makefile is not used).
		for in_file in contrib/systemd/system/*.in; do
			sed "s|@@NETAVARK@@|/usr/lib/podman/netavark|" "$in_file" > "${in_file%.in}"
		done
	]],
		opts
	)
end

function build()
	cmd(
		cargo_env .. [[
		cd "$SRC"
		make -C docs
		cargo build --frozen --release
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "$SRC"
		install -Dm755 target/release/netavark -t "$ROOT/usr/lib/podman/"
		install -Dm644 contrib/systemd/system/*.service contrib/systemd/system/*.socket -t "$ROOT/usr/lib/systemd/system/"
		install -Dm644 README.md -t "$ROOT/usr/share/doc/netavark/"
	]],
		opts
	)
	zman(src .. "/docs/netavark.1")
	zman(src .. "/docs/netavark-firewalld.7")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (as Arch Linux's check()); the integration tests
	-- need root and network namespaces. Then the staged program.
	cmd(
		cargo_env .. [[
		cd "$SRC"
		cargo test --frozen
		"$ROOT/usr/lib/podman/netavark" --version | grep -qF "netavark $VER"
		test -f "$ROOT/usr/lib/systemd/system/netavark-dhcp-proxy.socket"
		! grep -q '@@' "$ROOT"/usr/lib/systemd/system/netavark-*.service
	]],
		opts
	)
	return true
end
