local version = ZOI.VERSION or "214"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the v214 tag; the hash matches Fedora's sources file
-- and Gentoo's Manifest (sha512). Upstream signs nothing. (Arch Linux
-- builds an older tag from git.kernel.org; this is the current release.)
local sha512 =
	"f393b6c32698546465f35ae3a902fa7f127d615129ee38be7b0a76229f413d0dfcff7467b8c85b56492ea6a64d0fcbdbbafe55b62764ee5dff23cfb41d4aacaf"

-- mcelog decodes and logs the machine check events (memory, cache and bus
-- errors) of x86-64 CPUs, and runs as a daemon to count corrected errors
-- and off-line failing memory pages. Built as Arch Linux builds it
-- (programs in /usr/bin, upstream's install with the configuration and
-- trigger scripts in /etc/mcelog, its systemd unit, logrotate rule and
-- cron helper). x86 only: machine checks of other architectures are
-- reported through other interfaces (this recipe is amd64 only).

metadata({
	name = "mcelog",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Print machine check event log from x86-64 kernel",
	website = "https://mcelog.org",
	git = "https://github.com/andikleen/mcelog",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Andi Kleen and the mcelog contributors",
		website = "https://mcelog.org",
	},
	bins = { "mcelog" },
	backup = { "${usrroot}/etc/mcelog/mcelog.conf" },
	scope = "system",
	scopes = { "system" },
	-- x86 only.
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "mcelog" },
		hints = { dnf = "mcelog", pacman = "mcelog", apt = "mcelog" },
	},
	tags = { "c", "daemon", "hardware", "x86" },
	sources = {
		{
			url = "https://github.com/andikleen/mcelog/archive/v" .. version .. ".tar.gz",
			name = "mcelog-" .. version .. ".tar.gz",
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
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			-- the trigger scripts
			"zoi:@core/bash",
			"zoi:@core/glibc",
		},
	},
})

local src = "mcelog-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: programs in /usr/bin. The archive has no git
		-- metadata, so the version is given to the build in .os_version
		-- (upstream's hook for distributions).
		sh.run(
			[[
			cd "$SRC"
			sed -i 's|sbin|bin|g' Makefile mcelog.cron mcelog.service
			printf 'v%s\n' "$VER" > .os_version
		]],
			{ SRC = src, VER = version }
		)
	end)
end

function build()
	sh.run([[make -C "$SRC" -j"$(nproc)"]], { SRC = src })
end

function package()
	sh.run(
		[[
		make -C "$SRC" install DESTDIR="$ROOT"
		install -Dm755 "$SRC/mcelog.cron" "$ROOT/usr/bin/mcelog.cron"
		install -Dm644 "$SRC/mcelog.logrotate" "$ROOT/etc/logrotate.d/mcelog"
		install -Dm644 "$SRC/mcelog.service" "$ROOT/usr/lib/systemd/system/mcelog.service"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's test suite injects machine checks through the kernel's
	-- mce-inject module (root only); Arch Linux runs no tests. The staged
	-- daemon decodes nothing without /dev/mcelog, but its options, unit,
	-- configuration and triggers are in place.
	sh.run(
		[[
		M="$ROOT/usr/bin/mcelog"
		"$M" --version 2>&1 | grep -F "v$VER"
		out="$("$M" --help 2>&1 || true)"
		printf '%s\n' "$out" | grep -q -- '--daemon'
		grep -q '^ExecStart=/usr/bin/mcelog' "$ROOT/usr/lib/systemd/system/mcelog.service"
		test -f "$ROOT/etc/mcelog/mcelog.conf"
		test -x "$ROOT/etc/mcelog/page-error-trigger"
		ls "$ROOT"/usr/share/man/man8/mcelog.8* >/dev/null
	]],
		{ VER = version }
	)
	return true
end
