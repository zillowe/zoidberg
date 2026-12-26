local version = ZOI.VERSION or "1.1.25"
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's first upload of the release, from Fedora's copy (sha512 as in
-- Fedora's sources file). Upstream's server now has a second one: the same
-- files without the plocate-1.1.25 directory. Upstream signs nothing.
local sha512 =
	"ad0bb2df0f7552bca1e498a161dfad6cfed55cf49658469da657e1f7f828bf14fafd46969552e8c1d126c32ab76aa4490e60793bf735f41e2526e7767b86a308"

-- plocate, a much faster locate (posting lists compressed with zstd,
-- io_uring for parallel reads), with its own updatedb, as Arch Linux
-- builds it: the systemd timer and service for updatedb (no cron job),
-- Arch's patch (patches/) that drops the timer's [Install] section, which
-- the package enables through timers.target.wants instead, the locate
-- group (files/plocate.sysusers, GID 21 as Arch) and the database file
-- (files/plocate.tmpfiles), Arch's /etc/updatedb.conf (files/, Arch's
-- pacman directory left out of PRUNEPATHS) and the locate and mlocate
-- names. plocate is setgid locate so users find only files they may see.
-- KDE's file-search integrations (Baloo is separate) and Fedora's
-- default install use it.

metadata({
	name = "plocate",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Alternative to locate, faster and compatible with mlocate's database",
	website = "https://plocate.sesse.net",
	git = "https://git.sesse.net/?p=plocate",
	license = "GPL-2.0-or-later AND GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Steinar H. Gunderson",
		website = "https://plocate.sesse.net",
	},
	bins = { "plocate", "locate", "mlocate", "plocate-build", "updatedb" },
	provides = { "locate", "mlocate" },
	conflicts = { "mlocate" },
	backup = { "${usrroot}/etc/updatedb.conf" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "plocate", "locate" },
		hints = { dnf = "plocate", pacman = "plocate", apt = "plocate" },
	},
	tags = { "c++", "cli", "search", "filesystem" },
	sources = {
		{
			url = "https://src.fedoraproject.org/repo/pkgs/rpms/plocate/plocate-" .. version .. ".tar.gz/sha512/"
				.. sha512
				.. "/plocate-"
				.. version
				.. ".tar.gz",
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
					"zoi:@core/liburing",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					-- the unit directory
					"zoi:@core/systemd",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/liburing",
			"zoi:@core/systemd",
			"zoi:@core/zstd",
		},
	},
})

local src = "plocate-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/plocate-fix-updatedb.timer.patch"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dinstall_cron=false",
			"-Dinstall_systemd=true",
			"-Dlocategroup=locate",
		})
		meson.compile("build")
	end)
end

function package()
	meson.install("build")
	sh.run([[
		chmod 2755 "$ROOT/usr/bin/plocate"
		install -Dm644 "$PKGLUADIR/files/plocate.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/plocate.conf"
		install -Dm644 "$PKGLUADIR/files/plocate.sysusers" "$ROOT/usr/lib/sysusers.d/plocate.conf"
		install -Dm644 "$PKGLUADIR/files/updatedb.conf" "$ROOT/etc/updatedb.conf"
		ln -sf plocate "$ROOT/usr/bin/mlocate"
		ln -sf plocate "$ROOT/usr/bin/locate"
		m="$(ls "$ROOT"/usr/share/man/man1/locate.1* | head -n 1)"
		ln -sf "$(basename "$m")" "$ROOT/usr/share/man/man1/plocate.${m##*/locate.}"
		install -d "$ROOT/usr/lib/systemd/system/timers.target.wants"
		ln -s ../plocate-updatedb.timer "$ROOT/usr/lib/systemd/system/timers.target.wants/plocate-updatedb.timer"
	]])
	-- As Arch Linux: plocate is setgid locate (the group comes from
	-- usr/lib/sysusers.d/plocate.conf).
	zchown("${usrroot}/usr/bin/plocate", "root", "locate")
	zlicense(src .. "/COPYING")
	zdoc(src .. "/README")
	zdoc(src .. "/NEWS")
end

function test()
	-- Upstream has no tests: the staged updatedb indexes a directory tree
	-- into a database of its own (no privileges needed with -l 0), and
	-- plocate finds files in it by substring, by glob and by regex.
	sh.run(
		[[
		B="$ROOT/usr/bin"
		"$B/plocate" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/plocate-test.XXXXXX")"
		mkdir -p "$w/tree/a/b"
		touch "$w/tree/a/b/zoi-needle.txt" "$w/tree/a/other.txt"
		"$B/updatedb" -l 0 -U "$w/tree" -o "$w/db" --prunepaths "" --prunenames "" --prunefs ""
		"$B/plocate" -d "$w/db" zoi-needle | grep -qx "$w/tree/a/b/zoi-needle.txt"
		test "$("$B/plocate" -d "$w/db" -c '*.txt')" = 2
		"$B/plocate" -d "$w/db" --regex 'other\.txt$' | grep -q other.txt
		rm -rf "$w"
		test -g "$B/plocate"
		test -L "$ROOT/usr/lib/systemd/system/timers.target.wants/plocate-updatedb.timer"
		if grep -q '^\[Install\]' "$ROOT/usr/lib/systemd/system/plocate-updatedb.timer"; then exit 1; fi
		grep -q '^g locate 21' "$ROOT/usr/lib/sysusers.d/plocate.conf"
	]],
		{ VER = version }
	)
	return true
end
