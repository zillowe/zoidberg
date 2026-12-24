local version = ZOI.VERSION or "7.5.7"
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Fedora's sources file and
-- Alpine Linux's APKBUILD (sha512). Arch Linux builds the git tag (and so
-- regenerates the manuals with po4a); the tarball ships them built.
local sha512 =
	"f3a466bfb92459a4be4c784a74739aed37e3b1fde89978401030d7afcaf116ff03f60f26631b7e269d3cd850fd359f656403970fef13365fddabc1529e7377a8"

-- dos2unix, unix2dos, mac2unix and unix2mac, as Arch Linux builds them:
-- line-break conversion with UTF-16 and code page support, translated
-- messages and manual pages.

metadata({
	name = "dos2unix",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Text file format converter",
	website = "https://waterlander.net/dos2unix/",
	git = "https://git.code.sf.net/p/dos2unix/dos2unix",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Erwin Waterlander",
		website = "https://waterlander.net/dos2unix/",
	},
	bins = { "dos2unix", "unix2dos", "mac2unix", "unix2mac" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dos2unix", "unix2dos" },
		hints = { dnf = "dos2unix", pacman = "dos2unix", apt = "dos2unix" },
	},
	tags = { "c", "cli", "text" },
	sources = {
		{
			url = {
				"https://waterlander.net/dos2unix/dos2unix-" .. version .. ".tar.gz",
				"https://downloads.sourceforge.net/dos2unix/dos2unix-" .. version .. ".tar.gz",
				"https://distfiles.gentoo.org/distfiles/42/dos2unix-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/make",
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
	test = {
		required = {
			-- upstream's test scripts
			"zoi:@core/perl",
		},
	},
})

local src = "dos2unix-" .. version

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)" LDFLAGS_USER="${LDFLAGS:-}"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" prefix=/usr install]], { SRC = src })
	zlicense(src .. "/COPYING.txt", "LICENSE")
end

function test()
	-- Upstream's tests (Perl's Test::Simple), then a round trip through
	-- the staged programs.
	sh.run(
		[[
		# prove is in Perl's own directory.
		PATH="$PATH:/usr/bin/core_perl" make -C "$SRC" check
		D="$ROOT/usr/bin"
		"$D/dos2unix" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/dos2unix-test.XXXXXX")"
		printf 'a\r\nb\r\n' > "$w/f"
		"$D/dos2unix" -q "$w/f"
		test "$(od -An -c "$w/f" | tr -d ' \n')" = 'a\nb\n'
		"$D/unix2dos" -q "$w/f"
		test "$(od -An -c "$w/f" | tr -d ' \n')" = 'a\r\nb\r\n'
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
