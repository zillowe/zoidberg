local version = ZOI.VERSION or "2026.12"
local sh = REQUIRE("sh")

-- Stricter settings for Parlex Linux, each a sub-package to add on its own.
-- The Parlex Linux installers offer them on their privacy and security page
-- (`hardening` in the distribution's file), and each can be installed or
-- removed later: `zoi install @main/parlex/hardening:kernel`.
--   kernel:   stricter sysctl settings, rarely needed drivers with a
--             history of holes left out, and no memory dumps of crashes
--   network:  a new hardware address for every connection, and the
--             computer's name not sent (NetworkManager)
--   firewall: firewalld lets nothing in: its own zone, made the default
--   usbguard: USBGuard, which blocks USB devices that were not plugged in
--             at its first start (parlex-usbguard-policy.service)
-- What every installation gets is in @core/filesystem's sysctl file,
-- @core/networkmanager and @core/iwd.

metadata({
	name = "hardening",
	repo = "main/parlex",
	version = version,
	revision = "1",
	description = "Stricter security and privacy settings for Parlex Linux",
	website = "https://zillowe.qzz.io/docs/parlex/linux",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_packages = { "kernel", "network", "firewall", "usbguard" },
	main_subs = { "kernel" },
	tags = { "parlex", "security", "privacy", "hardening", "configuration" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/kmod",
			"zoi:@core/systemd",
			"zoi:@main/firewalld",
		},
	},
	runtime = {
		sub_packages = {
			kernel = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/kmod",
					"zoi:@core/systemd",
				},
			},
			network = {
				required = {
					"zoi:@core/networkmanager",
				},
			},
			firewall = {
				required = {
					"zoi:@core/grep",
					"zoi:@core/sed",
					"zoi:@main/firewalld",
				},
			},
			usbguard = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/systemd",
					"zoi:@main/usbguard",
				},
			},
		},
	},
})

local zone = "/usr/lib/firewalld/zones/parlex-strict.xml"
local desktop_zone = "/usr/lib/firewalld/zones/parlex-desktop.xml"

-- Makes the strict zone firewalld's default, unless an administrator chose
-- another one than firewalld's or the desktops' (@main/parlex/desktop).
local firewall_add = [=[
c=/etc/firewalld/firewalld.conf
if [ -e ]=] .. zone .. [=[ ] && [ -f "$c" ]; then
	sed -i -E 's/^DefaultZone=(public|parlex-desktop)$/DefaultZone=parlex-strict/' "$c"
fi
]=]

-- Puts the former default back once the zone is removed.
local firewall_remove = [=[
c=/etc/firewalld/firewalld.conf
if [ ! -e ]=] .. zone .. [=[ ] && [ -f "$c" ] && grep -qx 'DefaultZone=parlex-strict' "$c"; then
	zone=public
	[ ! -e ]=] .. desktop_zone .. [=[ ] || zone=parlex-desktop
	sed -i "s/^DefaultZone=parlex-strict$/DefaultZone=$zone/" "$c"
fi
]=]

hooks({
	post_install = { firewall_add },
	post_remove = { firewall_remove },
})

-- Each sub-package's files: { file here, where it goes, mode }.
local contents = {
	kernel = {
		{ "kernel.sysctl", "usr/lib/sysctl.d/60-parlex-hardening.conf", "644" },
		{ "kernel.modprobe", "usr/lib/modprobe.d/60-parlex-hardening.conf", "644" },
		{ "kernel.coredump", "usr/lib/systemd/coredump.conf.d/60-parlex-hardening.conf", "644" },
	},
	network = {
		{ "network.conf", "usr/lib/NetworkManager/conf.d/60-parlex-hardening.conf", "644" },
	},
	firewall = {
		{ "firewall.xml", "usr/lib/firewalld/zones/parlex-strict.xml", "644" },
	},
	usbguard = {
		{ "usbguard-policy", "usr/lib/parlex/usbguard-policy", "755" },
		{ "usbguard-policy.service", "usr/lib/systemd/system/parlex-usbguard-policy.service", "644" },
		{ "usbguard.conf", "usr/lib/systemd/system/usbguard.service.d/60-parlex-policy.conf", "644" },
	},
}

function package(args)
	for _, file in ipairs(contents[(args and args.sub) or "kernel"]) do
		sh.run(
			[[install -Dm"$MODE" "$PKGLUADIR/files/$FROM" "$ROOT/$TO"]],
			{ MODE = file[3], FROM = file[1], TO = file[2] }
		)
	end
end

function test(args)
	local checks = {
		-- Only settings systemd-sysctl reads, and drivers that modprobe
		-- would not load.
		kernel = [[
			! grep -Evq '^(#.*|[a-z0-9_.]+ = [0-9]+)?$' "$ROOT/usr/lib/sysctl.d/60-parlex-hardening.conf"
			! grep -Evq '^(#.*|install [a-z0-9_]+ /usr/bin/false)?$' "$ROOT/usr/lib/modprobe.d/60-parlex-hardening.conf"
			modprobe -C "$ROOT/usr/lib/modprobe.d" -c | grep -x 'install sctp /usr/bin/false'
		]],
		network = [[
			grep -qx 'wifi.cloned-mac-address=random' "$ROOT/usr/lib/NetworkManager/conf.d/60-parlex-hardening.conf"
		]],
		-- firewalld takes the zone, which lets nothing but DHCPv6 in.
		firewall = [[
			python3 - "$ROOT/usr/lib/firewalld/zones" <<'EOF'
import sys
from firewall.core.io.zone import zone_reader
zone = zone_reader("parlex-strict.xml", sys.argv[1])
assert zone.services == ["dhcpv6-client"] and not zone.ports, zone.services
assert zone.icmp_blocks == ["echo-request"], zone.icmp_blocks
EOF
		]],
		usbguard = [[
			bash -n "$ROOT/usr/lib/parlex/usbguard-policy"
			grep -qx 'Requires=parlex-usbguard-policy.service' \
				"$ROOT/usr/lib/systemd/system/usbguard.service.d/60-parlex-policy.conf"
			test -x "$ROOT/usr/lib/parlex/usbguard-policy"
		]],
	}
	sh.run(checks[(args and args.sub) or "kernel"])
	return true
end
