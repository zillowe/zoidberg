local version = ZOI.VERSION or "2.0.1"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no source tarball or signature. This is GitHub's archive
-- of the release tag; the hash matches Gentoo's Manifest (sha512).
local sha512 =
	"8a4bb19a82dbcfccb37f565d6087e4fc8c06ae1d214b6dc2924a9c02de252c12ec55bc29833c8bfe612b103e291e06b7c94f125e41935081012c4074771cf306"

-- Distrobox, containers of any Linux distribution integrated with the host
-- (home, Wayland, audio, devices, exported applications), as Arch Linux
-- builds it: the Go program, the shell scripts it runs inside the containers,
-- manual pages, icons, Bash and Z shell completions, and the documentation. It
-- runs on podman (Docker is not packaged). The modules are fetched in
-- prepare(), so the build is offline. Containers made by version 1 keep
-- working; `distrobox migrate` moves them to the new layout.

metadata({
	name = "distrobox",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Use any Linux distribution inside your terminal",
	website = "https://distrobox.it/",
	git = "https://github.com/89luca89/distrobox",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Luca Di Maio and the Distrobox contributors",
		website = "https://distrobox.it/",
	},
	bins = {
		"distrobox",
		"distrobox-assemble",
		"distrobox-create",
		"distrobox-enter",
		"distrobox-ephemeral",
		"distrobox-export",
		"distrobox-generate-entry",
		"distrobox-host-exec",
		"distrobox-init",
		"distrobox-list",
		"distrobox-ls",
		"distrobox-rm",
		"distrobox-stop",
		"distrobox-upgrade",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "distrobox" },
		hints = { dnf = "distrobox", pacman = "distrobox", apt = "distrobox" },
	},
	tags = { "go", "containers", "cli", "development" },
	sources = {
		{
			url = "https://github.com/89luca89/distrobox/archive/refs/tags/" .. version .. ".tar.gz",
			name = "distrobox-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/go",
					"zoi:@core/make",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dash",
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/util-linux",
			"zoi:@main/podman",
		},
	},
})

local src = "distrobox-" .. version
-- GOFLAGS are Arch Linux's.
local env = { SRC = src, VER = version, GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw" }

--- Exports Go's caches, in the build directory, before `script`.
local function with_go(script)
	return [[
		export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOFLAGS="$GOFLAGS"
		cd "$SRC"
	]] .. script
end

function prepare()
	once.run("prepared", function()
		sh.run(with_go("go mod download"), env)
	end)
end

function build()
	once.run("built", function()
		sh.run(with_go([[GOPROXY=off make build VERSION="$VER"]]), env)
	end)
end

function package()
	sh.run(
		with_go([[
		GOPROXY=off make install VERSION="$VER" PREFIX=/usr DESTDIR="$ROOT"
		find docs -name "*.md" -exec install -Dm644 -t "$ROOT/usr/share/doc/distrobox" {} +
	]]),
		env
	)
	zlicense(src .. "/COPYING.md")
end

function test()
	-- Upstream's tests, without the one that needs sudo (as Arch Linux) and one
	-- that root cannot run. Then the staged commands: each name of the program and the scripts for the
	-- inside of a container start.
	sh.run(
		with_go([[
		export GOPROXY=off CGO_ENABLED=0 HOME="$(mktemp -d)"
		go vet ./...
		go test -skip '^(TestPodman_makeCreateCommandRootful|TestExportBinaryProtectsExistingFiles)$' ./...
		b="$ROOT/usr/bin"
		"$b/distrobox" --version | grep -qF "$VER"
		for c in assemble create enter ephemeral generate-entry list ls rm stop upgrade; do
			test "$(readlink "$b/distrobox-$c")" = distrobox
			"$b/distrobox-$c" --help >/dev/null
		done
		for c in export host-exec init; do
			sh -n "$b/distrobox-$c"
			"$b/distrobox-$c" --version | grep -q "^distrobox: "
		done
		test -s "$ROOT/usr/share/man/man1/distrobox.1"
		test -f "$ROOT/usr/share/icons/hicolor/scalable/apps/terminal-distrobox-icon.svg"
	]]),
		env
	)
	return true
end
