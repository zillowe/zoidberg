local version = ZOI.VERSION or "2.5"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The source Debian distributes in non-free (unace-nonfree_2.5.orig.tar.gz;
-- upstream, ACE Compression Software, is gone and published no source
-- download); the hash is Arch Linux's sha512sums. Nobody signs it.
local sha512 =
	"f7e9f3431f882160693cb55a90449e881aead9dc501bb4bb8303f04530bd3f6e1d84bbc2775d23e7c680e1e2d55a06872658c4b14c7bf51dd2db73fdcdea953b"

-- In extra: the Public UnAce Licence lets the source and binaries be freely
-- distributed (Debian's non-free and Arch Linux ship them), but forbids
-- using the code to re-create the ACE compression algorithm, so it is not
-- free software. Packaged so that ACE archives can be extracted (Krusader,
-- @main/kde/krusader, runs unace); published like any other package.
--
-- As Arch Linux builds it: Debian's patches (patches/: build only unace,
-- 64-bit and format-string fixes, no hang when stdin is not a terminal)
-- and Arch's missing-prototype fix. Upstream ships no tests; test() runs
-- the staged program.

metadata({
	name = "unace",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An extraction tool for the proprietary ace archive format",
	website = "https://web.archive.org/web/20170714193504/http://winace.com/",
	license = "LicenseRef-Public-UnAce",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "ACE Compression Software (Marcel Lemke)",
		website = "https://web.archive.org/web/20170714193504/http://winace.com/",
	},
	bins = { "unace" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "unace" },
		hints = { pacman = "unace", apt = "unace-nonfree" },
	},
	tags = { "archive", "ace", "extraction", "cli", "non-free" },
	sources = {
		{
			url = "https://ftp.debian.org/debian/pool/non-free/u/unace-nonfree/unace-nonfree_"
				.. version
				.. ".orig.tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/ncurses",
					"zoi:@core/patch",
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/ncurses",
		},
	},
})

local src = "unace-" .. version
-- Debian's patches, in Arch Linux's order.
local patches = {
	"0001-only-unace.patch",
	"0002-no-io-h.patch",
	"0003-gcc-call.patch",
	"0004-64bit.patch",
	"0005-warning-fixes.patch",
	"0006-format-security.patch",
	"0007-isatty.patch",
}

function prepare()
	once.run("prepared", function()
		for _, p in ipairs(patches) do
			sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/$P"]], { SRC = src, P = p })
		end
		-- As Arch Linux: declare BASE_UNINORM_CP850ToANSI, which is used
		-- before its definition (an error with C99 and later).
		sh.run(
			[[
			sed -i '/INT BASE_UNINORM_CP850ToUTF8NFD(UCHAR \*cp1252String\, INT len);/i INT BASE_UNINORM_CP850ToANSI(UCHAR *cp1252String, INT len);' \
				"$SRC/source/base/all/uninorm/uninorm.h"
			grep -q 'INT BASE_UNINORM_CP850ToANSI' "$SRC/source/base/all/uninorm/uninorm.h"
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC"]], { SRC = src })
	end)
end

function package()
	sh.run([[install -Dm755 "$SRC/unace" "$ROOT/usr/bin/unace"]], { SRC = src })
	zlicense(src .. "/licence")
end

function test()
	-- The staged program prints its banner and usage, and rejects a file
	-- that is not an ACE archive.
	sh.run([[
		out="$("$ROOT/usr/bin/unace" </dev/null 2>&1 || true)"
		echo "$out" | grep -qi 'unace'
		echo "$out" | grep -qi 'extract'
		w="$(mktemp -d "$PWD/unace-test.XXXXXX")"
		echo 'not an ace archive' > "$w/t.ace"
		! "$ROOT/usr/bin/unace" t "$w/t.ace" </dev/null
		rm -rf "$w"
	]])
	return true
end
