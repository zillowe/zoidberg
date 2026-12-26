local version = ZOI.VERSION or "2026.4"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (GitHub release asset, with the bsdiff and
-- libglnx submodules in it); the hash matches Alpine Linux's APKBUILD and
-- Fedora's sources file (sha512). Upstream signs nothing (Arch Linux
-- builds the git tag, currently 2026.6, for which no tarball hash is
-- published).
local sha512 =
	"5f207090e9063fb5f9ed4da30ce395db37c70e22c9b24fcc188b47a27c11e5df6613fa9a9a3dfddbc6fd33ee601174de763f19474a5ed5d5dc2ea388c4748144"

-- libostree and the ostree tool (content-addressed operating system and
-- application trees; Flatpak stores its applications and runtimes in
-- OSTree repositories), as Arch Linux builds it: curl for HTTP, OpenSSL and
-- libsodium (ed25519) signatures, GPGME, libarchive, LZMA, Avahi, libsystemd,
-- composefs (@main/composefs), the experimental API Flatpak and
-- rpm-ostree use, the gtk-doc API reference, GRUB 2 integration and
-- rofiles-fuse on FUSE 3 (Arch Linux's fusermount3 change, made with sed
-- in prepare() as the release tarball has only part of the files its
-- patch touches). Differences from Arch Linux:
-- - The dracut module (Zoidberg's initramfs tool), with no dracut
--   configuration file (--with-dracut=yesbutnoconf, as Arch), and no
--   mkinitcpio hook.
-- Split into main (the tools, the library and its typelib, the systemd
-- units and boot integration), dev (headers, .so link, pkg-config file
-- and GIR) and docs (the gtk-doc API reference).

metadata({
	name = "ostree",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Operating system and container binary deployment and upgrades",
	website = "https://ostreedev.github.io/ostree/",
	git = "https://github.com/ostreedev/ostree",
	license = "LGPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Colin Walters and the OSTree contributors",
		website = "https://github.com/ostreedev/ostree",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ostree", "rofiles-fuse" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libostree-1.so" },
		dev = {},
		docs = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libostree-1.so.1" },
			commands = { "ostree" },
			hints = { dnf = "ostree", pacman = "ostree", apt = "ostree" },
		},
	},
	tags = { "c", "library", "filesystem", "deployment", "flatpak" },
	sources = {
		{
			url = "https://github.com/ostreedev/ostree/releases/download/v"
				.. version
				.. "/libostree-"
				.. version
				.. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					-- The manual pages (xsltproc and the DocBook stylesheets).
					"zoi:@core/docbook-xml",
					"zoi:@core/docbook-xsl",
					-- The dracut module directory.
					"zoi:@core/dracut",
					-- ext2fs/ext2_fs.h (file attribute flags).
					"zoi:@core/e2fsprogs",
					"zoi:@core/fuse3",
					"zoi:@core/gcc",
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/gobject-introspection",
					"zoi:@core/gobject-introspection:libs",
					"zoi:@core/gpgme",
					"zoi:@core/gtk-doc",
					"zoi:@core/libarchive",
					"zoi:@core/libgpg-error",
					"zoi:@core/libsodium",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/sed",
					"zoi:@core/systemd",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/avahi:dev",
					"zoi:@main/composefs:dev",
					-- The test suite's HTTP server, as Arch Linux.
					"zoi:@main/libsoup3:dev",
					-- The test suite (Arch Linux's checkdepends that are
					-- packaged).
					"zoi:@core/attr",
					"zoi:@core/cpio",
					"zoi:@core/elfutils",
					"zoi:@main/jq",
					"zoi:@core/parallel",
					"zoi:@core/python/pyyaml",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/curl",
					"zoi:@core/fuse3",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glib2",
					"zoi:@core/glibc",
					"zoi:@core/gpgme",
					"zoi:@core/libarchive",
					"zoi:@core/libgpg-error",
					"zoi:@core/libsodium",
					"zoi:@core/openssl",
					"zoi:@core/systemd:libs",
					"zoi:@core/util-linux",
					"zoi:@core/util-linux:libs",
					-- As Arch Linux (the deployment scripts call which).
					"zoi:@core/which",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@main/avahi",
					"zoi:@main/composefs",
				},
			},
			dev = {
				required = {
					"zoi:@core/glib2:devel",
					"zoi:@main/ostree",
					-- Its .pc files require these.
					"zoi:@main/avahi:dev",
					"zoi:@main/composefs:dev",
				},
			},
			docs = {},
		},
	},
})

local src = "libostree-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libostree-1.so",
	"usr/lib/pkgconfig",
	"usr/share/gir-1.0",
}
local docs_files = { "usr/share/gtk-doc" }

function prepare()
	-- Arch Linux's FUSE 3 change: rofiles-fuse is unmounted with
	-- fusermount3, in its manual page and the tests.
	once.run("prepared", function()
		sh.run(
			[[
			cd "$SRC"
			for f in man/rofiles-fuse.xml tests/libtest.sh tests/test-rofiles-fuse.sh \
				tests/test-demo-buildsystem.sh docs/buildsystem-and-repos.md; do
				[ -f "$f" ] || continue
				sed -i -e 's/fusermount -u/fusermount3 -u/g' \
					-e 's/fusermount --version/fusermount3 --version/' \
					-e 's/"no fusermount"/"no fusermount3"/' "$f"
			done
			grep -q 'fusermount3 -u' man/rofiles-fuse.xml
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, {
			"--disable-static",
			"--enable-experimental-api",
			"--enable-gtk-doc",
			"--libexecdir=/usr/lib",
			"--localstatedir=/var",
			"--sbindir=/usr/bin",
			"--sysconfdir=/etc",
			"--with-curl",
			"--with-dracut=yesbutnoconf",
			"--with-ed25519-libsodium",
			"--with-grub2-mkconfig-path=/usr/bin/grub-mkconfig",
			"--with-modern-grub",
			"--with-openssl",
			"--with-composefs",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check(), which keeps going past
		-- failures with -k), then a repository made, committed to and
		-- checked out with the staged tool.
		main = [[
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			ostree="$ROOT/usr/bin/ostree"
			"$ostree" --version | grep -F "$VER"
			"$ostree" --version | grep -q 'composefs'
			mkdir -p ostree-tree/sub
			echo zoi > ostree-tree/sub/file
			"$ostree" --repo=ostree-repo init --mode=bare-user
			"$ostree" --repo=ostree-repo commit -b zoi/test --tree=dir=ostree-tree
			"$ostree" --repo=ostree-repo checkout -U zoi/test ostree-co
			grep -q zoi ostree-co/sub/file
			test -s "$ROOT/usr/lib/girepository-1.0/OSTree-1.0.typelib"
			test -d "$ROOT/usr/lib/dracut/modules.d/50ostree"
			test -x "$ROOT/usr/bin/rofiles-fuse"
			readelf -d "$ROOT/usr/lib/libostree-1.so.1" | grep -q 'libcomposefs'
		]],
		dev = [[
			test -f "$ROOT/usr/include/ostree-1/ostree.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion ostree-1)" = "$VER"
			test -s "$ROOT/usr/share/gir-1.0/OSTree-1.0.gir"
		]],
		docs = [[test -s "$ROOT/usr/share/gtk-doc/html/ostree/index.html"]],
	}
	if sub == "main" then
		autotools.check(src, { "-k" })
	end
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
