local version = ZOI.VERSION or "11.1.4"
local sha512 =
	"40102a009a539f9e7836d7aa9d26a2b31bd796531fd684fc9d8a88aee1cfe3f4ed50e43c4e9fa5968465e3762fbc3e7e946120b4471c32a5941fdd224368cc6b"
-- QEMU's release tarball, pinned by hash, which matches Alpine Linux's
-- APKBUILD and Arch Linux's PKGBUILD (sha512). Upstream signs its tarballs
-- but publishes the signing key only on key servers, not on its own site,
-- so the signature is not checked.

-- Only the guest agent (qemu-ga) of the QEMU source, as Arch Linux's
-- qemu-guest-agent split package and Gentoo's qemu-guest-agent: the
-- emulators, the tools and the documentation are not built.
metadata({
	name = "qemu-guest-agent",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "QEMU Guest Agent, for guests of QEMU/KVM virtual machines",
	website = "https://wiki.qemu.org/Features/GuestAgent",
	git = "https://gitlab.com/qemu-project/qemu",
	license = "GPL-2.0-only AND GPL-2.0-or-later AND BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The QEMU contributors",
		website = "https://www.qemu.org/",
	},
	bins = { "qemu-ga" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- The release source is about 140 MB, rebuilt into a single program.
	zsa = false,
	backup = {
		"${usrroot}/etc/qemu/qemu-ga.conf",
		"${usrroot}/etc/qemu/fsfreeze-hook",
	},
	tags = { "c", "daemon", "qemu", "kvm", "virtualization", "guest" },
})

dependencies({
	build = {
		types = {
			source = {
				-- QEMU's configure sets up a Python virtual environment that
				-- installs its own Python package with pip (Zoidberg's
				-- Python is built without ensurepip), so pip, setuptools and
				-- wheel must be installed.
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/pip",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://download.qemu.org/qemu-$VER.tar.xz" -o "qemu-$VER.tar.xz"
		echo "$SHA512  qemu-$VER.tar.xz" | sha512sum -c -
		tar -xf "qemu-$VER.tar.xz"
	]],
		opts
	)
end

function build()
	-- As Gentoo's qemu-guest-agent: every optional feature off, only the
	-- guest agent on, with libudev (as Arch Linux's build, for the disk
	-- information of guest-get-disks). The paths are Arch Linux's.
	-- --disable-download: everything comes from the tarball (the Meson
	-- wheels it bundles) and the system's Python packages.
	cmd(
		[[
		mkdir -p build
		cd build
		"../qemu-$VER/configure" \
			--prefix=/usr \
			--sysconfdir=/etc \
			--libexecdir=/usr/lib/qemu \
			--localstatedir=/var \
			--without-default-features \
			--disable-download \
			--disable-system \
			--disable-user \
			--disable-tools \
			--disable-docs \
			--disable-werror \
			--enable-guest-agent \
			--enable-libudev
		ninja qga/qemu-ga
	]],
		opts
	)
end

function package()
	cmd(
		[[
		install -Dm755 build/qga/qemu-ga "$ROOT/usr/bin/qemu-ga"

		# As Arch Linux: upstream's systemd unit, Arch's udev rule (starts the
		# unit when the guest agent's virtio port appears) and configuration,
		# and upstream's freeze hook with its directory of hook scripts.
		install -Dm644 "qemu-$VER/contrib/systemd/qemu-guest-agent.service" \
			"$ROOT/usr/lib/systemd/system/qemu-guest-agent.service"
		install -Dm644 "$PKGLUADIR/files/99-qemu-guest-agent.rules" \
			"$ROOT/usr/lib/udev/rules.d/99-qemu-guest-agent.rules"
		install -Dm644 "$PKGLUADIR/files/qemu-ga.conf" "$ROOT/etc/qemu/qemu-ga.conf"
		install -Dm755 "qemu-$VER/scripts/qemu-guest-agent/fsfreeze-hook" \
			"$ROOT/etc/qemu/fsfreeze-hook"
		install -dm755 "$ROOT/etc/qemu/fsfreeze-hook.d"
	]],
		opts
	)
	zlicense("qemu-" .. version .. "/COPYING")
	zlicense("qemu-" .. version .. "/LICENSE")
end

function test()
	cmd(
		[[
		test -f "$ROOT/usr/lib/systemd/system/qemu-guest-agent.service"
		test -f "$ROOT/usr/lib/udev/rules.d/99-qemu-guest-agent.rules"
		"$ROOT/usr/bin/qemu-ga" --version | grep -q "$VER"
		# The configuration file parses: dump the effective configuration.
		"$ROOT/usr/bin/qemu-ga" --config="$ROOT/etc/qemu/qemu-ga.conf" --dump-conf >/dev/null
	]],
		opts
	)
	return true
end
