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
--   sandbox:  programs Firejail has a profile for start in its sandbox
--             (members of the firejail group only)
--   outgoing: only programs started with proxify reach the internet: the
--             others are refused by a firewall table of its own
--             (parlex-outgoing.service) and Glider lets proxify's through
--             (parlex-proxy.service)
--   audit:    rules for the audit log: accounts, drivers, what starts with
--             the computer, administrators in other users' files
--   notify:   desktop notifications for what was refused, failed or found
--   checkup:  a weekly look for mistakes that weaken the system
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
	sub_packages = {
		"kernel",
		"network",
		"firewall",
		"usbguard",
		"sandbox",
		"outgoing",
		"audit",
		"notify",
		"checkup",
	},
	main_subs = { "kernel" },
	sub_bins = {
		outgoing = { "proxify" },
		checkup = { "parlex-checkup" },
	},
	sub_backup = {
		audit = { "${usrroot}/etc/audit/rules.d/60-parlex.rules" },
	},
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
			"zoi:@core/python",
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
			sandbox = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@main/firejail",
				},
			},
			outgoing = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/nftables",
					"zoi:@core/systemd",
					"zoi:@main/glider",
				},
			},
			audit = {
				required = {
					"zoi:@core/audit",
					"zoi:@core/audit:rules",
				},
			},
			notify = {
				required = {
					"zoi:@core/python",
					"zoi:@core/systemd",
					"zoi:@main/libnotify",
				},
			},
			checkup = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/grep",
					"zoi:@core/systemd",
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

-- Links the programs that are there already; hooks/ sees to later ones.
local sandbox_add = [=[
if [ -x /usr/lib/parlex/sandbox-links ]; then
	/usr/lib/parlex/sandbox-links
fi
]=]

-- Without its hook, nothing would take the links away.
local sandbox_remove = [=[
if [ ! -e /usr/lib/parlex/sandbox-links ]; then
	for link in /usr/local/bin/*; do
		if [ -L "$link" ] && [ "$(readlink "$link")" = /usr/bin/firejail ]; then
			rm -f "$link"
		fi
	done
fi
]=]

hooks({
	post_install = { firewall_add, sandbox_add },
	post_remove = { firewall_remove, sandbox_remove },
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
	sandbox = {
		{ "sandbox-links", "usr/lib/parlex/sandbox-links", "755" },
	},
	outgoing = {
		{ "proxify", "usr/bin/proxify", "755" },
		{ "outgoing.nft", "usr/lib/parlex/outgoing.nft", "644" },
		{ "outgoing.service", "usr/lib/systemd/system/parlex-outgoing.service", "644" },
		{ "proxy.service", "usr/lib/systemd/system/parlex-proxy.service", "644" },
		{ "outgoing.sysusers", "usr/lib/sysusers.d/parlex-outgoing.conf", "644" },
		{ "outgoing.tmpfiles", "usr/lib/tmpfiles.d/parlex-outgoing.conf", "644" },
		{ "outgoing-networkmanager.conf", "usr/lib/NetworkManager/conf.d/60-parlex-outgoing.conf", "644" },
		-- Services that download: Zoi's daemon (the software centers use
		-- it), firmware updates and Flatpak's system-wide installations.
		{ "outgoing-client.conf", "usr/lib/systemd/system/zoid.service.d/60-parlex-outgoing.conf", "644" },
		{ "outgoing-client.conf", "usr/lib/systemd/system/fwupd.service.d/60-parlex-outgoing.conf", "644" },
		{ "outgoing-client.conf", "usr/lib/systemd/system/fwupd-refresh.service.d/60-parlex-outgoing.conf", "644" },
		{
			"outgoing-client.conf",
			"usr/lib/systemd/system/flatpak-system-helper.service.d/60-parlex-outgoing.conf",
			"644",
		},
	},
	audit = {
		{ "audit.rules", "etc/audit/rules.d/60-parlex.rules", "640" },
	},
	notify = {
		{ "notify", "usr/lib/parlex/notify", "755" },
		{ "notify.service", "usr/lib/systemd/user/parlex-notify.service", "644" },
	},
	checkup = {
		{ "checkup", "usr/bin/parlex-checkup", "755" },
		{ "checkup.service", "usr/lib/systemd/system/parlex-checkup.service", "644" },
		{ "checkup.timer", "usr/lib/systemd/system/parlex-checkup.timer", "644" },
	},
}

function package(args)
	local sub = (args and args.sub) or "kernel"
	for _, file in ipairs(contents[sub]) do
		sh.run(
			[[install -Dm"$MODE" "$PKGLUADIR/files/$FROM" "$ROOT/$TO"]],
			{ MODE = file[3], FROM = file[1], TO = file[2] }
		)
	end
	if sub == "sandbox" then
		zcp("${pkgluadir}/hooks/sandbox.hook.yaml", "${pkgstore}/hooks/sandbox.hook.yaml")
	elseif sub == "notify" then
		-- Every desktop session has it.
		sh.run([[
			install -d "$ROOT/usr/lib/systemd/user/graphical-session.target.wants"
			ln -s ../parlex-notify.service "$ROOT/usr/lib/systemd/user/graphical-session.target.wants/"
		]])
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
		sandbox = [[
			bash -n "$ROOT/usr/lib/parlex/sandbox-links"
		]],
		outgoing = [[
			test "$("$ROOT/usr/bin/proxify" sh -c 'echo "$https_proxy"')" = http://127.0.0.1:8080
			! "$ROOT/usr/bin/proxify" 2>/dev/null
			grep -q 'policy drop;' "$ROOT/usr/lib/parlex/outgoing.nft"
		]],
		-- Every rule has a key, and none is a watch (-w), which is slower.
		audit = [[
			! grep -Evq '^(#.*|-a always,exit .* -F key=parlex-[a-z]+)?$' "$ROOT/etc/audit/rules.d/60-parlex.rules"
		]],
		-- What it makes of the journal's entries.
		notify = [[
			python3 - "$ROOT/usr/lib/parlex/notify" <<'EOF'
import sys
notify = {"__name__": "notify"}
exec(compile(open(sys.argv[1]).read(), sys.argv[1], "exec"), notify)
def title(**record):
    event = notify["describe"](record)
    return event and event[:2]
blocked = "parlex-outgoing blocked: IN= OUT=eth0 SRC=10.0.0.2 DST={} PROTO=TCP SPT=1 DPT=443 UID=1000"
assert title(_TRANSPORT="kernel", MESSAGE=blocked.format("1.2.3.4")) == (
    "Outgoing connection blocked", "1.2.3.4 port 443")
assert title(_TRANSPORT="kernel", MESSAGE=blocked.format("224.0.0.251")) is None
# Only the kernel's word counts.
assert title(_TRANSPORT="stdout", MESSAGE=blocked.format("1.2.3.4")) is None
assert title(_TRANSPORT="audit", MESSAGE='SYSCALL arch=c000003e uid=0 exe="/usr/bin/cat" key="parlex-home"')[1] == "/usr/bin/cat"
assert title(_TRANSPORT="audit", MESSAGE='AVC avc:  denied  { read } for  pid=1 comm="x" name="shadow"') == (
    "SELinux refused a program", "x: read shadow")
assert title(_TRANSPORT="audit", MESSAGE='AVC apparmor="DENIED" operation="open" profile="p" name="/etc/shadow"') == (
    "AppArmor refused a program", "p: open /etc/shadow")
assert title(SYSLOG_IDENTIFIER="parlex-checkup", PRIORITY="6", MESSAGE="Nothing found") is None
EOF
		]],
		checkup = [[
			bash -n "$ROOT/usr/bin/parlex-checkup"
			test -f "$ROOT/usr/lib/systemd/system/parlex-checkup.timer"
		]],
	}
	sh.run(checks[(args and args.sub) or "kernel"])
	return true
end
