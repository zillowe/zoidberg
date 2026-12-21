local version = ZOI.VERSION or "3.7.7"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- libfuse's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512sums), and the release is checked against its signature, made with
-- a key Arch Linux lists.
local sha512 =
	"874bba77e566def8211fb4b743385830daa89b3c0826de9e878aed4c558529a9d0c0fe785dfa803db7bbebf4ebfd4f65253d2ae4e87225c13b343daa787902ea"
-- sshfs's release managers, as Arch Linux lists them (3.7.7 is signed by
-- Abhinav Agarwal), from keys.openpgp.org.
local signing_keys = {
	"9C113099DF707BD240A192D4C6E054D074D5DD2B", -- Haoxi Tan
	"D7DC77E309C316239A83BF89C1FD89D2B4811220", -- Abhinav Agarwal
}

-- sshfs, which mounts a remote directory over SFTP through FUSE 3, as Arch
-- Linux builds it: the program, the mount.sshfs and mount.fuse.sshfs links
-- for mount(8) and fstab, and the manual page (rst2man, from
-- @core/python/docutils). KDE Connect's remote file browser uses it.
-- Upstream's tests mount FUSE file systems, which the build sandbox cannot
-- (Alpine Linux does not run them either), so test() checks the staged files.

metadata({
	name = "sshfs",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "FUSE client based on the SSH File Transfer Protocol",
	website = "https://github.com/libfuse/sshfs",
	git = "https://github.com/libfuse/sshfs",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Miklos Szeredi, Nikolaus Rath and the sshfs contributors",
		website = "https://github.com/libfuse/sshfs",
	},
	bins = { "sshfs", "mount.sshfs", "mount.fuse.sshfs" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "sshfs" },
		hints = { dnf = "fuse-sshfs", pacman = "sshfs", apt = "sshfs" },
	},
	tags = { "fuse", "ssh", "sftp", "filesystem", "network" },
	sources = {
		{
			url = "https://github.com/libfuse/sshfs/releases/download/sshfs-"
				.. version
				.. "/sshfs-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python/docutils",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/openssh",
		},
	},
})

local src = "sshfs-" .. version

function build()
	once.run("built", function()
		meson.setup(src, "build", {})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged files, and what the program links.
	sh.run([[
		test -x "$ROOT/usr/bin/sshfs"
		readelf -d "$ROOT/usr/bin/sshfs" | grep -q 'libfuse3'
		test "$(readlink "$ROOT/usr/bin/mount.sshfs")" = sshfs
		test -L "$ROOT/usr/bin/mount.fuse.sshfs"
		ls "$ROOT"/usr/share/man/man1/sshfs.1* >/dev/null
	]])
	return true
end
