local version = ZOI.VERSION or "12.10.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). It is also checked against its signature, made with the release
-- key libvirt.org lists (Jiří Denemark).
local sha512 =
	"ebae5ce4534e58113d2586ab33f15bb080f7691b27084e115fbc4a293fe0a5769d5f4644279375135450bbfa3513ad0e2d3926a186317b0554bfe3c6e0aac8f4"
local signing_keys = { "453B65310595562855471199CA68BE8010084C9C" }

-- libvirt, which virt-manager and virsh manage virtual machines through,
-- built and split as Fedora's: one daemon for each kind of thing (machines,
-- networks, storage, ...), which systemd starts when something connects to
-- its socket and which exits after two minutes without work. Fedora's
-- monolithic libvirtd is not built.
--   main:              everything a computer needs to run machines with KVM
--                      (Fedora's libvirt-daemon-kvm and libvirt-client)
--   libs:              the libraries and what they read
--   client:            virsh and the validation tools; enough to manage
--                      another computer's machines
--   client-qemu:       virt-qemu-qmp-proxy, virt-qemu-sev-validate
--   common:            what all daemons need: groups, polkit, helpers,
--                      virt-admin, virt-host-validate, and
--                      libvirt-guests.service, which suspends or shuts down
--                      the machines with the computer when enabled
--   log, lock, proxy:  virtlogd (the machines' consoles and logs), virtlockd
--                      (locks on disk images), virtproxyd (connections from
--                      other computers, and from clients of libvirtd)
--   driver-*:          a daemon each: qemu, network, nodedev, nwfilter,
--                      interface, secret, storage
--   storage-iscsi-direct: the storage pools QEMU opens with libiscsi
--   config-network:    the network "default" (NAT, 192.168.122.0/24)
--   config-nwfilter:   the predefined packet filters
--   nss:               machines' names as host names (nsswitch.conf)
--   ssh-proxy:         `ssh qemu/<machine>` over vsock
--   dev, docs
--
-- Nothing is enabled: `zoi service enable libvirt` does so, and starts it.
-- The sockets the services name (`Also=`, `Wants=`) come with them.
-- Members of wheel may then manage machines with their own password (polkit's
-- auth_admin_keep), members of the group libvirt without one, as on Fedora.
-- That group is as good as root.
--
-- - QEMU runs as qemu (@core/qemu's user) and, under SELinux, each machine
--   in a domain of its own (sVirt). @core/selinux-policy has the labels for
--   /usr/lib, where Fedora's helpers are in /usr/libexec.
-- - TLS follows the system-wide policy through GnuTLS's defaults, which work
--   without one too (Fedora's @LIBVIRT,SYSTEM needs one).
-- - firewalld gets the zone "libvirt" and the policies for virbr0; the rules
--   are nftables'. The daemons' options are in /etc/conf.d, as Arch Linux.
-- - Not built, for lack of libraries: Ceph, Gluster, nbdkit (libnbd),
--   sanlock, numad, netcf, Hyper-V (openwsman), the Wireshark dissector. Not
--   built by choice: the daemons for LXC, VirtualBox, Xen and Cloud
--   Hypervisor, and AppArmor confinement (Fedora has none either).
-- - patches/fix-dnsmasq-permissions.patch, upstream's as Arch Linux applies
--   it: the default network gave no addresses, as dnsmasq could not read
--   its files.

--- The unit files, configuration, program and manual page of a daemon.
local function daemon(name, sockets, extra)
	local list = {
		"etc/libvirt/" .. name .. ".conf",
		"etc/logrotate.d/" .. name,
		"usr/bin/" .. name,
		"usr/lib/systemd/system/" .. name .. ".service",
		"usr/share/man/man8/" .. name .. ".8*",
	}
	for _, socket in ipairs(sockets) do
		table.insert(list, "usr/lib/systemd/system/" .. name .. socket .. ".socket")
	end
	for _, path in ipairs(extra) do
		table.insert(list, path)
	end
	return list
end

--- A driver's daemon, with the driver.
local function driver(name, module, extra)
	table.insert(extra, "usr/lib/libvirt/connection-driver/libvirt_driver_" .. module .. ".so")
	return daemon(name, { "", "-ro", "-admin" }, extra)
end

-- The files of each sub-package but common, which keeps the rest (as
-- Fedora's %files), and main, which is a set.
local split = {
	libs = {
		"etc/libvirt/libvirt.conf",
		"etc/libvirt/libvirt-admin.conf",
		"usr/lib/libvirt.so.*",
		"usr/lib/libvirt-admin.so.*",
		"usr/lib/libvirt-lxc.so.*",
		"usr/lib/libvirt-qemu.so.*",
		"usr/share/libvirt/cpu_map",
		"usr/share/libvirt/schemas",
		"usr/share/libvirt/test-screenshot.png",
		"usr/share/locale",
	},
	dev = {
		"usr/include",
		"usr/lib/libvirt.so",
		"usr/lib/libvirt-admin.so",
		"usr/lib/libvirt-lxc.so",
		"usr/lib/libvirt-qemu.so",
		"usr/lib/pkgconfig",
		"usr/share/libvirt/api",
	},
	docs = { "usr/share/doc" },
	client = {
		"usr/bin/virsh",
		"usr/bin/virt-pki-query-dn",
		"usr/bin/virt-pki-validate",
		"usr/bin/virt-xml-validate",
		"usr/share/bash-completion/completions/virsh",
		"usr/share/man/man1/virsh.1*",
		"usr/share/man/man1/virt-pki-query-dn.1*",
		"usr/share/man/man1/virt-pki-validate.1*",
		"usr/share/man/man1/virt-xml-validate.1*",
		"usr/share/man/man7",
	},
	["client-qemu"] = {
		"usr/bin/virt-qemu-qmp-proxy",
		"usr/bin/virt-qemu-sev-validate",
		"usr/share/man/man1/virt-qemu-qmp-proxy.1*",
		"usr/share/man/man1/virt-qemu-sev-validate.1*",
	},
	log = daemon("virtlogd", { "", "-admin" }, {}),
	lock = daemon("virtlockd", { "", "-admin" }, { "usr/lib/libvirt/lock-driver/lockd.so" }),
	proxy = daemon("virtproxyd", { "", "-ro", "-admin", "-tcp", "-tls" }, {}),
	["driver-interface"] = driver("virtinterfaced", "interface", {}),
	["driver-network"] = driver("virtnetworkd", "network", {
		"etc/libvirt/network.conf",
		"etc/libvirt/qemu/networks",
		"usr/lib/firewalld",
		"usr/lib/libvirt_leaseshelper",
	}),
	["driver-nodedev"] = driver("virtnodedevd", "nodedev", {}),
	["driver-nwfilter"] = driver("virtnwfilterd", "nwfilter", {
		"etc/libvirt/nwfilter",
		"etc/libvirt/nwfilter.conf",
	}),
	["driver-qemu"] = driver("virtqemud", "qemu", {
		"etc/libvirt/qemu.conf",
		"etc/libvirt/qemu-lockd.conf",
		"etc/libvirt/qemu/autostart",
		"etc/logrotate.d/libvirtd.qemu",
		"usr/bin/virt-qemu-run",
		"usr/share/man/man1/virt-qemu-run.1*",
	}),
	["driver-secret"] = driver("virtsecretd", "secret", {
		"etc/libvirt/secret.conf",
		"etc/libvirt/secrets",
		"usr/lib/systemd/system/virt-secret-init-encryption.service",
	}),
	["driver-storage"] = driver("virtstoraged", "storage", {
		"etc/libvirt/storage",
		"usr/lib/libvirt_parthelper",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_disk.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_fs.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_iscsi.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_logical.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_mpath.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_scsi.so",
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_zfs.so",
	}),
	["storage-iscsi-direct"] = {
		"usr/lib/libvirt/storage-backend/libvirt_storage_backend_iscsi-direct.so",
	},
	["config-network"] = { "usr/share/libvirt/networks" },
	["config-nwfilter"] = { "usr/share/libvirt/nwfilter" },
	nss = { "usr/lib/libnss_libvirt.so.2", "usr/lib/libnss_libvirt_guest.so.2" },
	["ssh-proxy"] = {
		"etc/ssh/ssh_config.d/30-libvirt-ssh-proxy.conf",
		"usr/lib/libvirt-ssh-proxy",
	},
}

local sub_names = {
	"main",
	"libs",
	"client",
	"client-qemu",
	"common",
	"log",
	"lock",
	"proxy",
	"driver-qemu",
	"driver-network",
	"driver-nodedev",
	"driver-nwfilter",
	"driver-interface",
	"driver-secret",
	"driver-storage",
	"storage-iscsi-direct",
	"config-network",
	"config-nwfilter",
	"nss",
	"ssh-proxy",
	"dev",
	"docs",
}

--- For every sub-package, what `split` has below `dir`, after `prefix`.
local function listed(dir, prefix, common)
	local t = {}
	for _, name in ipairs(sub_names) do
		t[name] = {}
		for _, path in ipairs(split[name] or {}) do
			-- A file, not one of etc/libvirt's directories.
			local file = path:sub(1, #dir) == dir and path:sub(#dir + 1)
			if file and (dir ~= "etc/" or file:find("%.conf$") or file:find("^logrotate")) then
				table.insert(t[name], prefix .. file)
			end
		end
	end
	t.common = common
	return t
end

metadata({
	name = "libvirt",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Management of virtual machines, their networks and storage",
	website = "https://libvirt.org/",
	git = "https://gitlab.com/libvirt/libvirt",
	-- libvirt_parthelper links libparted.
	license = "LGPL-2.1-or-later AND GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The libvirt developers",
		website = "https://libvirt.org/",
	},
	sub_packages = sub_names,
	main_subs = { "main" },
	sub_bins = listed("usr/bin/", "", { "virt-admin", "virt-host-validate", "virt-ssh-helper" }),
	sub_provides = {
		main = {},
		libs = { "libvirt.so", "libvirt-admin.so", "libvirt-lxc.so", "libvirt-qemu.so" },
	},
	sub_backup = listed("etc/", "${usrroot}/etc/", { "${usrroot}/etc/sasl2/libvirt.conf" }),
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	sub_compat = {
		libs = {
			libs = { "libvirt.so.0" },
			hints = { dnf = "libvirt-libs", pacman = "libvirt", apt = "libvirt0" },
		},
		client = {
			commands = { "virsh" },
			hints = { dnf = "libvirt-client", pacman = "libvirt", apt = "libvirt-clients" },
		},
	},
	tags = { "c", "daemon", "virtualization", "kvm", "qemu" },
	sources = {
		{
			url = "https://download.libvirt.org/libvirt-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

--- The runtime dependencies of a daemon: what each links, and `extra`.
local function daemon_deps(extra)
	local deps = {
		"zoi:@core/gcc:libgcc",
		"zoi:@core/glib2",
		"zoi:@core/glibc",
		"zoi:@core/systemd",
		"zoi:@main/libvirt:common",
		"zoi:@main/libvirt:libs",
	}
	for _, dep in ipairs(extra) do
		table.insert(deps, dep)
	end
	return deps
end

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/acl:dev",
					"zoi:@core/attr:dev",
					"zoi:@core/audit:dev",
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gnutls",
					"zoi:@core/json-c",
					"zoi:@core/libcap-ng",
					"zoi:@core/libiscsi",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/libpciaccess:dev",
					"zoi:@core/libselinux",
					"zoi:@core/libssh",
					"zoi:@core/libssh2",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/linux/api-headers",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/numactl",
					"zoi:@core/parted",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/polkit",
					"zoi:@core/python",
					-- rst2html5 and rst2man
					"zoi:@core/python/docutils",
					"zoi:@core/readline",
					"zoi:@core/rpcsvc-proto",
					"zoi:@core/systemd",
					"zoi:@core/util-linux:libs",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			-- Fedora's libvirt-daemon-kvm, with the QEMU modules its
			-- qemu-kvm brings that virt-manager's machines use.
			main = {
				required = {
					"zoi:@core/qemu:audio-spice",
					"zoi:@core/qemu:block-curl",
					"zoi:@core/qemu:chardev-spice",
					"zoi:@core/qemu:hw-display-qxl",
					"zoi:@core/qemu:hw-display-virtio",
					"zoi:@core/qemu:hw-display-virtio-gl",
					"zoi:@core/qemu:hw-uefi-vars",
					"zoi:@core/qemu:hw-usb-host",
					"zoi:@core/qemu:hw-usb-redirect",
					"zoi:@core/qemu:system-x86",
					"zoi:@core/qemu:ui-egl-headless",
					"zoi:@core/qemu:ui-spice-core",
					"zoi:@main/libvirt:client",
					"zoi:@main/libvirt:common",
					"zoi:@main/libvirt:config-network",
					"zoi:@main/libvirt:config-nwfilter",
					"zoi:@main/libvirt:driver-interface",
					"zoi:@main/libvirt:driver-network",
					"zoi:@main/libvirt:driver-nodedev",
					"zoi:@main/libvirt:driver-nwfilter",
					"zoi:@main/libvirt:driver-qemu",
					"zoi:@main/libvirt:driver-secret",
					"zoi:@main/libvirt:driver-storage",
					"zoi:@main/libvirt:lock",
					"zoi:@main/libvirt:log",
					"zoi:@main/libvirt:proxy",
					"zoi:@main/libvirt:ssh-proxy",
					-- folders shared with machines
					"zoi:@main/virtiofsd",
				},
				optional = {
					"zoi:@core/qemu:system-aarch64:machines for ARM",
					"zoi:@main/libvirt:nss:machines' names as host names",
					"zoi:@main/libvirt:storage-iscsi-direct:iSCSI disks QEMU opens itself",
				},
			},
			libs = {
				required = {
					"zoi:@core/acl:libs",
					"zoi:@core/attr:libs",
					"zoi:@core/audit:libs",
					"zoi:@core/curl",
					"zoi:@core/cyrus-sasl:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					"zoi:@core/json-c",
					"zoi:@core/libcap-ng",
					"zoi:@core/libnl",
					"zoi:@core/libpcap",
					"zoi:@core/libselinux",
					"zoi:@core/libssh",
					"zoi:@core/libssh2",
					"zoi:@core/libtirpc",
					"zoi:@core/libxml2",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/numactl",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux:libs",
				},
			},
			client = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gnutls",
					-- xmllint, for virt-xml-validate
					"zoi:@core/libxml2",
					"zoi:@core/readline",
					"zoi:@main/libvirt:libs",
				},
				optional = {
					"zoi:@core/bash-completion:for the bash completion",
					"zoi:@core/openssh:for connections to other computers",
				},
			},
			["client-qemu"] = {
				required = {
					"zoi:@core/python",
					"zoi:@core/python/cryptography",
					"zoi:@core/python/lxml",
					"zoi:@main/python/python-libvirt",
				},
			},
			common = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/coreutils",
					"zoi:@core/dbus",
					"zoi:@core/dmidecode",
					-- gettext.sh, for libvirt-guests
					"zoi:@core/gettext",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					-- ip and tc
					"zoi:@core/iproute2",
					"zoi:@core/kmod",
					"zoi:@core/polkit",
					"zoi:@core/readline",
					"zoi:@core/systemd",
					"zoi:@main/libvirt:libs",
				},
				optional = {
					"zoi:@main/libvirt:client:virsh",
				},
			},
			log = { required = daemon_deps({}) },
			lock = { required = daemon_deps({}) },
			proxy = { required = daemon_deps({}) },
			["driver-qemu"] = {
				required = daemon_deps({
					"zoi:@core/acl:libs",
					"zoi:@core/attr:libs",
					"zoi:@core/bzip2",
					"zoi:@core/gnutls",
					"zoi:@core/gzip",
					"zoi:@core/json-c",
					"zoi:@core/libcap-ng",
					"zoi:@core/libselinux",
					"zoi:@core/libxml2",
					-- the user QEMU runs as
					"zoi:@core/qemu:main",
					"zoi:@core/qemu:img",
					"zoi:@core/swtpm",
					"zoi:@core/xz",
					"zoi:@core/zstd",
					"zoi:@main/libvirt:log",
					"zoi:@main/lzop",
				}),
				optional = {
					"zoi:@core/qemu:pr-helper:SCSI persistent reservations",
					"zoi:@main/libvirt:lock:locks on disk images",
					"zoi:@main/passt:networking for machines without root",
					"zoi:@main/virtiofsd:folders shared with machines",
				},
			},
			["driver-network"] = {
				required = daemon_deps({
					"zoi:@core/dnsmasq",
					"zoi:@core/json-c",
					"zoi:@core/libxml2",
					"zoi:@core/nftables",
				}),
				optional = {
					"zoi:@core/iptables:rules through iptables (firewall_backend in network.conf)",
				},
			},
			["driver-nodedev"] = {
				required = daemon_deps({
					"zoi:@core/libpciaccess",
					"zoi:@core/systemd:libs",
					"zoi:@main/mdevctl",
				}),
			},
			["driver-nwfilter"] = {
				required = daemon_deps({
					-- iptables and ebtables
					"zoi:@core/iptables",
					"zoi:@core/libpcap",
					"zoi:@core/libxml2",
					"zoi:@core/nftables",
				}),
			},
			["driver-interface"] = {
				required = daemon_deps({ "zoi:@core/systemd:libs" }),
			},
			["driver-secret"] = { required = daemon_deps({ "zoi:@core/coreutils" }) },
			["driver-storage"] = {
				required = daemon_deps({
					"zoi:@core/libxml2",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/parted",
					"zoi:@core/qemu:img",
					"zoi:@core/util-linux",
				}),
				optional = {
					"zoi:@core/lvm2:pools on LVM volume groups",
					"zoi:@core/nfs-utils:pools on NFS shares",
					"zoi:@core/open-iscsi:pools on iSCSI targets",
				},
			},
			["storage-iscsi-direct"] = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/libiscsi",
					"zoi:@main/libvirt:driver-storage",
					"zoi:@main/libvirt:libs",
				},
			},
			["config-network"] = {
				required = {
					"zoi:@core/iproute2",
					"zoi:@main/libvirt:driver-network",
				},
			},
			["config-nwfilter"] = {
				required = { "zoi:@main/libvirt:driver-nwfilter" },
			},
			nss = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/json-c",
					"zoi:@main/libvirt:driver-network",
				},
			},
			["ssh-proxy"] = {
				required = {
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/openssh",
					"zoi:@main/libvirt:libs",
				},
			},
			dev = {
				required = { "zoi:@main/libvirt:libs" },
			},
			docs = {},
		},
	},
})

-- The service enables autostarted machines and networks at boot, the socket
-- starts it for clients; the read-only and administration sockets and those
-- of virtlogd and virtlockd come along (Also=, Requires=). Machines, dnsmasq
-- and the like outlive a restart of these (KillMode=process), as on Fedora.
-- Not listed, as a restart would cut machines off from their logs and
-- consoles, take their locks away or shut them down: virtlogd, virtlockd and
-- libvirt-guests.
service({
	units = {
		systemd = {
			"virtqemud.socket",
			"virtqemud.service",
			"virtnetworkd.socket",
			"virtnetworkd.service",
			"virtnodedevd.socket",
			"virtnodedevd.service",
			"virtnwfilterd.socket",
			"virtnwfilterd.service",
			"virtinterfaced.socket",
			"virtinterfaced.service",
			"virtsecretd.socket",
			"virtsecretd.service",
			"virtstoraged.socket",
			"virtstoraged.service",
			"virtproxyd.socket",
			"virtproxyd-ro.socket",
		},
	},
})

-- The default network and the packet filters are the user's once they are in
-- /etc/libvirt: each is added once, and stays away when deleted
-- (/var/lib/libvirt/zoi-added remembers). As Fedora, the network moves to
-- another subnet when the computer is in 192.168.122.0/24 itself, as in a
-- machine of libvirt's. The hooks run for every sub-package.
local add_defaults = [[
umask 077
added=/var/lib/libvirt/zoi-added
template=/usr/share/libvirt/networks/default.xml
dir=/etc/libvirt/qemu/networks
if [ -e "$template" ] && ! grep -qxF network/default.xml "$added" 2>/dev/null; then
	if [ ! -e "$dir/default.xml" ]; then
		routes="$(ip route show 2>/dev/null | cut -d' ' -f1 || true)"
		sub=122
		if printf '%s\n' "$routes" | grep -qxF 192.168.122.0/24; then
			for n in $(seq 124 254); do
				printf '%s\n' "$routes" | grep -qxF "192.168.$n.0/24" || { sub=$n; break; }
			done
		fi
		mkdir -p "$dir/autostart"
		sed "s/192\.168\.122\./192.168.$sub./g" "$template" > "$dir/default.xml"
		ln -sf ../default.xml "$dir/autostart/default.xml"
		[ ! -d /run/systemd/system ] || systemctl try-restart virtnetworkd.service || true
	fi
	[ -d /var/lib/libvirt ] || mkdir -m 755 /var/lib/libvirt
	echo network/default.xml >> "$added"
fi
new=
for template in /usr/share/libvirt/nwfilter/*.xml; do
	name="nwfilter/${template##*/}"
	[ -e "$template" ] && ! grep -qxF "$name" "$added" 2>/dev/null || continue
	if [ ! -e "/etc/libvirt/$name" ]; then
		mkdir -p /etc/libvirt/nwfilter
		cp "$template" "/etc/libvirt/$name"
		new=1
	fi
	[ -d /var/lib/libvirt ] || mkdir -m 755 /var/lib/libvirt
	echo "$name" >> "$added"
done
if [ -n "$new" ] && [ -d /run/systemd/system ]; then
	systemctl try-restart virtnwfilterd.service || true
fi
# firewalld learns of the zone and the policies.
if [ -e /usr/lib/firewalld/zones/libvirt.xml ] && firewall-cmd --state >/dev/null 2>&1; then
	firewall-cmd --get-zones | grep -qw libvirt || firewall-cmd --quiet --reload || true
fi
]]

hooks({
	post_install = { add_defaults },
	post_upgrade = { add_defaults },
	-- Networks and filters stay, as machines do. What is removed is added
	-- again if it is installed again.
	post_remove = {
		[[
		added=/var/lib/libvirt/zoi-added
		[ -e "$added" ] || exit 0
		[ -e /usr/share/libvirt/networks/default.xml ] || sed -i '/^network\//d' "$added"
		[ -e /usr/share/libvirt/nwfilter ] || sed -i '/^nwfilter\//d' "$added"
		[ -s "$added" ] || rm -f "$added"
		]],
	},
})

local src = "libvirt-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/fix-dnsmasq-permissions.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Drunstatedir=/run",
			"-Dinitconfdir=/etc/conf.d",
			"-Dinit_script=systemd",
			"-Dunitdir=/usr/lib/systemd/system",
			"-Dsysusersdir=/usr/lib/sysusers.d",
			"-Dpackager=Zillowe Foundation",
			"-Dgit_werror=disabled",
			"-Drpath=disabled",
			-- One daemon per driver, and clients that connect to them.
			"-Dlibvirtd=disabled",
			"-Dremote_default_mode=direct",
			-- QEMU as @core/qemu has it.
			"-Dqemu_user=qemu",
			"-Dqemu_group=qemu",
			"-Dqemu_moddir=/usr/lib/qemu",
			"-Dqemu_datadir=/usr/share/qemu",
			-- sVirt
			"-Dselinux=enabled",
			"-Dsecdriver_selinux=enabled",
			"-Dselinux_mount=/sys/fs/selinux",
			"-Dapparmor=disabled",
			"-Dapparmor_profiles=disabled",
			"-Dsecdriver_apparmor=disabled",
			"-Dtls_priority=NORMAL",
			"-Dfirewalld=enabled",
			"-Dfirewalld_zone=enabled",
			"-Dfirewall_backend_priority=nftables,iptables",
			"-Ddriver_bhyve=disabled",
			"-Ddriver_ch=disabled",
			"-Ddriver_hyperv=disabled",
			"-Ddriver_libxl=disabled",
			"-Ddriver_lxc=disabled",
			"-Ddriver_openvz=disabled",
			"-Ddriver_vbox=disabled",
			"-Ddriver_vz=disabled",
			"-Dlogin_shell=disabled",
			"-Dglusterfs=disabled",
			"-Dstorage_gluster=disabled",
			"-Dstorage_rbd=disabled",
			"-Dstorage_vstorage=disabled",
			"-Ddtrace=disabled",
			"-Dnbdkit=disabled",
			"-Dnbdkit_config_default=disabled",
			"-Dnetcf=disabled",
			"-Dnumad=disabled",
			"-Dopenwsman=disabled",
			"-Dpm_utils=disabled",
			"-Dsanlock=disabled",
			"-Dwireshark_dissector=disabled",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "main" then
		-- A set: its dependencies are the content.
		zlicense(src .. "/COPYING")
		zlicense(src .. "/COPYING.LESSER")
		return
	end

	meson.install("build")
	sh.run([[
		cd "$ROOT"
		# systemd-tmpfiles makes these (below); /run is the daemons'.
		rm -rf run var
		# For drivers that are not built, and Augeas, which is not packaged.
		rm -f etc/logrotate.d/libvirtd.lxc etc/logrotate.d/libvirtd.libxl
		rm -rf usr/share/augeas
		# @core/qemu has the user.
		rm usr/lib/sysusers.d/libvirt-qemu.conf
		# As Fedora: templates, which the hooks copy.
		install -d usr/share/libvirt/networks usr/share/libvirt/nwfilter
		mv etc/libvirt/qemu/networks/default.xml usr/share/libvirt/networks/
		rm etc/libvirt/qemu/networks/autostart/default.xml
		mv etc/libvirt/nwfilter/*.xml usr/share/libvirt/nwfilter/
	]])
	if sub == "common" then
		for _, name in ipairs(sub_names) do
			if split[name] then
				files.remove(split[name])
			end
		end
		sh.run([[find "$ROOT" -depth -type d -empty -delete]])
	else
		files.keep(split[sub])
	end
	sh.run(
		[[
		conf="$PKGLUADIR/files/${SUB#driver-}.tmpfiles"
		if [ -e "$conf" ]; then
			install -Dm644 "$conf" "$ROOT/usr/lib/tmpfiles.d/libvirt-${SUB#driver-}.conf"
		fi
		# As Fedora, only root looks into /etc/libvirt.
		if [ -d "$ROOT/etc/libvirt" ]; then
			find "$ROOT/etc/libvirt" -type d -exec chmod 700 {} +
		fi
	]],
		{ SUB = sub }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local unit = [[
		for u in "$ROOT"/usr/lib/systemd/system/*.service; do
			if grep '/libexec/\|/sbin/' "$u"; then exit 1; fi
		done
	]]
	local checks = {
		-- Upstream's tests, as Arch Linux's and Fedora's packages run them.
		main = [[meson test -C build --no-suite syntax-check --print-errorlogs --timeout-multiplier 10]],
		-- The options that decide who a machine runs as and what confines it.
		["driver-qemu"] = unit .. [[
			grep -qE '^#define QEMU_USER "qemu"' build/meson-config.h
			grep -qE '^#define WITH_SECDRIVER_SELINUX 1' build/meson-config.h
			grep -qE '^#define SELINUX_MOUNT "/sys/fs/selinux"' build/meson-config.h
			grep -qx 'KillMode=process' "$ROOT/usr/lib/systemd/system/virtqemud.service"
			grep -q '^d /var/lib/libvirt/qemu 0751 qemu qemu' "$ROOT/usr/lib/tmpfiles.d/libvirt-qemu.conf"
			"$ROOT/usr/bin/virtqemud" --version | grep -qF "$VER"
		]],
		["driver-network"] = unit .. [[
			grep -qx 'KillMode=process' "$ROOT/usr/lib/systemd/system/virtnetworkd.service"
			test -f "$ROOT/usr/lib/firewalld/zones/libvirt.xml"
			test ! -e "$ROOT/etc/libvirt/qemu/networks/default.xml"
			"$ROOT/usr/bin/virtnetworkd" --version | grep -qF "$VER"
		]],
		-- The virtual driver "test" makes, defines and starts a machine
		-- without a daemon.
		client = [[
			"$ROOT/usr/bin/virsh" --version | grep -qxF "$VER"
			"$ROOT/usr/bin/virsh" -c test:///default list --name | grep -qx test
			"$ROOT/usr/bin/virsh" -c test:///default net-dumpxml default | grep -q '<name>default</name>'
		]],
		common = unit .. [[
			grep -q 'isInGroup("libvirt")' "$ROOT/usr/share/polkit-1/rules.d/50-libvirt.rules"
			test "$(grep -c '>auth_admin_keep<' "$ROOT/usr/share/polkit-1/actions/org.libvirt.unix.policy")" = 3
			grep -q '^g libvirt' "$ROOT/usr/lib/sysusers.d/libvirt.conf"
			grep -q '^d /var/lib/libvirt/images 0711' "$ROOT/usr/lib/tmpfiles.d/libvirt-common.conf"
			grep -q 'conf.d/libvirt-guests' "$ROOT/usr/lib/systemd/system/libvirt-guests.service"
			test -x "$ROOT/usr/lib/libvirt-guests.sh"
			test -x "$ROOT/usr/lib/libvirt_iohelper"
			# Nothing of the monolithic daemon, and no daemon left over.
			test ! -e "$ROOT/usr/lib/systemd/system/libvirtd.service"
			if ls "$ROOT"/usr/bin/virt*d; then exit 1; fi
		]],
		log = unit .. [["$ROOT/usr/bin/virtlogd" --version | grep -qF "$VER"]],
		lock = unit .. [["$ROOT/usr/bin/virtlockd" --version | grep -qF "$VER"]],
		proxy = unit .. [["$ROOT/usr/bin/virtproxyd" --version | grep -qF "$VER"]],
		["config-network"] = [[grep -q "address='192.168.122.1'" "$ROOT/usr/share/libvirt/networks/default.xml"]],
		["config-nwfilter"] = [[test -f "$ROOT/usr/share/libvirt/nwfilter/clean-traffic.xml"]],
		["ssh-proxy"] = [[
			grep -q '/usr/lib/libvirt-ssh-proxy' "$ROOT/etc/ssh/ssh_config.d/30-libvirt-ssh-proxy.conf"
			test -x "$ROOT/usr/lib/libvirt-ssh-proxy"
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libvirt libvirt-qemu
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libvirt)" = "$VER"
		]],
	}
	-- The other sub-packages' libraries come from the build tree.
	sh.run("export LD_LIBRARY_PATH=\"$PWD/build/src\"\n" .. (checks[sub] or [[test -d "$ROOT/usr"]]), { VER = version })
	return true
end
