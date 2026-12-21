local version = ZOI.VERSION or "1.0.11"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Arch Linux's imake bundles five X.Org utilities, each from its release
-- tarball; every hash is the sha512 in Arch Linux's PKGBUILD.
local sha512 =
	"fc432aeec91ec6f8bf5fedfb794da500f312fbf377226d93c9e0dfac4e339feab9c538b2a97d8c973ce38ef392865e5f56aed695d2746bb706a302470b1af451"
local gccmakedep_version = "1.0.4"
local gccmakedep_sha512 =
	"7665923de51256720e7ae73c09f3c8c908c5cda2e204afac60e3c1ef45c7211cee303629ab9e53171df2a37765944a8a85a654bb1b2e90df9f497dff7d9d29a8"
local lndir_version = "1.0.5"
local lndir_sha512 =
	"f6c1498ed0d867d4aa98ef098a9ab57027ac4e852f688b2c1695a3c9ca571b927bc401925e3bd7951fbf0db54798a55f838c4a4ad113dafd95d811ba61551061"
local makedepend_version = "1.0.9"
local makedepend_sha512 =
	"68d289656314dc9f12c792d0e394cfbc95404a0d01155dbcb38313d451b506da48a3d44183f568a2cbb2b1d1da9e26703a0d92f2bb658f72fc968eeb03bf2fe8"
local cf_version = "1.0.8"
local cf_sha512 =
	"cc633af889cd82346c3098df9185245c21aa9db7484343f8be9719f6e0b1fc0a9b09afb13b9b864668aa51944f2da797bbe896c807f629e89fc91506e6e63fb9"
-- imake itself is signed by Alan Coopersmith's current key (listed by Arch
-- Linux) and checked against it. The other four are signed with his
-- earlier key (4A193C06D35E7C670FA4EF0BA2FB9E081F2D130E), a DSA-1024 key
-- bound with SHA-1 self-signatures that Zoi's verifier rejects; their
-- pinned hashes are the trust anchor.
local signing_key = "3AB285232C46AE43D8E192F4DAB0F78EA6E7E2D2"

-- The imake build system, as Arch Linux's imake packages it: imake, xmkmf
-- and ccmakedep/mergelib/revpath, the X.Org configuration files
-- (xorg-cf-files, with Arch's Linux defaults patch: /usr prefix,
-- /usr/share/X11/app-defaults, /usr/share/fonts; patches/), gccmakedep,
-- lndir and makedepend, each regenerated with autoreconf as Arch does. The
-- licence is the text Arch collected from upstream (patches/). Old X
-- programs build with it: @main/x11-ssh-askpass.

metadata({
	name = "imake",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X.Org imake program and related utilities",
	website = "https://gitlab.freedesktop.org/xorg/util/imake",
	git = "https://gitlab.freedesktop.org/xorg/util/imake",
	license = "MIT-open-group AND HPND",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = {
		"ccmakedep",
		"cleanlinks",
		"gccmakedep",
		"imake",
		"lndir",
		"makedepend",
		"makeg",
		"mergelib",
		"mkdirhier",
		"mkhtmlindex",
		"revpath",
		"xmkmf",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "imake", "xmkmf" },
		hints = { dnf = "imake", pacman = "imake", apt = "xutils-dev" },
	},
	tags = { "x11", "xorg", "build-system", "cli" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/archive/individual/util/imake-" .. version .. ".tar.xz",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
		{
			url = "https://xorg.freedesktop.org/releases/individual/util/gccmakedep-" .. gccmakedep_version .. ".tar.xz",
			sha512 = gccmakedep_sha512,
		},
		{
			url = "https://xorg.freedesktop.org/releases/individual/util/lndir-" .. lndir_version .. ".tar.xz",
			sha512 = lndir_sha512,
		},
		{
			url = "https://xorg.freedesktop.org/releases/individual/util/makedepend-" .. makedepend_version .. ".tar.xz",
			sha512 = makedepend_sha512,
		},
		{
			url = "https://xorg.freedesktop.org/releases/individual/util/xorg-cf-files-" .. cf_version .. ".tar.xz",
			sha512 = cf_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/font-util",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	runtime = {
		required = {
			-- xmkmf runs imake through the C preprocessor
			"zoi:@core/gcc",
			"zoi:@core/glibc",
			"zoi:@core/make",
		},
		-- As Arch Linux.
		optional = {
			"zoi:@core/perl: mkhtmlindex",
		},
	},
})

local dirs = {
	"imake-" .. version,
	"gccmakedep-" .. gccmakedep_version,
	"lndir-" .. lndir_version,
	"makedepend-" .. makedepend_version,
	"xorg-cf-files-" .. cf_version,
}
local dir_list = table.concat(dirs, " ")

function prepare()
	-- Arch Linux's prepare().
	once.run("prepared", function()
		sh.run(
			[[patch -d "$CF" -p1 -i "$PKGLUADIR/patches/linuxconfig.patch"]],
			{ CF = "xorg-cf-files-" .. cf_version }
		)
	end)
end

function build()
	-- Arch Linux's build(): each tree regenerated and built.
	once.run("built", function()
		sh.run(
			[[
			for d in $DIRS; do
				(
					cd "$d"
					autoreconf -fi
					./configure --prefix=/usr --mandir=/usr/share/man
					make -j"$(nproc)"
				)
			done
		]],
			{ DIRS = dir_list }
		)
	end)
end

function package()
	sh.run(
		[[
		for d in $DIRS; do
			make -C "$d" DESTDIR="$ROOT" install
		done
		cp "$PKGLUADIR/patches/license-from-upstream" LICENSE-imake
	]],
		{ DIRS = dir_list }
	)
	zlicense("LICENSE-imake")
end

function test()
	-- xmkmf turns an Imakefile into a Makefile with the staged
	-- configuration files, and makedepend finds a header dependency.
	sh.run([[
		export PATH="$ROOT/usr/bin:$PATH"
		w="$(mktemp -d "$PWD/imake-test.XXXXXX")"
		cd "$w"
		printf 'SimpleProgramTarget(hello)\n' > Imakefile
		printf '#include "hello.h"\nint main(void) { return HELLO; }\n' > hello.c
		printf '#define HELLO 0\n' > hello.h
		imake -I"$ROOT/usr/lib/X11/config" -DUseInstalled -DTOPDIR=. -DCURDIR=.
		grep -q 'hello' Makefile
		makedepend -f- hello.c 2>/dev/null | grep -q 'hello.o: hello.h'
		cd - >/dev/null
		rm -rf "$w"
		test -f "$ROOT/usr/lib/X11/config/linux.cf"
		grep -q 'XappLoadDir.*/usr/share/X11/app-defaults' "$ROOT/usr/lib/X11/config/linux.cf"
	]])
	return true
end
