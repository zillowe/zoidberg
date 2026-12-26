local version = ZOI.VERSION or "5.23.2"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Debian's debianutils source tarball (a native Debian package, so this
-- is upstream's release); the hash matches Gentoo's Manifest (sha512).
-- Arch Linux builds the signed git tag of 5.24, for which no tarball hash
-- is published; Debian signs the .dsc, not the tarball.
local sha512 =
	"2ccc3993abee6be0b9e861d7937984a096a29a677584665f638e5a51057051d48fcc54283c1f43ab1179505298735600e5ebedd3b41386aa5bc697c8c91cef6e"

-- run-parts from Debian's debianutils: runs the scripts or programs in a
-- directory in lexical order, as cron's hourly, daily, weekly and monthly
-- directories need (@main/cronie). Built as Arch Linux builds its
-- run-parts package: only run-parts, with its translated manual pages
-- (po4a).

metadata({
	name = "run-parts",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Run scripts or programs in a directory",
	website = "https://salsa.debian.org/debian/debianutils",
	git = "https://salsa.debian.org/debian/debianutils",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Debian debianutils maintainers",
		website = "https://salsa.debian.org/debian/debianutils",
	},
	bins = { "run-parts" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "run-parts" },
		hints = { pacman = "run-parts", apt = "debianutils" },
	},
	tags = { "c", "cli", "system" },
	sources = {
		{
			url = "https://deb.debian.org/debian/pool/main/d/debianutils/debianutils_" .. version .. ".tar.xz",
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
					-- the translated manual pages
					"zoi:@core/po4a",
					"zoi:@core/tar",
					"zoi:@core/xz",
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

-- The directory the tarball unpacks to (debianutils-<version> or, for
-- some native uploads, debianutils).
-- Debian's tarballs name their directory differently ("work" here).
local find_src = [[SRC="$(dirname "$(ls */run-parts.c | head -n 1)")"; test -f "$SRC/run-parts.c"]]

function prepare()
	once.run("prepared", function()
		sh.run(find_src .. [[

			cd "$SRC"
			autoreconf -fi
		]])
	end)
end

function build()
	sh.run(find_src .. [[

		cd "$SRC"
		./configure --prefix=/usr
		make run-parts
		make -C po4a
	]])
end

function package()
	sh.run(find_src .. [[

		cd "$SRC"
		install -Dm755 run-parts "$ROOT/usr/bin/run-parts"
		install -Dm644 run-parts.8 "$ROOT/usr/share/man/man8/run-parts.8"
		for man in $(find po4a/ -name run-parts.8); do
			lang="$(basename "$(dirname "$man")")"
			install -Dm644 "$man" "$ROOT/usr/share/man/$lang/man8/run-parts.8"
		done
		cp debian/copyright ../run-parts.copyright
	]])
	zlicense("run-parts.copyright", "copyright")
end

function test()
	-- run-parts runs the executables of a directory in lexical order,
	-- skips names with dots (Debian's naming rule) and lists with --test.
	sh.run(
		find_src .. [[

		R="$ROOT/usr/bin/run-parts"
		# The version upstream's build files give (5.23.1 in 5.23.2).
		own="$(sed -n 's/^define(DEBIANUTILS_VERSION, *\(.*\))$/\1/p' "$SRC/acinclude.m4")"
		test -n "$own"
		"$R" --version | grep -F "$own"
		w="$(mktemp -d "$PWD/run-parts-test.XXXXXX")"
		mkdir "$w/d"
		printf '#!/bin/sh\necho b >> "%s/out"\n' "$w" > "$w/d/20-b"
		printf '#!/bin/sh\necho a >> "%s/out"\n' "$w" > "$w/d/10-a"
		printf '#!/bin/sh\necho skipped >> "%s/out"\n' "$w" > "$w/d/30.sh"
		chmod +x "$w/d/"*
		"$R" "$w/d"
		test "$(cat "$w/out")" = "$(printf 'a\nb')"
		test "$("$R" --test "$w/d" | wc -l)" = 2
		rm -rf "$w"
		ls "$ROOT"/usr/share/man/*/man8/run-parts.8 >/dev/null
	]],
		{ VER = version }
	)
	return true
end
