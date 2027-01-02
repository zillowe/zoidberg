local version = ZOI.VERSION or "2.3.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD
-- (sha512). Upstream publishes no signature.
local sha512 =
	"7bbb73b6ef2949b2b2588cc343716ba0c7141822ac1f85829169a8fa29c7562f7b44b42e68a7a74e74e2ec7331a677d49f5b0eff7d5bc563bb1d83f043c8efd2"

-- Paper size handling, as Arch Linux builds it: libpaper with paper and
-- paperconf, plus localepaper (files/, Arch Linux's copy with the same
-- sha256, as Debian builds it: the current locale's paper size, which
-- libpaper runs when no paper size is configured), the system-wide
-- /etc/papersize Arch Linux adds (read by office programs) and the
-- /etc/libpaper.d directory other packages put hooks in. Upstream's tests
-- run in test().
-- Split into main (the library, the programs and the configuration) and
-- dev (header and .so link).

metadata({
	name = "libpaper",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for handling paper sizes",
	website = "https://github.com/rrthomas/libpaper",
	git = "https://github.com/rrthomas/libpaper",
	license = "LGPL-2.1-or-later AND GPL-3.0-or-later AND MIT AND FSFAP",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Reuben Thomas, Yves Arrouye and the libpaper contributors",
		website = "https://github.com/rrthomas/libpaper",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "paper", "paperconf" },
		dev = {},
	},
	sub_provides = {
		main = { "libpaper.so" },
		dev = {},
	},
	sub_backup = {
		main = { "${usrroot}/etc/papersize" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libpaper.so.2" },
			commands = { "paper" },
			hints = { dnf = "libpaper", pacman = "libpaper", apt = "libpaper2" },
		},
	},
	tags = { "c", "library", "printing", "paper" },
	sources = {
		{
			url = "https://github.com/rrthomas/libpaper/releases/download/v"
				.. version
				.. "/libpaper-"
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
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@main/libpaper",
				},
			},
		},
	},
})

local src = "libpaper-" .. version
local dev_files = { "usr/include", "usr/lib/libpaper.so" }

function prepare()
	once.run("prepared", function()
		sh.run([[cp "$PKGLUADIR/files/localepaper.c" "$SRC/src/"]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--sysconfdir=/etc", "--sbindir=/usr/bin", "--disable-static" })
		autotools.make(src)
		-- localepaper, linked with gnulib as Arch Linux does.
		sh.run(
			[[
			cd "$SRC/src"
			${CC:-gcc} ${CFLAGS:-} ${LDFLAGS:-} -I.. -Ilibgnu -o localepaper localepaper.c libgnu/.libs/libgnupaper.a
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	sh.run(
		[[
		install -Dm755 "$SRC/src/localepaper" "$ROOT/usr/lib/localepaper"
		install -dm755 "$ROOT/etc/libpaper.d"
		echo '# Simply write the paper name. See man 1 paper and "paper --no-size --all" for possible values' \
			> "$ROOT/etc/papersize"
	]],
		{ SRC = src }
	)
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING-GPL-3")
	zlicense(src .. "/COPYING-MIT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Arch Linux's check()), then the staged programs
		-- answer for a configured and a named paper size.
		main = [[
			make -C "$SRC" -k check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libpaper.so.2"
			# The staged paperspecs, read as the user's: the system's are
			# looked up in /etc.
			export XDG_CONFIG_HOME="$ROOT/etc"
			PAPERSIZE=a4 "$ROOT/usr/bin/paper" | grep -q '^A4'
			"$ROOT/usr/bin/paper" --unit=mm letter | grep -q '215.9x279.4 mm'
			PAPERSIZE=letter "$ROOT/usr/bin/paperconf" | grep -qi 'letter'
			test -x "$ROOT/usr/lib/localepaper"
			test -f "$ROOT/etc/papersize"
			test -d "$ROOT/etc/libpaper.d"
		]],
		dev = [[
			test -f "$ROOT/usr/include/paper.h"
			test -L "$ROOT/usr/lib/libpaper.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
