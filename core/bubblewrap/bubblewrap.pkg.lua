local version = ZOI.VERSION or "0.13.1"
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- The release's tarball; its sha256 matches the one in upstream's release
-- notes.
local sha512 =
	"8c8b7e2ec0362e60e88674a1ffb001a9cc7e4107d754ba0db262fe4f14453df2c9a2f0f18a9267f56f0c89d97cdf7f2e244315e86d03b1404477f21e8184dd1c"

-- As Arch Linux builds it: no SELinux, and the oldest kernel bwrap must
-- run on set to linux-lts's. Not setuid, as both Arch Linux and Rocky
-- Linux ship it: it relies on unprivileged user namespaces. Rocky Linux's
-- CVE-2026-87766 patch for 0.10.0 is upstream since 0.12.

metadata({
	name = "bubblewrap",
	repo = "core",
	version = version,
	revision = "5",
	debug = { sub_package = true },
	description = "Unprivileged sandboxing tool",
	website = "https://github.com/containers/bubblewrap",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Bubblewrap developers",
		website = "https://github.com/containers/bubblewrap",
	},
	bins = { "bwrap" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "bwrap" },
		hints = { dnf = "bubblewrap", pacman = "bubblewrap" },
	},
	tags = { "c", "cli", "sandbox", "security" },
	sources = {
		{
			url = "https://github.com/containers/bubblewrap/releases/download/v" .. version .. "/bubblewrap-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash-completion",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/libcap",
					"zoi:@core/libxslt",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					-- upstream's tests
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/libcap",
		},
	},
})

local src = "bubblewrap-" .. version

function build()
	-- assume_kernel: the oldest kernel bwrap may run on (major.minor.0 of
	-- linux-lts, as Arch Linux), so newer kernel interfaces are used
	-- without fallbacks for older ones. Optimised, with debugging
	-- information for the debug package (the module's plain build type
	-- adds no flags of its own).
	meson.setup(src, "build", {
		"-Doptimization=2",
		"-Ddebug=true",
		"-Dassume_kernel=6.18.0",
		"-Dselinux=disabled",
	})
	meson.compile("build")
end

function package()
	meson.install("build")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests need unprivileged user namespaces, which some build
	-- sandboxes do not allow (Arch Linux runs them and ignores failures
	-- for that reason): they run, and must pass, where bwrap can make a
	-- user namespace, and are skipped with a note elsewhere.
	sh.run([[
		if build/bwrap --unshare-user --ro-bind / / true 2>/dev/null; then
			meson test -C build --print-errorlogs
		else
			echo "No unprivileged user namespaces here: upstream's tests do not run."
		fi
	]])
	-- The staged bwrap: its version, and where namespaces work, a sandbox
	-- with its own host name and no network but loopback.
	sh.run(
		[[
		b="$ROOT/usr/bin/bwrap"
		"$b" --version | grep -F "bubblewrap $VER"
		if "$b" --unshare-user --ro-bind / / true 2>/dev/null; then
			test "$("$b" --ro-bind / / --unshare-all --hostname zoi-sandbox --proc /proc --dev /dev \
				cat /proc/sys/kernel/hostname)" = zoi-sandbox
			test "$("$b" --ro-bind / / --unshare-net --proc /proc \
				awk -F: 'NR > 2 { gsub(/ /, "", $1); print $1 }' /proc/net/dev)" = lo
		fi
	]],
		{ VER = version }
	)
	return true
end
