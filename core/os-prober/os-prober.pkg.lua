local version = ZOI.VERSION or "1.85"
-- The release tarball (os-prober is a native Debian package; Debian's
-- archive is where its releases are published). The hash matches Arch
-- Linux's PKGBUILD and Gentoo's Manifest (sys-boot/os-prober).
local sha512 = "f54cea1c9683aa2ca9239076f892044c7895185ce74367bbb32851ff9d2df027180da0c48408bc7c6f26747c55207a8828d958f7a53226f1e276002aed8de2bb"

metadata({
	name = "os-prober",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility to detect other OSes on a set of drives",
	website = "https://joeyh.name/code/os-prober/",
	git = "https://salsa.debian.org/installer-team/os-prober",
	-- debian/copyright: GPL version 2 or later (Arch Linux lists
	-- GPL-3.0-or-later).
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joey Hess and the Debian Installer team",
		website = "https://salsa.debian.org/installer-team/os-prober",
	},
	bins = { "linux-boot-prober", "os-prober" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "os-prober" },
		hints = { dnf = "os-prober", pacman = "os-prober" },
	},
	tags = { "c", "shell", "cli", "boot" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/glibc",
			"zoi:@core/util-linux",
		},
		optional = {
			"zoi:@core/grub:to probe file systems with grub-mount and grub-probe",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://deb.debian.org/debian/pool/main/o/os-prober" \
				"https://ftp.debian.org/debian/pool/main/o/os-prober"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "os-prober_$VER.tar.xz"
		echo "$SHA512  os-prober_$VER.tar.xz" | sha512sum -c -
		tar -xf "os-prober_$VER.tar.xz"
		cd "os-prober-$VER"
		# As Arch Linux: look for the dynamic loader in /lib* so 64-bit
		# distributions are detected, and build only newns (the Makefile
		# also builds Debian's udeb helpers).
		sed -i -e "s:/lib/ld\*\.so\*:/lib*/ld*.so*:g" os-probes/mounted/common/90linux-distro
		rm -f Makefile
	]],
		opts
	)
end

function build()
	cmd([[make -C "os-prober-$VER" newns]], opts)
end

function package()
	-- As Arch Linux's PKGBUILD: the common and x86 probes.
	cmd(
		[[
		cd "os-prober-$VER"
		install -Dm755 os-prober linux-boot-prober -t "$ROOT/usr/bin"
		install -Dm755 newns -t "$ROOT/usr/lib/os-prober"
		install -Dm755 common.sh -t "$ROOT/usr/share/os-prober"

		for dir in os-probes os-probes/mounted os-probes/init linux-boot-probes linux-boot-probes/mounted; do
			install -dm755 "$ROOT/usr/lib/$dir"
			install -m755 -t "$ROOT/usr/lib/$dir" "$dir"/common/*
			if [ -d "$dir/x86" ]; then
				cp -r "$dir"/x86/* "$ROOT/usr/lib/$dir"
			fi
		done

		install -Dm755 os-probes/mounted/powerpc/20macosx "$ROOT/usr/lib/os-probes/mounted/20macosx"
		install -dm755 "$ROOT/var/lib/os-prober"
	]],
		opts
	)

	zlicense("os-prober-" .. version .. "/debian/copyright")
	-- The tarball has no copy of the GPL (Debian points to its
	-- common-licenses), so the text is committed.
	zlicense("${pkgluadir}/files/LICENSE.GPL-2.0", "GPL-2.0")
end

function test()
	-- os-prober needs root and block devices to probe anything; this checks
	-- that every installed script parses and newns was built.
	cmd(
		[[
		test -x "$ROOT/usr/lib/os-prober/newns"
		for f in "$ROOT/usr/bin/os-prober" "$ROOT/usr/bin/linux-boot-prober" \
			"$ROOT/usr/share/os-prober/common.sh"; do
			sh -n "$f"
		done
		find "$ROOT/usr/lib/os-probes" "$ROOT/usr/lib/linux-boot-probes" -type f \
			-exec sh -c 'for f; do sh -n "$f" || exit 1; done' sh {} +
	]],
		opts
	)
	return true
end
