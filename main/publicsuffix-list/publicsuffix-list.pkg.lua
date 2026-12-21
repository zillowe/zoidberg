local version = ZOI.VERSION or "20261204.1400"
local sh = REQUIRE("sh")
-- The list has no releases (Arch Linux builds a pinned git commit); this is
-- Debian's orig tarball of the upstream git tree (a snapshot named after
-- the commit date and time), fetched from Debian's mirror and pinned by the
-- hash Debian's signed .dsc lists (SHA256). Upstream signs nothing.
local sha256 = "cbc1812561e961a0bb22f5a737ea5b89db020d4c65cf988541d0b680cdee43d5"

-- The Public Suffix List as Arch Linux packages it: the list
-- (public_suffix_list.dat, with Arch's effective_tld_names.dat link) and
-- its test vectors (test_psl.txt) in /usr/share/publicsuffix. @core/libpsl
-- builds its built-in list from it and reads it at run time.

metadata({
	name = "publicsuffix-list",
	repo = "main",
	version = version,
	revision = "1",
	description = "Cross-vendor public domain suffix database",
	website = "https://publicsuffix.org/",
	git = "https://github.com/publicsuffix/list",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mozilla and the Public Suffix List contributors",
		website = "https://publicsuffix.org/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		files = { "/usr/share/publicsuffix/public_suffix_list.dat" },
		hints = { dnf = "publicsuffix-list", pacman = "publicsuffix-list", apt = "publicsuffix" },
	},
	tags = { "data", "dns", "networking", "web" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/p/publicsuffix/publicsuffix_" .. version .. ".orig.tar.gz",
			name = "publicsuffix-" .. version .. ".tar.gz",
			sha256 = sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
				},
			},
		},
	},
})

local src = "publicsuffix-" .. version

function package()
	-- As Arch Linux's package().
	sh.run(
		[[
		d="$ROOT/usr/share/publicsuffix"
		install -Dm644 "$SRC/public_suffix_list.dat" "$SRC/tests/test_psl.txt" -t "$d"
		ln -s public_suffix_list.dat "$d/effective_tld_names.dat"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- The list has its ICANN and private sections and well-known
	-- suffixes; the test vectors are libpsl's format.
	sh.run([[
		d="$ROOT/usr/share/publicsuffix"
		f="$d/effective_tld_names.dat"
		test "$(readlink "$f")" = public_suffix_list.dat
		grep -q '^// ===BEGIN ICANN DOMAINS===' "$f"
		grep -q '^// ===BEGIN PRIVATE DOMAINS===' "$f"
		grep -qx 'co.uk' "$f"
		grep -qx 'com' "$f"
		grep -q '^checkPublicSuffix(' "$d/test_psl.txt"
	]])
	return true
end
