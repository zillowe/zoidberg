local version = ZOI.VERSION or "2.12"
local sh = REQUIRE("sh")
-- Upstream's release tarball, pinned by Fedora's sources file (sha512).
-- Upstream publishes no signature (Arch Linux pins the .tar.gz by sha256).
local sha512 =
	"df78cf931989b5e604e68e0bf00490782d385a575b51584e4be44535b6bde5f9e2abff14510f8f426670d9f6f1abfb5768da5e108bdefd6c9d0c8356a05164b5"

-- Removes preprocessor conditionals from code, as Arch Linux builds and
-- installs it (unifdef, unifdefall and the manual). WebKitGTK uses it at
-- build time to strip its installed headers.

metadata({
	name = "unifdef",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Selectively remove C preprocessor conditionals",
	website = "https://dotat.at/prog/unifdef/",
	git = "https://github.com/fanf2/unifdef",
	license = "BSD-2-Clause AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tony Finch",
		website = "https://dotat.at/",
	},
	bins = { "unifdef", "unifdefall" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "unifdef" },
		hints = { dnf = "unifdef", pacman = "unifdef", apt = "unifdef" },
	},
	tags = { "c", "cli", "build-tool", "preprocessor" },
	sources = {
		{
			url = "https://dotat.at/prog/unifdef/unifdef-" .. version .. ".tar.xz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- unifdefall is a shell script
			"zoi:@core/bash",
		},
	},
})

local src = "unifdef-" .. version

function build()
	-- As Arch Linux: the plain Makefile (version.h is generated from the
	-- release's version.sh, so no git is needed).
	sh.run([[# With _FORTIFY_SOURCE, glibc's fgets() returns NULL for a size of 1,
	# which unifdef takes for the end of the file.
	sed -i 's/if (fgets(tline + len, /if (len < MAXLINE - 1 \&\& fgets(tline + len, /' "$SRC/unifdef.c"
	grep -qF 'len < MAXLINE - 1' "$SRC/unifdef.c"
	# constexpr is a variable there, and a keyword since C23.
	make -C "$SRC" clean && make -C "$SRC" CFLAGS="${CFLAGS:-} -std=gnu17"]], { SRC = src })
end

function package()
	-- Installed as Arch Linux installs it (upstream's install target
	-- defaults to $HOME and adds a unifdefall.1 link Arch Linux leaves out).
	sh.run(
		[[
		cd "$SRC"
		install -Dm755 unifdef -t "$ROOT/usr/bin"
		install -Dm755 unifdefall.sh "$ROOT/usr/bin/unifdefall"
		install -Dm644 unifdef.1 -t "$ROOT/usr/share/man/man1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (tests/*.sh against the built binary), then the
	-- staged unifdef resolving a conditional.
	sh.run(
		[[
		# outeperm writes into a read-only directory, which root can.
		if [ "$(id -u)" = 0 ]; then rm "$SRC"/tests/outeperm.*; fi
		make -C "$SRC" test
		printf '#ifdef ZOI\nyes\n#else\nno\n#endif\n' > unifdef-test.c
		"$ROOT/usr/bin/unifdef" -DZOI unifdef-test.c > unifdef-test.out || test $? -eq 1
		test "$(cat unifdef-test.out)" = yes
		"$ROOT/usr/bin/unifdef" -V 2>&1 | grep -qF "$VER"
		rm unifdef-test.c unifdef-test.out
	]],
		{ SRC = src, VER = version }
	)
	return true
end
