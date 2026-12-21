local version = ZOI.VERSION or "1.9.5"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.9.5 tag, as Arch Linux downloads it; the hash
-- matches Arch Linux's PKGBUILD, Alpine Linux's APKBUILD and Fedora's
-- sources file (sha512). Upstream signs nothing.
local sha512 =
	"03734f005f3326900f3c08fa982c76245f1adb04babdf36f1471ab5c169807838215445f707758fe2a4b20299861effc1e66d8fcef661d8f04ae0e5c496f171c"

-- The daemon that spreads hardware interrupts over the CPUs, as Arch Linux
-- builds it: capabilities dropped with libcap-ng, NUMA awareness, systemd
-- (journal logging and the unit), the irqbalance-ui text interface
-- (ncurses), thermal events through libnl, and the environment file in
-- /usr/share/irqbalance (override it in /etc/irqbalance/irqbalance.env).

metadata({
	name = "irqbalance",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "IRQ balancing daemon for SMP systems",
	website = "https://github.com/irqbalance/irqbalance",
	git = "https://github.com/irqbalance/irqbalance",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Neil Horman and the irqbalance contributors",
		website = "https://github.com/irqbalance/irqbalance",
	},
	bins = { "irqbalance", "irqbalance-ui" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "irqbalance" },
		hints = { dnf = "irqbalance", pacman = "irqbalance", apt = "irqbalance" },
	},
	tags = { "c", "daemon", "performance", "interrupts" },
	sources = {
		{
			url = "https://github.com/irqbalance/irqbalance/archive/v" .. version .. ".tar.gz",
			name = "irqbalance-" .. version .. ".tar.gz",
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
					"zoi:@core/glib2",
					"zoi:@core/glib2:devel",
					"zoi:@core/libcap-ng",
					"zoi:@core/libnl",
					"zoi:@core/meson",
					"zoi:@core/ncurses",
					"zoi:@core/ninja",
					"zoi:@core/numactl",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@core/systemd:libs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libnl",
			"zoi:@core/ncurses",
			"zoi:@core/numactl",
			"zoi:@core/systemd",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "irqbalance-" .. version

function build()
	meson.setup(src, "build", { "-Dpkgconfdir=/usr/share/irqbalance" })
	meson.compile("build")
end

function package()
	meson.install("build")
	sh.run(
		[[install -Dm644 "$SRC/AUTHORS" "$SRC/README.md" -t "$ROOT/usr/share/doc/irqbalance/"]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests (as Arch Linux runs them), then the staged files.
	meson.test("build")
	sh.run(
		[[
		"$ROOT/usr/bin/irqbalance" --version 2>&1 | grep -F "$VER"
		test -x "$ROOT/usr/bin/irqbalance-ui"
		test -f "$ROOT/usr/lib/systemd/system/irqbalance.service"
		test -f "$ROOT/usr/share/irqbalance/irqbalance.env"
	]],
		{ VER = version }
	)
	return true
end
