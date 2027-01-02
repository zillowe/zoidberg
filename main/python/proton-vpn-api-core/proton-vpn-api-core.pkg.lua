local version = ZOI.VERSION or "7.0.0"
local once = REQUIRE("once")
local python = REQUIRE("python")
local sh = REQUIRE("sh")
-- GitHub's archive of the release's tag, pinned by hash. Upstream signs
-- nothing.
local sha256 = "0114743a62766c64b3451245cc257930ac561dd54dd1a08e4c9a354be9ca2be0"
-- ProTUN, Proton's WireGuard implementation, which upstream has as a git
-- submodule at a commit that is not public. As Arch Linux, this is the
-- public release that commit belongs to.
local protun_version = "2.2.1"
local protun_sha256 = "4bf7eab3255332ffd97e1906a79d048fddb0d1bc40b6caefb899de9106e322cc"

-- Proton VPN's core API for Python, the facade the Proton VPN app
-- (@main/proton-vpn-gtk-app) drives: sessions, server lists, connection
-- states, the kill switch and split tunneling, with the NetworkManager
-- backend (formerly python-proton-vpn-network-manager and its OpenVPN and
-- WireGuard plugins, merged into this package upstream) as Arch Linux's
-- python-proton-vpn-api-core. Connections are made through libnm's
-- introspection data (@core/networkmanager:libs, through PyGObject):
-- WireGuard is built into NetworkManager, and OpenVPN comes from
-- @core/networkmanager/openvpn (its service only, not the GNOME editor
-- plugin, so nothing GNOME is required).
--
-- Its Rust part, as Arch Linux builds it: proton.vpn.platform (the local
-- agent, which talks to the VPN servers, and ProTUN's settings), a
-- NetworkManager service for the ProTUN protocol, and a D-Bus service for
-- the kill switch (nftables), which D-Bus starts as root. Its boot unit is
-- installed disabled; the service enables it for the permanent kill switch.
-- The crates come from crates.io and Proton's own registry, pinned by
-- Cargo.lock.
--
-- patches/: 0001 replaces a call sentry-sdk 3 no longer has, without which
-- no error report could be sent. 0002 turns off by default what upstream
-- sends to Proton unless it is turned off: anonymous crash reports and usage
-- statistics (telemetry). Nothing is sent before somebody turns them on in
-- the app's settings, and a saved choice is kept. 0003 is Arch Linux's fix
-- for NetworkManager calling the ProTUN service before it answers.
-- Upstream's unit tests run in test() against the staged package.

metadata({
	name = "proton-vpn-api-core",
	repo = "main/python",
	version = version,
	revision = "1",
	-- The local agent is part of this package now.
	replaces = { "@main/python/proton-vpn-local-agent<=1.6.3" },
	debug = { sub_package = true },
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
			url = "https://github.com/ProtonVPN/python-proton-vpn-api-core/archive/v"
				.. version
				.. "/python-proton-vpn-api-core-"
				.. version
				.. ".tar.gz",
			name = "python-proton-vpn-api-core-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
		{
			url = "https://github.com/ProtonVPN/protun/archive/refs/tags/v"
				.. protun_version
				.. "/protun-"
				.. protun_version
				.. ".tar.gz",
			name = "protun-" .. protun_version .. ".tar.gz",
			sha256 = protun_sha256,
		},
	},
})

-- D-Bus cannot start the new kill switch service while an old one runs (as
-- upstream's packages do).
local stop_kill_switch = "pkill -f '^/usr/lib/proton-vpn-kill-switch-service' || true"
hooks({
	post_upgrade = { stop_kill_switch },
	post_remove = { stop_kill_switch },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/libmnl",
					"zoi:@core/libnftnl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/rust",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/libmnl",
			"zoi:@core/libnftnl",
			"zoi:@core/networkmanager",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@main/python/dbus-fast",
			"zoi:@main/python/distro",
			"zoi:@main/python/fido2",
			"zoi:@main/python/proton-core",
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
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/gobject-introspection:runtime",
			"zoi:@core/libmnl",
			"zoi:@core/libnftnl",
			"zoi:@core/networkmanager",
			"zoi:@core/networkmanager:libs",
			"zoi:@core/python",
			"zoi:@core/python/cryptography",
			"zoi:@core/python/jinja2",
			"zoi:@core/python/packaging",
			"zoi:@core/networkmanager/openvpn",
			"zoi:@main/python/dbus-fast",
			"zoi:@main/python/distro",
			"zoi:@main/python/fido2",
			"zoi:@main/python/proton-core",
			"zoi:@main/python/pycairo",
			"zoi:@main/python/pygobject",
			"zoi:@main/python/pynacl",
			"zoi:@main/python/sentry-sdk",
		},
		optional = {
			"zoi:@core/polkit:turn off a kill switch that another user turned on",
		},
	},
})

local src = "python-proton-vpn-api-core-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[
			rm -rf "$SRC/dependencies/protun"
			mkdir -p "$SRC/dependencies"
			mv "$PROTUN" "$SRC/dependencies/protun"
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -Np1 -d "$SRC" -i "$p"
			done
			cd "$SRC"
			# As Arch Linux: the helpers are in /usr/lib, and no systemd unit
			# belongs to the ProTUN service.
			sed -i 's|/usr/libexec/|/usr/lib/|' proton/vpn/killswitch/disabler.py \
				resources/me.proton.vpn.kill-switch.disable.policy \
				resources/proton-vpn-kill-switch.dbus-service \
				resources/proton-vpn-kill-switch-boot.service
			sed -i -e '/^SystemdService=/d' -e 's|^program=.*|program=/usr/lib/nm-protun-service|' \
				resources/nm-protun.name
			grep -qx 'program=/usr/lib/nm-protun-service' resources/nm-protun.name
			if grep -rn '/usr/libexec' proton src resources; then exit 1; fi
			# The crates Cargo.lock names, so the build runs offline.
			export CARGO_HOME="$PWD/cargo-home"
			cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
		]], { SRC = src, PROTUN = "protun-" .. protun_version })
	end)
end

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			export CARGO_HOME="$PWD/cargo-home"
			cargo build --release --frozen --lib \
				--bin nm-protun-service --bin proton-vpn-kill-switch-service \
				--features protun,python,core,local_agent,kill_switch,telemetry
			install -Dm755 target/release/libproton_vpn_platform.so proton/vpn/platform.abi3.so
		]], { SRC = src })
		python.build(src)
	end)
end

function package()
	python.install(src)
	sh.run([[
		cd "$SRC"
		install -Dm755 target/release/nm-protun-service target/release/proton-vpn-kill-switch-service \
			resources/proton-vpn-disable-kill-switch -t "$ROOT/usr/lib"
		install -Dm644 resources/nm-protun-service.conf -t "$ROOT/usr/share/dbus-1/system.d"
		install -Dm644 resources/proton-vpn-kill-switch.conf \
			"$ROOT/usr/share/dbus-1/system.d/me.proton.vpn.kill_switch.conf"
		install -Dm644 resources/proton-vpn-kill-switch.dbus-service \
			"$ROOT/usr/share/dbus-1/system-services/me.proton.vpn.kill_switch.service"
		install -Dm644 resources/me.proton.vpn.kill-switch.disable.policy \
			-t "$ROOT/usr/share/polkit-1/actions"
		install -Dm644 resources/proton-vpn-kill-switch-boot.service \
			-t "$ROOT/usr/lib/systemd/system"
		install -Dm644 resources/nm-protun.name -t "$ROOT/usr/lib/NetworkManager/VPN"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests against the staged package, from a copy (so the
	-- source tree's proton namespace does not shadow the staged one), then
	-- the NetworkManager backend's protocols and the privacy defaults.
	sh.run(
		[=[
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		rm -rf upstream-tests && mkdir upstream-tests
		cp -r "$SRC/tests" "$SRC/resources" upstream-tests/
		# The helpers' place, as prepare() sets it.
		grep -rl /usr/libexec/ upstream-tests/tests | xargs sed -i 's|/usr/libexec/|/usr/lib/|g'
		export HOME="$(mktemp -d)" XDG_RUNTIME_DIR="$(mktemp -d)"
		(cd upstream-tests && PYTHONPATH="$site" python3 -P -m pytest -q -p no:cacheprovider \
			--override-ini="addopts=" tests/python)
		for f in nm-protun-service proton-vpn-kill-switch-service proton-vpn-disable-kill-switch; do
			test -x "$ROOT/usr/lib/$f"
		done
		PYTHONPATH="$site" python3 -P - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('proton-vpn-api-core') == sys.argv[1], version('proton-vpn-api-core')
import gi
gi.require_version('NM', '1.0')
from gi.repository import NM
from proton.vpn.backend.networkmanager.protocol.openvpn import OpenVPNUDP, OpenVPNTCP
from proton.vpn.backend.networkmanager.protocol.wireguard import Wireguard
from proton.vpn.backend.networkmanager.protocol.protun.protun import Protun
from proton.vpn.platform import core, local_agent, protun
from proton.vpn.core.api import ProtonVPNAPI

# Crash reports and telemetry: off by default and before the settings are
# read, on once the user turns them on, and a saved choice is kept.
import asyncio
from types import SimpleNamespace
from unittest.mock import AsyncMock, Mock
from proton.vpn.core.session_holder import ClientTypeMetadata
from proton.vpn.core.settings import Settings, SettingsPersistence
from proton.vpn.core.usage import UsageReporting
from proton.vpn.platform.telemetry import TelemetryEvents
for name in ('anonymous_crash_reports', 'telemetry'):
    for tier in (0, 2):
        settings = Settings.from_dict({})
        settings.set_defaults(tier)
        assert getattr(settings, name) is False, name
    for choice in (True, False):
        assert getattr(Settings.from_dict({name: choice}), name) is choice, name

async def reports():
    sent = []
    usage = UsageReporting(ClientTypeMetadata('test', '1.0.0'))
    telemetry = Mock(wraps=TelemetryEvents(10))
    api = object.__new__(ProtonVPNAPI)
    api._usage_reporting = usage
    api._telemetry_events = telemetry
    api._session_holder = Mock(user_tier=None)
    api._registry = ProtonVPNAPI.create_registry()
    api._settings_persistence = SettingsPersistence(Mock(load=Mock(return_value=None)))
    api._vpn_connector = AsyncMock()
    usage.report_error(ValueError('before the settings are read'))
    assert usage._capture_exception is None, 'sentry was started'
    settings = await api.load_settings()
    usage.report_error(ValueError('with the default settings'))
    assert not usage.enabled and usage._capture_exception is None, 'sentry was started'
    telemetry.enable.assert_called_once_with(False)
    # In place of sentry's, so that this test sends nothing.
    usage._capture_exception = sent.append
    settings.anonymous_crash_reports = True
    settings.telemetry = True
    await api.save_settings(settings)
    telemetry.enable.assert_called_with(True)
    usage.report_error('on')
    settings.anonymous_crash_reports = False
    settings.telemetry = False
    await api.save_settings(settings)
    telemetry.enable.assert_called_with(False)
    usage.report_error('off again')
    assert sent == ['on'], sent
asyncio.run(reports())
PY
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
