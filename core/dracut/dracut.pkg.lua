local version = ZOI.VERSION or "113"
local sha512 =
	"d0137438d27a26b946eb64dde69a2b65a2d0d1487c789a3d29aaefcc10194ee22fdf68bf9438e3664a9cc0f86639d28675e74a8ebe4609342d0f306bca1fd20e"
-- Release signing key (Neal Gompa), listed in upstream's MAINTAINERS.md.
-- Upstream publishes no tarball of its own; it signs GitHub's tag archive.
local signing_key = "2B6250C4DC6D13D85AE220FDC5EC6EF7E1EA6B86"

metadata({
	name = "dracut",
	repo = "core",
	version = version,
	revision = "6",
	debug = { sub_package = true },
	description = "An event driven initramfs infrastructure",
	website = "https://github.com/dracut-ng/dracut-ng",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Harald Hoyer and others",
		website = "https://github.com/dracut-ng/dracut-ng",
	},
	bins = {
		"dracut",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dracut" },
		hints = { dnf = "dracut", pacman = "dracut" },
	},
	provides = { "initramfs" },
	backup = {
		"${usrroot}/etc/dracut.conf",
	},
	tags = { "shell", "cli", "initramfs", "boot" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/bash-completion",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/coreutils",
			"zoi:@core/cpio",
			"zoi:@core/findutils",
			"zoi:@core/gawk",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/grep",
			"zoi:@core/kmod",
			"zoi:@core/pkgconf",
			"zoi:@core/procps-ng",
			"zoi:@core/sed",
			"zoi:@core/systemd:libs",
			"zoi:@core/util-linux",
		},
	},
})

local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "dracut-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/dracut-ng/dracut/archive/refs/tags/$VER.tar.gz" \
			-o "dracut-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/dracut-ng/dracut/releases/download/$VER/dracut-$VER.tar.gz.sig" \
			-o "dracut-$VER.tar.gz.sig"
		echo "$SHA512  dracut-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "dracut-$VER.tar.gz"]], opts)
end

function build()
	cmd(
		[[
		cd "dracut-$VER"
		./configure --sysconfdir=/etc --prefix=/usr
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "dracut-$VER" DESTDIR="$ROOT" install
		# The initramfs is built by the hooks in hooks/ (Zoi runs their
		# commands itself). /usr/lib/dracut/dracut-install is dracut's own
		# helper program, which dracut uses to copy files into the image.
	]],
		opts
	)

	-- Early microcode, said outright (it is dracut's default).
	zcp(
		"${pkgluadir}/files/10-parlex-microcode.conf",
		"${usrroot}/usr/lib/dracut/dracut.conf.d/10-parlex-microcode.conf"
	)
	zcp("${pkgluadir}/hooks/dracut-install.hook.yaml", "${pkgstore}/hooks/dracut-install.hook.yaml")
	zcp("${pkgluadir}/hooks/dracut-remove.hook.yaml", "${pkgstore}/hooks/dracut-remove.hook.yaml")

	zlicense("dracut-" .. version .. "/COPYING")
end

function test()
	-- dracut is a script that needs a full system to run.
	cmd(
		[[
		test -x "$ROOT/usr/bin/dracut"
		grep -qx 'early_microcode="yes"' "$ROOT/usr/lib/dracut/dracut.conf.d/10-parlex-microcode.conf"
	]],
		{ check = true }
	)
	return true
end
