local version = ZOI.VERSION or "5.2.5"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Debian took it (its orig
-- tarball); the hash is the sha256 in Debian's
-- python-proton-vpn-api-core_5.2.5-1 .dsc, and the tarball comes from
-- Debian's archive. Upstream signs nothing. Arch Linux has 7.0.0 (which
-- adds Rust services built from a Proton-hosted crate registry), but only
-- with a hash of its git checkout, so this is the latest release with a
-- published archive hash, and the one Debian pairs with the GTK app 4.15.
local sha256 = "b0331d62b49aef3bd2103e36a5caaadddc1e004a1d8ec8ea11e553ec710a772e"

-- Proton VPN's core API for Python, the facade the Proton VPN app
-- (@main/proton-vpn-gtk-app) drives: sessions, server lists, connection
-- states, the kill switch and split tunneling, with the NetworkManager
-- backend (formerly python-proton-vpn-network-manager and its OpenVPN and
-- WireGuard plugins, merged into this package upstream) as Arch Linux's
-- python-proton-vpn-api-core. Connections are made through libnm's
-- introspection data (@core/networkmanager:libs, through PyGObject):
-- WireGuard is built into NetworkManager, and OpenVPN comes from
-- @main/networkmanager-openvpn (its service only, not the GNOME editor
-- plugin, so nothing GNOME is required). The local agent
-- (@main/python/proton-vpn-local-agent) talks to the VPN servers.
-- Upstream's unit tests run in test() against the staged package.

metadata({
	name = "proton-vpn-api-core",
	repo = "main/python",
	version = version,
	revision = "1",
	description = "Proton VPN core API, with the NetworkManager backend",
	website = "https://github.com/ProtonVPN/python-proton-vpn-api-core",
	git = "https://github.com/ProtonVPN/python-proton-vpn-api-core",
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
			pacman = "python-proton-vpn-api-core",
			apt = "python3-proton-vpn-api-core",
		},
	},
	tags = { "python", "library", "proton", "vpn", "networkmanager" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/p/python-proton-vpn-api-core/python-proton-vpn-api-core_"
					.. version
					.. ".orig.tar.gz",
				"https://github.com/ProtonVPN/python-proton-vpn-api-core/archive/v"
					.. version
					.. "/python-proton-vpn-api-core-"
					.. version
					.. ".tar.gz",
			},
			name = "python-proton-vpn-api-core-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/networkmanager",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@main/python/distro",
			"zoi:@main/python/fido2",
			"zoi:@main/python/proton-core",
			"zoi:@main/python/proton-vpn-local-agent",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/pynacl",
			"zoi:@main/python/sentry-sdk",
			"zoi:@core/python/pytest",
			"zoi:@core/python/pytest-asyncio",
			"zoi:@core/python/pyyaml",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/networkmanager",
			"zoi:@core/networkmanager:libs",
			"zoi:@core/python",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@main/networkmanager-openvpn",
			"zoi:@main/python/distro",
			"zoi:@main/python/fido2",
			"zoi:@main/python/proton-core",
			"zoi:@main/python/proton-vpn-local-agent",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/pynacl",
			"zoi:@main/python/sentry-sdk",
		},
	},
})

local src = "python-proton-vpn-api-core-" .. version

function prepare()
	once.run("prepared", function()
		-- Debian's copy unpacks into ProtonVPN-<name>-<commit>. The patch
		-- replaces a call sentry-sdk 3 no longer has, without which no error
		-- report could be sent.
		sh.run([[
			[ -d "$SRC" ] || mv ProtonVPN-*/ "$SRC"
			patch -Np1 -d "$SRC" -i "$PKGLUADIR/patches/0001-usage-Use-the-isolation-scope-of-sentry-sdk.patch"
		]], { SRC = src })
	end)
end

function build()
	python.build(src)
end

function package()
	python.install(src)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package, from a copy of the
	-- tests (so the source tree's proton namespace does not shadow the
	-- staged one), then its kill switch plugins and the NetworkManager
	-- backend's protocols are found through proton-core's loader.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && mkdir upstream-tests && cp -r "$SRC/tests" upstream-tests/tests
		export HOME="$(mktemp -d)" XDG_RUNTIME_DIR="$(mktemp -d)"
		(cd upstream-tests && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests)
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version, entry_points
assert version('proton-vpn-api-core') == sys.argv[1], version('proton-vpn-api-core')
names = {e.name for e in entry_points(group='proton_loader_killswitch')}
assert {'default', 'wireguard'} <= names, names
import gi
gi.require_version('NM', '1.0')
from gi.repository import NM
from proton.vpn.backend.networkmanager.protocol.openvpn import OpenVPNUDP, OpenVPNTCP
from proton.vpn.backend.networkmanager.protocol.wireguard import Wireguard
from proton.vpn.core.api import ProtonVPNAPI
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
