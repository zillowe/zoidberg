local version = ZOI.VERSION or "3.3"
local sh = REQUIRE("sh")
-- GitHub's archive of the v3.3 tag; the hash matches Fedora's sources
-- file and Gentoo's Manifest (sha512). Upstream signs nothing.
local sha512 =
	"123291295000d4ce827c692a9ab5ebe300a61cb1dabf9af8bfffdd5f20363159e61a98670aac37ae087aa3639b4ec7dfdb5528aa8c3520f43225e9eae50270db"

-- lsb_release, the LSB distribution query program, in Thorsten Kukuk's
-- version that answers from os-release(5), as Fedora and Gentoo ship it.
-- Arch Linux instead builds the Linux Foundation's lsb-samples script
-- from a git commit and adds an /etc/lsb-release of its own; this one
-- needs no such file, so the answers always match /usr/lib/os-release
-- (@core/filesystem).

metadata({
	name = "lsb-release",
	repo = "main",
	version = version,
	revision = "1",
	description = "Linux Standard Base version reporting utility",
	website = "https://github.com/thkukuk/lsb-release_os-release",
	git = "https://github.com/thkukuk/lsb-release_os-release",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Free Standards Group and Thorsten Kukuk",
		website = "https://github.com/thkukuk/lsb-release_os-release",
	},
	bins = { "lsb_release", "lsb-release" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "lsb_release" },
		hints = { dnf = "lsb_release", pacman = "lsb-release", apt = "lsb-release" },
	},
	tags = { "shell", "cli", "system-info" },
	sources = {
		{
			url = "https://github.com/thkukuk/lsb-release_os-release/archive/v" .. version .. ".tar.gz",
			name = "lsb-release_os-release-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					-- the bundled help2man script, for the manual page
					"zoi:@core/perl",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- lsb_release is a shell script
			"zoi:@core/bash",
			-- /usr/lib/os-release
			"zoi:@core/filesystem",
		},
	},
})

local src = "lsb-release_os-release-" .. version

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run([[make -C "$SRC" install INSTALL_ROOT="$ROOT/usr"]], { SRC = src })
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no tests: a copy of the staged script pointed at an
	-- os-release file of its own (it reads /etc/os-release) answers from
	-- it.
	sh.run([[
		w="$(mktemp -d "$PWD/lsb-test.XXXXXX")"
		cat > "$w/os-release" <<'EOF'
NAME="Zoi Test"
ID=zoitest
VERSION_ID=42
PRETTY_NAME="Zoi Test 42"
VERSION_CODENAME=zoi
EOF
		sed "s|^INFO_DISTRIB_FILE=.*|INFO_DISTRIB_FILE=\"$w/os-release\"|" \
			"$ROOT/usr/bin/lsb_release" > "$w/lsb_release"
		grep -q "^INFO_DISTRIB_FILE=\"$w/os-release\"" "$w/lsb_release"
		L="$w/lsb_release"
		chmod +x "$L"
		test "$("$L" -si)" = ZoiTest
		test "$("$L" -sr)" = 42
		test "$("$L" -sc)" = zoi
		"$L" -sd | grep -q 'Zoi Test 42'
		test -L "$ROOT/usr/bin/lsb-release"
		ls "$ROOT"/usr/share/man/man1/lsb_release.1* >/dev/null
		rm -rf "$w"
	]])
	return true
end
