local version = ZOI.VERSION or "1.4.3"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.4.3 tag (as Arch Linux builds); the hash
-- matches Alpine Linux's APKBUILD and Gentoo's Manifest (sha512).
-- Upstream signs nothing.
local sha512 =
	"90437e9114ad18b4137a490111be672d613c141ea8ee43cbf3c3a4ee3f80c620150926a91ec3f52467ed8efce989b1035f72d02a013d335cca5a052b6c0733f8"

-- symlinks scans directories for dangling, absolute, messy and
-- cross-filesystem symbolic links and can convert or delete them, as
-- Arch Linux builds it, with Arch's patch (patches/) that passes LDFLAGS.

metadata({
	name = "symlinks",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Symbolic link maintenance utility",
	website = "https://github.com/brandt/symlinks",
	git = "https://github.com/brandt/symlinks",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Mark Lord and J. Brandt Buckley",
		website = "https://github.com/brandt/symlinks",
	},
	bins = { "symlinks" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "symlinks" },
		hints = { dnf = "symlinks", pacman = "symlinks", apt = "symlinks" },
	},
	tags = { "c", "cli", "filesystem" },
	sources = {
		{
			url = "https://github.com/brandt/symlinks/archive/v" .. version .. ".tar.gz",
			name = "symlinks-" .. version .. ".tar.gz",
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

local src = "symlinks-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/respect-ldflags.patch"]], { SRC = src })
	end)
end

function build()
	sh.run([[make -C "$SRC"]], { SRC = src })
end

function package()
	sh.run(
		[[
		install -Dm755 "$SRC/symlinks" -t "$ROOT/usr/bin"
		install -Dm644 "$SRC/symlinks.8" -t "$ROOT/usr/share/man/man8"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream has no tests: a dangling link, an absolute link and a
	-- relative one, reported as such, and the absolute one converted to a
	-- relative link with -c.
	sh.run([[
		S="$ROOT/usr/bin/symlinks"
		w="$(mktemp -d "$PWD/symlinks-test.XXXXXX")"
		touch "$w/target"
		ln -s "$w/target" "$w/abs"
		ln -s target "$w/rel"
		ln -s missing "$w/dangling"
		out="$("$S" -v "$w")"
		printf '%s\n' "$out"
		printf '%s\n' "$out" | grep -q '^absolute: .*/abs -> '
		printf '%s\n' "$out" | grep -q '^relative: .*/rel -> target'
		printf '%s\n' "$out" | grep -q '^dangling: .*/dangling -> missing'
		"$S" -c "$w" >/dev/null
		test "$(readlink "$w/abs")" = target
		rm -rf "$w"
	]])
	return true
end
