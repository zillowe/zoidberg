local version = ZOI.VERSION or "2.2.1"
-- Upstream publishes no tarball or signature. This is GitHub's archive of the
-- v2.2.1 tag, pinned by hash; it matches Fedora's sources and Alpine Linux's
-- APKBUILD (sha512).
local sha512 =
	"52513fc25b0db0b7c9c99aa63f6be4c495add350b9269fad67136f728d3399dbb54c5fa526d52c158c67956ded8980f1cc3624fc531a152b16c09caa3399be3b"

-- conmon, the container monitor podman runs beside every container (it holds
-- the terminal and logs, and records the exit code), as Arch Linux builds
-- it, with journald logging (libsystemd) and, as Fedora, the seccomp
-- notification support (libseccomp) and the manual page (go-md2man).

metadata({
	name = "conmon",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "OCI container runtime monitor",
	website = "https://github.com/containers/conmon",
	git = "https://github.com/containers/conmon",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Containers Organization",
		website = "https://github.com/containers/conmon",
	},
	bins = { "conmon" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "conmon" },
		hints = { dnf = "conmon", pacman = "conmon", apt = "conmon" },
	},
	tags = { "c", "containers" },
	sources = {
		{
			url = "https://github.com/containers/conmon/archive/v" .. version .. ".tar.gz",
			name = "conmon-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/glib2:devel",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

local src = "conmon-" .. version
-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { SRC = src, VER = version } }

function build()
	cmd(
		[[
		cd "$SRC"
		make PREFIX=/usr LIBEXECDIR=/usr/lib GIT_COMMIT="v$VER"
		make docs
		# The optional parts were found (the Makefile tests for them);
		# seccomp notification uses libseccomp's headers only.
		readelf -d bin/conmon | grep -q 'libsystemd\.so'
		grep -q 'Failed to initialize seccomp notify plugins' bin/conmon
	]],
		opts
	)
end

function package()
	cmd(
		[[
		install -Dm755 "$SRC/bin/conmon" "$ROOT/usr/bin/conmon"
	]],
		opts
	)
	zman(src .. "/docs/conmon.8")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests need a container runtime and root; the staged
	-- monitor reports its version and refuses to start without a container.
	cmd(
		[[
		c="$ROOT/usr/bin/conmon"
		"$c" --version | grep -qF "conmon version $VER"
		! "$c" >/dev/null 2>&1
	]],
		opts
	)
	return true
end
