local version = ZOI.VERSION or "1.6.3"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag of local-agent-rs, as Debian took it
-- (its orig tarball); the hash is the sha256 in Debian's
-- python-proton-vpn-local-agent_1.6.3-2 .dsc, and the tarball comes from
-- Debian's archive. Upstream signs nothing (Arch Linux builds the same
-- tag from git). The crates are fetched by prepare(), pinned by the
-- Cargo.lock in the tarball (crates.io's checksums).
local sha256 = "2558807482dcd56c1fb35535698292f1198706bf9f9286c9afd0ad4c8567081c"

-- Proton VPN's local agent, the TLS control channel to the VPN server
-- (NetShield, port forwarding, connection features), written in Rust and
-- exposed to Python with PyO3 (stable ABI, abi3) as
-- proton.vpn.local_agent, as Arch Linux's python-proton-vpn-local-agent:
-- the release build of the python-proton-vpn-local-agent crate with all
-- its features, installed as Arch Linux does (no wheel: the shared library
-- goes into the proton.vpn namespace package directly). TLS is rustls,
-- with aws-lc-rs (built with CMake) as its crypto provider, as upstream's
-- lock file has it. Upstream's Rust tests run in test() (Arch Linux's
-- check()).

metadata({
	name = "proton-vpn-local-agent",
	repo = "main/python",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Proton VPN local agent written in Rust",
	website = "https://github.com/ProtonVPN/local-agent-rs",
	git = "https://github.com/ProtonVPN/local-agent-rs",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Proton AG",
		website = "https://proton.me/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		hints = {
			pacman = "python-proton-vpn-local-agent",
			apt = "python3-proton-vpn-local-agent",
		},
	},
	tags = { "python", "rust", "library", "proton", "vpn" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/p/python-proton-vpn-local-agent/python-proton-vpn-local-agent_"
					.. version
					.. ".orig.tar.gz",
				"https://github.com/ProtonVPN/local-agent-rs/archive/"
					.. version
					.. "/local-agent-rs-"
					.. version
					.. ".tar.gz",
			},
			name = "local-agent-rs-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- aws-lc-sys (rustls' crypto provider) builds AWS-LC with
					-- CMake and the C compiler.
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/python",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/python",
		},
	},
})

local src = "local-agent-rs-" .. version
local crate = src .. "/python-proton-vpn-local-agent"

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$CRATE"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		{ CRATE = crate }
	)
end

function build()
	sh.run(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "$CRATE"
		cargo build --frozen --release --all-features
	]],
		{ CRATE = crate }
	)
end

function package()
	-- The interpreter's own platlib under /usr (site-packages of the
	-- packaged Python), as Arch Linux installs it.
	sh.run(
		[[
		site="$(python3 -c 'import sysconfig; print(sysconfig.get_path("platlib", vars={"platbase": "/usr", "base": "/usr"}))')"
		install -Dm755 "$CRATE/target/release/libpython_proton_vpn_local_agent.so" \
			"$ROOT$site/proton/vpn/local_agent.abi3.so"
	]],
		{ CRATE = crate }
	)
	-- The repository has no license file or notice; Debian's copyright file
	-- and Arch Linux record it as GPL 3 or later, as Proton's other Linux
	-- VPN components are. That statement is installed as its license.
	sh.run([[
		cat > proton-local-agent-license.txt <<'EOF'
local-agent-rs (Proton VPN local agent), Copyright (c) 2023-2024 Proton AG.

The upstream repository (https://github.com/ProtonVPN/local-agent-rs) ships
no license file. Debian (debian/copyright of python-proton-vpn-local-agent)
and Arch Linux distribute it under the GNU General Public License, version 3
or (at your option) any later version, as Proton's other Linux VPN
components: https://www.gnu.org/licenses/gpl-3.0.html
EOF
	]])
	zlicense("proton-local-agent-license.txt")
end

function test()
	-- Upstream's Rust tests (Arch Linux's check()), then the staged module
	-- imported through the proton.vpn namespace: its agent classes and
	-- errors are there.
	sh.run(
		[=[
		export CARGO_HOME="$PWD/cargo-home"
		(cd "$CRATE" && cargo test --frozen --all-features)
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		test -f "$site/proton/vpn/local_agent.abi3.so"
		PYTHONPATH="$site" python3 -P - <<'PY'
from proton.vpn import local_agent
for name in ('AgentConnector', 'AgentConnection', 'AgentFeatures', 'State', 'Status', 'LocalAgentError'):
    assert hasattr(local_agent, name), name
PY
	]=],
		{ CRATE = crate }
	)
	return true
end
