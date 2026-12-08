local version = ZOI.VERSION or "6.20"
local sha512 = "3db5d0cbdb794952e596197166c0562790feab09dd0baff7f1cb7bc855acf95e92ce0065919a62b6367fdbeafdb9e85b132bdbdac42759b774ab536ca3094e40"
-- Release signing key (Alejandro Colomar), as listed by Arch Linux. The
-- signature covers the uncompressed tarball.
local signing_key = "A9348594CE31283A826FBDD8D57633D441E25BB5"

metadata({
	name = "man-pages",
	repo = "core",
	version = version,
	revision = "2",
	description = "Linux man pages",
	website = "https://www.kernel.org/doc/man-pages/",
	git = "https://git.kernel.org/pub/scm/docs/man-pages/man-pages.git",
	-- As Arch Linux (the licenses of the individual pages; LICENSES/ in the
	-- source has their texts). man-pages:utils is GPL-3.0-or-later.
	license = "BSD-2-Clause AND BSD-3-Clause AND BSD-4.3TAHOE AND BSD-4-Clause-UC"
		.. " AND GPL-1.0-or-later AND GPL-2.0-only AND GPL-2.0-or-later AND GPL-3.0-or-later"
		.. " AND LGPL-3.0-or-later WITH LGPL-3.0-linking-exception"
		.. " AND LicenseRef-Public-Domain AND LicenseRef-UltraPermissive"
		.. " AND Linux-man-pages-1-para AND Linux-man-pages-copyleft"
		.. " AND Linux-man-pages-copyleft-2-para AND Linux-man-pages-copyleft-var"
		.. " AND MIT AND Spencer-94",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Alejandro Colomar, Michael Kerrisk and the Linux man-pages contributors",
		website = "https://www.kernel.org/doc/man-pages/",
	},
	-- The man pages carry no programs; the maintainers' tools are split
	-- into man-pages:utils, as Arch Linux's man-pages-utils.
	sub_bins = {
		utils = {
			"diffman-git",
			"git-bisect-rebase",
			"git-bisect-rebase--callback",
			"git-bisect-rebase--continue",
			"grepc",
			"grepc_c",
			"grepc_mk",
			"mansect",
			"mansectf",
			"pdfman",
			"sortman",
		},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		utils = {
			commands = { "diffman-git" },
		},
	},
	sub_packages = { "main", "utils" },
	main_subs = { "main" },
	tags = { "documentation", "man", "linux" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/git",
					"zoi:@core/make",
					"zoi:@core/xz",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			utils = {
				required = {
					"zoi:@core/bash",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "man-pages-" .. version .. ".tar"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.kernel.org/pub/linux/docs/man-pages" \
				"https://mirrors.edge.kernel.org/pub/linux/docs/man-pages"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "man-pages-$VER.tar.xz"
		fetch "man-pages-$VER.tar.sign"
		echo "$SHA512  man-pages-$VER.tar.xz" | sha512sum -c -
		xz -dk "man-pages-$VER.tar.xz"
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, "man-pages-" .. version .. ".tar.sign", key) then
		error("bad upstream signature on " .. tarball)
	end
	-- As Arch Linux: drop the pages other packages ship.
	cmd(
		[[
		tar -xf "man-pages-$VER.tar"
		cd "man-pages-$VER"
		# shadow
		rm man5/passwd.5 man3/getspnam.3
		# tzdata
		rm man5/tzfile.5 man8/tzselect.8 man8/zdump.8 man8/zic.8
		# libxcrypt
		rm man3/crypt*.3
		# nscd is gone from glibc
		rm man5/nscd.conf.5 man8/nscd.8
	]],
		opts
	)
end

-- Installs once into a staging tree that each sub-package copies from
-- (make install also needs the tools that end up in man-pages:utils).
-- As Arch Linux: make -R until GNU make 4.5.
local function stage()
	cmd(
		[[
		if [ ! -f staged.done ]; then
			rm -rf staged
			make -C "man-pages-$VER" DESTDIR="$PWD/staged" prefix=/usr install -R
			touch staged.done
		fi
	]],
		opts
	)
end

-- The license texts upstream ships in LICENSES/.
local license_texts = {
	"BSD-2-Clause",
	"BSD-3-Clause",
	"BSD-4-Clause-UC",
	"GPL-1.0-or-later",
	"GPL-2.0-only",
	"GPL-2.0-or-later",
	"GPL-3.0-or-later",
	"LGPL-3.0-linking-exception",
	"LGPL-3.0-or-later",
	"Linux-man-pages-1-para",
	"Linux-man-pages-copyleft",
	"Linux-man-pages-copyleft-2-para",
	"Linux-man-pages-copyleft-var",
	"MIT",
}

function package(args)
	local sub = (args and args.sub) or "main"
	stage()

	if sub == "main" or sub == "" then
		-- Arch Linux's man-pages-utils pages, plus git-bisect-rebase.1, whose
		-- program goes there too.
		cmd(
			[[
			mkdir -p "$ROOT/usr/share"
			cp -a staged/usr/share/man "$ROOT/usr/share/"
			for page in diffman-git grepc grepc_c mansect mansectf pdfman sortman git-bisect-rebase; do
				rm -f "$ROOT/usr/share/man/man1/$page.1"
			done
		]],
			opts
		)
		for _, text in ipairs(license_texts) do
			zlicense("man-pages-" .. version .. "/LICENSES/" .. text .. ".txt")
		end
	elseif sub == "utils" then
		cmd(
			[[
			mkdir -p "$ROOT/usr/share/man/man1"
			cp -a staged/usr/bin "$ROOT/usr/"
			for page in diffman-git grepc grepc_c mansect mansectf pdfman sortman git-bisect-rebase; do
				cp -a "staged/usr/share/man/man1/$page.1" "$ROOT/usr/share/man/man1/"
			done
		]],
			opts
		)
		zlicense("man-pages-" .. version .. "/LICENSES/GPL-3.0-or-later.txt")
	end
end

function test()
	cmd(
		[[
		man="$ROOT/usr/share/man"
		if [ -d "$man/man2" ]; then
			test -f "$man/man2/open.2"
			test -f "$man/man3/printf.3"
			test -f "$man/man7/signal.7"
			grep -q '^\.TH open 2' "$man/man2/open.2"
			test ! -e "$man/man5/passwd.5"
		else
			bash -n "$ROOT/usr/bin/mansect"
			sh -n "$ROOT/usr/bin/sortman"
		fi
	]],
		opts
	)
	return true
end
