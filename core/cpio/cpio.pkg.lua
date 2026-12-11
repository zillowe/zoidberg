local version = ZOI.VERSION or "2.15"
local sha512 =
	"e3c3d0344d13d540887198ee5d6209a9254ed34b87c3b3cabe6dc3ce22ef94d3f380bb60d3395eee44e4b0ec8460b957032c6251f101b4a9fbc5951a701aadff"
-- Upstream signs releases (key 325F650C4C2B6AD58807327A3602B07F55D0C732, Sergey Poznyakoff),
-- but the key is only bound with SHA-1 self-signatures, which Zoi's
-- verifier rejects. The signature was checked with gpg when this hash was
-- recorded; the pinned hash is the trust anchor.

metadata({
	name = "cpio",
	repo = "core",
	version = version,
	revision = "4",
	debug = { sub_package = true },
	description = "A tool to copy files into or out of a cpio or tar archive",
	website = "https://www.gnu.org/software/cpio",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Software Foundation",
		website = "https://www.fsf.org",
	},
	bins = { "cpio" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cpio" },
		hints = { dnf = "cpio", pacman = "cpio" },
	},
	tags = { "c", "cli", "archive" },
	sources = {
		{
			url = {
				"https://ftpmirror.gnu.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
				"https://mirrors.kernel.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
				"https://ftp.gnu.org/gnu/cpio/cpio-" .. version .. ".tar.bz2",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local opts = { check = true, env = { VER = version } }

function prepare()
	cmd(
		[[
		cd "cpio-$VER"
		# C23 conformity fix from upstream commit f42137f5 (not in 2.15).
		patch -Np1 -i "$PKGLUADIR/patches/fix-c23-conformity.patch"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		cd "cpio-$VER"
		./configure \
			--prefix=/usr \
			--mandir=/usr/share/man \
			--with-rmt=/dev/null
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd(
		[[
		make -C "cpio-$VER" DESTDIR="$ROOT" install
		find "$ROOT" -type d -empty -delete
	]],
		opts
	)

	zlicense("cpio-" .. version .. "/COPYING")
end

function test()
	cmd(
		[[
		LD_LIBRARY_PATH="$ROOT/usr/lib" "$ROOT/usr/bin/cpio" --version
	]],
		{ check = true }
	)
	return true
end
