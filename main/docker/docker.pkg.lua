local version = ZOI.VERSION or "29.10.2"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of the engine's (moby, docker-v29.10.2) and the CLI's
-- (v29.10.2) tags, pinned by hash; both match Fedora's sources and Alpine
-- Linux's APKBUILD (sha512). The Go modules are vendored in the tags.
local moby_sha512 =
	"48dbf2cb759d19711ac471ad00498f922a64863d15a49208ab6b553fba76838bea1fbf840119cc1cbe5961c6de9791340772ef27b0f10437b134a006fb8f3b4d"
local cli_sha512 =
	"61d80c597574a243e022cbe2215d3d631d9dee1f01f1c7a4c36ab7607f43b4d72ee01285c2e0e99bf60ef66879fe520f3a3dce96a6edc85a314659a6c43c2f47"

-- Docker, the container engine and its command line client, as Arch Linux
-- builds them:
--   main: dockerd and docker-proxy, docker.service and docker.socket and the
--         group docker; containers run by @main/containerd and @main/runc,
--         `--init` is @main/tini
--   cli:  the `docker` command, alone enough for a Docker on another
--         computer. `docker build` is @main/docker-buildx, `docker compose`
--         @main/docker-compose.
-- Nothing starts until docker.service or docker.socket is enabled.
--
-- Members of the group docker are root in all but name: they can start a
-- container that writes to any file of the host. Nobody is put in it.
--
-- As Fedora, containers are confined by SELinux where it is on
-- (--selinux-enabled; the policy is in @core/selinux-policy). Works next to
-- podman, whose own `docker` command (podman:docker) conflicts with the
-- real one, and with firewalld (a zone `docker`), but ports published by
-- containers are open to the network without a rule in firewalld. When
-- dockerd is what turns IP forwarding on, it sets the FORWARD policy to
-- DROP, which also stops podman's rootful bridges. Left off: rootless mode
-- (rootlesskit is not packaged; podman does this).

metadata({
	name = "docker",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Pack, ship and run any application as a lightweight container",
	website = "https://www.docker.com/",
	git = "https://github.com/moby/moby",
	-- As Fedora: Docker is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND MPL-2.0 AND (Apache-2.0 OR GPL-2.0-or-later)",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Docker, Inc. and the Moby contributors",
		website = "https://mobyproject.org/",
	},
	sub_packages = { "main", "cli" },
	main_subs = { "main" },
	sub_bins = {
		main = { "dockerd", "docker-init", "docker-proxy" },
		cli = { "docker" },
	},
	-- Both have /usr/bin/docker.
	sub_conflicts = {
		cli = { "podman:docker" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "dockerd" },
			hints = { dnf = "moby-engine", pacman = "docker", apt = "docker.io" },
		},
		cli = {
			commands = { "docker" },
			hints = { dnf = "docker-cli", pacman = "docker", apt = "docker-cli" },
		},
	},
	tags = { "go", "containers", "daemon", "cli" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/moby/moby/archive/docker-v" .. version .. ".tar.gz",
			name = "moby-docker-v" .. version .. ".tar.gz",
			sha512 = moby_sha512,
		},
		{
			url = "https://github.com/docker/cli/archive/v" .. version .. ".tar.gz",
			name = "docker-cli-" .. version .. ".tar.gz",
			sha512 = cli_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/btrfs-progs",
					"zoi:@core/gcc",
					"zoi:@core/go",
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
		sub_packages = {
			main = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/glibc",
					"zoi:@core/iproute2",
					"zoi:@core/iptables",
					"zoi:@core/kmod",
					"zoi:@core/libseccomp",
					"zoi:@core/nftables",
					"zoi:@core/systemd:libs",
					"zoi:@core/tar",
					"zoi:@core/xz",
					"zoi:@main/containerd",
					"zoi:@main/docker:cli",
					-- docker build: the CLI has no builder of its own
					"zoi:@main/docker-buildx",
					"zoi:@main/runc",
					"zoi:@main/tini",
				},
				optional = {
					"zoi:@core/apparmor: confining containers with AppArmor",
					"zoi:@core/btrfs-progs: the btrfs storage driver",
					"zoi:@core/git: building images from Git repositories",
					"zoi:@main/docker-compose: docker compose, several containers from one file",
				},
			},
			cli = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/glibc",
				},
				optional = {
					"zoi:@core/openssh: a Docker on another computer over SSH",
					"zoi:@main/docker-buildx: docker build",
					"zoi:@main/docker-compose: docker compose",
				},
			},
		},
	},
})

-- A restart would stop every container (unless live-restore is set).
service({
	units = {
		systemd = { "docker.service", "docker.socket" },
	},
	restart = false,
})

local moby = "moby-docker-v" .. version
local cli = "cli-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-trimpath -mod=vendor"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	once.run("prepared", function()
		sh.run([[
			# Zoi splits the debug information off itself.
			sed -i "s/LDFLAGS='-w'/LDFLAGS=''/" "$MOBY/hack/make.sh"
			sed -i 's|^ExecStart=/usr/bin/dockerd .*|& --selinux-enabled|' \
				"$MOBY/contrib/init/systemd/docker.service"
			grep -q -- '--selinux-enabled$' "$MOBY/contrib/init/systemd/docker.service"
			# The CLI is no Go module until this is done.
			ln -s vendor.mod "$CLI/go.mod"
			ln -s vendor.sum "$CLI/go.sum"
		]], { MOBY = moby, CLI = cli })
	end)
end

function build()
	once.run("built", function()
		sh.run(go_env .. [[
			export GOPROXY=off VERSION="$VER"
			export DISABLE_WARN_OUTSIDE_CONTAINER=1
			unset LDFLAGS
			(
				cd "$MOBY"
				DOCKER_GITCOMMIT="v$VER" DOCKER_BUILDTAGS="seccomp journald" \
					bash hack/make.sh dynbinary
				make -C man GO_MD2MAN=go-md2man all
			)
			cd "$CLI"
			export GITCOMMIT="v$VER"
			make GO_LDFLAGS="-w=0 -linkmode=external" dynbinary
			make manpages
		]], { MOBY = moby, CLI = cli, VER = version })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "cli" then
		sh.run([[
			cd "$CLI"
			install -Dm755 build/docker "$ROOT/usr/bin/docker"
			install -Dm644 -t "$ROOT/usr/share/man/man1" man/man1/*.1
			install -Dm644 -t "$ROOT/usr/share/man/man5" man/man5/*.5
			install -d "$ROOT/usr/lib/docker/cli-plugins"
		]], { CLI = cli })
		zshell(cli .. "/contrib/completion/bash/docker", "bash")
		zshell(cli .. "/contrib/completion/zsh/_docker", "zsh")
		zshell(cli .. "/contrib/completion/fish/docker.fish", "fish")
		zlicense(cli .. "/LICENSE")
		zlicense(cli .. "/NOTICE")
		return
	end
	sh.run([[
		cd "$MOBY"
		install -Dm755 -t "$ROOT/usr/bin" \
			bundles/dynbinary-daemon/dockerd bundles/dynbinary-daemon/docker-proxy
		ln -s tini-static "$ROOT/usr/bin/docker-init"
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" \
			contrib/init/systemd/docker.service contrib/init/systemd/docker.socket
		install -Dm644 -t "$ROOT/usr/share/man/man8" man/man8/*.8
		install -Dm644 /dev/stdin "$ROOT/usr/lib/sysusers.d/docker.conf" <<'EOT'
g docker - -
EOT
	]], { MOBY = moby })
	zlicense(moby .. "/LICENSE")
	zlicense(moby .. "/NOTICE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests need root, mounts and network namespaces; the
		-- staged daemon reads a configuration, and has what was asked for.
		main = [[
			d="$ROOT/usr/bin/dockerd"
			"$d" --version | grep -qF "Docker version $VER"
			echo '{"log-driver": "journald", "live-restore": true}' > daemon-test.json
			# It looks for docker-proxy, which is only staged.
			PATH="$ROOT/usr/bin:$PATH" "$d" --validate --config-file="$PWD/daemon-test.json" 2>&1 | tee /dev/stderr | grep 'configuration OK'
			go version -m "$d" | grep -q 'tags=.*seccomp.*journald'
			test -x "$ROOT/usr/bin/docker-proxy"
			grep -qx 'SocketGroup=docker' "$ROOT/usr/lib/systemd/system/docker.socket"
			test -s "$ROOT/usr/share/man/man8/dockerd.8"
		]],
		cli = [[
			"$ROOT/usr/bin/docker" --version | grep -qF "Docker version $VER"
			"$ROOT/usr/bin/docker" run --help | grep -q -- '--volume'
			test -s "$ROOT/usr/share/man/man1/docker-run.1"
			test -s "$ROOT/usr/share/man/man5/Dockerfile.5"
		]],
	}
	sh.run(checks[sub], { VER = version })
	return true
end
