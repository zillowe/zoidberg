local version = ZOI.VERSION or "3.10.22"
local autotools = REQUIRE("autotools")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball on SourceForge; the hash is Arch Linux's
-- sha512sums. Upstream signs nothing.
local sha512 =
	"4730dfdbab4f8095396c337578ed69bdaae52955ad468db50b52af8ad2846ecd6cfc05eb3ac0d03838c1c32ea60126f14a22b93e8181c06b9546456f3937ff76"

-- ARJ, a free and portable clone of the ARJ archiver, as Arch Linux builds
-- it: Arch's nine patches (patches/, from Debian: 64-bit, alignment and
-- format-string fixes and the fixes for CVE-2015-0556, CVE-2015-0557 and
-- CVE-2015-2782), the GNU build files regenerated with autoconf and fresh
-- config.guess/config.sub from @core/automake, and a serial make (the
-- makefile's generated-source steps race). Ark (@main/kde/ark) and Krusader
-- (@main/kde/krusader) run arj for .arj archives. Upstream ships no test
-- suite; test() archives, lists and extracts a file with the staged arj.

metadata({
	name = "arj",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Free and portable clone of the ARJ archiver",
	website = "https://arj.sourceforge.net/",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ARJ Software Russia",
		website = "https://arj.sourceforge.net/",
	},
	bins = { "arj", "arjdisp", "rearj", "arj-register" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "arj" },
		hints = { dnf = "arj", pacman = "arj", apt = "arj" },
	},
	tags = { "archive", "compression", "arj", "cli" },
	sources = {
		{
			url = {
				"https://downloads.sourceforge.net/arj/arj-" .. version .. ".tar.gz",
				"https://deb.debian.org/debian/pool/main/a/arj/arj_" .. version .. ".orig.tar.gz",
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
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/patch",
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

local src = "arj-" .. version
-- Arch Linux's patches, in its order.
local patches = {
	"0001-arches-align.patch",
	"0002-no-remove-static-const.patch",
	"0003-64-bit-clean.patch",
	"0004-custom-printf.patch",
	"0005-CVE-2015-0556-symlink-traversal.patch",
	"0006-CVE-2015-0557-dir-traversal.patch",
	"0007-CVE-2015-2782-buffer-overflow.patch",
	"0008-security-format.patch",
	"0009-use-safe-strcpy.patch",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- As Arch Linux: regenerate configure (the patches change
		-- configure.in) and take current config.guess and config.sub.
		sh.run(
			[[
			cd "$SRC/gnu"
			aclocal
			autoconf
			rm -f config.guess config.sub
			cp "$(ls -d /usr/share/automake-* | tail -n1)"/config.guess .
			cp "$(ls -d /usr/share/automake-* | tail -n1)"/config.sub .
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			export CFLAGS="${CFLAGS:-} -Wno-implicit-function-declaration"
			(cd gnu && ./configure --prefix=/usr)
			make -j1 prepare
			make -j1
		]],
			{ SRC = src }
		)
	end)
end

function package()
	autotools.install(src)
	zlicense(src .. "/doc/COPYING")
end

function test()
	-- An archive written with the staged arj lists and extracts the file
	-- unchanged.
	sh.run([[
		w="$(mktemp -d "$PWD/arj-test.XXXXXX")"
		cd "$w"
		echo zoi-42 > hello.txt
		"$ROOT/usr/bin/arj" a -y t.arj hello.txt
		"$ROOT/usr/bin/arj" l t.arj | grep -q 'hello.txt'
		"$ROOT/usr/bin/arj" t t.arj
		mkdir out && cd out
		"$ROOT/usr/bin/arj" e -y ../t.arj
		test "$(cat hello.txt)" = zoi-42
		cd / && rm -rf "$w"
		test -x "$ROOT/usr/bin/rearj"
		ls "$ROOT"/usr/share/man/man1/arj.1* >/dev/null
	]])
	return true
end
