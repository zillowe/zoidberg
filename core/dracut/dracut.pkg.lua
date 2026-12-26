local version = ZOI.VERSION or "113"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"d0137438d27a26b946eb64dde69a2b65a2d0d1487c789a3d29aaefcc10194ee22fdf68bf9438e3664a9cc0f86639d28675e74a8ebe4609342d0f306bca1fd20e"
-- Release signing key (Neal Gompa), listed in upstream's MAINTAINERS.md.
-- Upstream publishes no tarball of its own; it signs GitHub's tag archive.
local signing_key = "2B6250C4DC6D13D85AE220FDC5EC6EF7E1EA6B86"

-- As Arch Linux builds it, with transaction hooks (hooks/) in place of
-- Arch's pacman hooks, and early microcode said outright (files/). Neither
-- Arch nor Rocky Linux runs dracut's tests (they boot virtual machines).

metadata({
	name = "dracut",
	repo = "core",
	version = version,
	revision = "7",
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
	sources = {
		{
			url = "https://github.com/dracut-ng/dracut/archive/refs/tags/" .. version .. ".tar.gz",
			name = "dracut-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = "https://github.com/dracut-ng/dracut/releases/download/" .. version .. "/dracut-" .. version .. ".tar.gz.sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/bash-completion",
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

local src = "dracut-" .. version

function build()
	-- dracut's own configure script: --sysconfdir as Arch Linux.
	sh.run([[cd "$SRC" && ./configure --sysconfdir=/etc --prefix=/usr]], { SRC = src })
	autotools.make(src)
end

function package()
	-- The initramfs is built by the hooks in hooks/ (Zoi runs their
	-- commands itself). /usr/bin/dracut-install is dracut's own
	-- helper program, which dracut uses to copy files into the image.
	autotools.install(src)

	-- Early microcode, said outright (it is dracut's default).
	zcp(
		"${pkgluadir}/files/10-parlex-microcode.conf",
		"${usrroot}/usr/lib/dracut/dracut.conf.d/10-parlex-microcode.conf"
	)
	zcp("${pkgluadir}/hooks/dracut-install.hook.yaml", "${pkgstore}/hooks/dracut-install.hook.yaml")
	zcp("${pkgluadir}/hooks/dracut-remove.hook.yaml", "${pkgstore}/hooks/dracut-remove.hook.yaml")

	zlicense(src .. "/COPYING")
end

function test()
	-- Building an image needs a full system. The staged dracut reports
	-- its version from its staged module directory, its shell scripts and
	-- every module's setup script parse, dracut-install (its C helper) runs, and the microcode setting
	-- is in place.
	sh.run(
		[[
		lib="$ROOT/usr/lib/dracut"
		dracutbasedir="$lib" "$ROOT/usr/bin/dracut" --version | grep -F "$VER"
		for f in "$ROOT/usr/bin/dracut" "$ROOT/usr/bin/lsinitrd" "$lib"/dracut-functions.sh \
			"$lib"/modules.d/*/module-setup.sh; do
			bash -n "$f"
		done
		"$ROOT/usr/bin/dracut-install" --help > /dev/null
		ls -d "$lib"/modules.d/*kernel-modules > /dev/null
		grep -qx 'early_microcode="yes"' "$lib/dracut.conf.d/10-parlex-microcode.conf"
	]],
		{ VER = version }
	)
	return true
end
