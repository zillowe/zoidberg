local version = ZOI.VERSION or "6.2.1"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream publishes no source tarball; Arch Linux builds the signed tag
-- from git. This is GitHub's archive of the v6.2.1 tag, pinned by hash; it
-- matches Fedora's sources and Alpine Linux's APKBUILD (sha512). The Go
-- modules are vendored in the tag (vendor/).
local sha512 =
	"008f75ae573cd83046cd31ee804a0c9176bc48062993927456f53cd63171bb86c03b9316847d3163ed01a0f3f791bc4b0cf6ba4bc07d64d3c33aaa1893c0bf5e"

-- Podman, the daemonless container engine (Docker-compatible CLI, pods,
-- rootless containers, Quadlet systemd units), as Arch Linux builds it:
-- externally linked and position-independent, with upstream's detected
-- build tags (AppArmor, btrfs, SQLite, systemd, seccomp and, as shadow's
-- libsubid exists, libsubid), podman-remote, rootlessport and quadlet in
-- /usr/lib/podman, the systemd units, tmpfiles, manual pages and shell
-- completions. Split as Arch Linux splits it:
--   main:   podman [podman]
--   docker: the `docker` command running podman, its profile scripts and
--           manual pages [podman-docker]
-- Containers run with crun, are monitored by conmon, started under catatonit
-- (--init), networked by netavark and aardvark-dns (rootful) or pasta
-- (rootless), and confined by AppArmor's containers-default profile, which
-- podman loads itself. Rootless containers need subordinate IDs in
-- /etc/subuid and /etc/subgid (useradd adds them) and shadow's newuidmap and
-- newgidmap. Left off: the Sequoia-PGP signing backend (libpodman_sequoia,
-- not packaged; GPGME is used, as on Arch Linux).

metadata({
	name = "podman",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Tool and library for running OCI-based containers in pods",
	website = "https://podman.io/",
	git = "https://github.com/containers/podman",
	-- As Fedora: podman is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Podman contributors",
		website = "https://podman.io/",
	},
	sub_packages = { "main", "docker" },
	main_subs = { "main" },
	sub_bins = {
		main = { "podman", "podman-remote", "podmansh" },
		docker = { "docker" },
	},
	sub_provides = {
		main = {},
		docker = { "docker" },
	},
	-- As Arch Linux's podman-docker: the `docker` command is Docker's.
	sub_conflicts = {
		docker = { "docker" },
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
			commands = { "podman" },
			hints = { dnf = "podman", pacman = "podman", apt = "podman" },
		},
		docker = {
			hints = { dnf = "podman-docker", pacman = "podman-docker", apt = "podman-docker" },
		},
	},
	tags = { "go", "containers", "cli", "oci" },
	sources = {
		{
			url = "https://github.com/containers/podman/archive/v" .. version .. ".tar.gz",
			name = "podman-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/apparmor:dev",
					"zoi:@core/bash",
					"zoi:@core/btrfs-progs",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/go",
					"zoi:@core/gpgme",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/shadow",
					"zoi:@core/sqlite",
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
					"zoi:@core/apparmor:libs",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/gpgme",
					"zoi:@core/libseccomp",
					"zoi:@core/nftables",
					"zoi:@core/shadow",
					"zoi:@core/sqlite",
					"zoi:@core/systemd:libs",
					"zoi:@main/catatonit",
					"zoi:@main/conmon",
					"zoi:@main/containers-common",
					-- oci-runtime, as Arch Linux's depends.
					"zoi:@main/crun",
					"zoi:@main/passt",
				},
				optional = {
					"zoi:@core/apparmor: loads the containers-default AppArmor profile",
					"zoi:@core/btrfs-progs: btrfs storage driver",
					"zoi:@main/criu: podman container checkpoint and restore",
					"zoi:@main/fuse-overlayfs: rootless storage where kernel overlayfs fails",
					"zoi:@main/podman:docker: the docker command",
					"zoi:@main/toolbox: development containers",
				},
			},
			docker = {
				required = {
					"zoi:@core/bash",
					"zoi:@main/podman",
				},
			},
		},
	},
})

-- The API socket, both of the system and of the users.
service({
	units = {
		systemd = { "podman.socket" },
	},
})

local src = "podman-" .. version
-- Make variables: merged /usr, helpers in /usr/lib/podman (as Arch Linux).
local make_vars = [[PREFIX=/usr LIBEXECDIR=/usr/lib]]
-- Go's caches stay in the build directory; GOPROXY=off keeps the build on
-- the vendored modules. GOFLAGS are Arch Linux's (and the vendor tree).
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOPROXY=off
	export GOFLAGS="-buildmode=pie -mod=vendor"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

-- The docker sub-package's files; main keeps the rest.
local docker_files = {
	"usr/bin/docker",
	"etc/profile.d/podman-docker.sh",
	"etc/profile.d/podman-docker.csh",
	"usr/lib/tmpfiles.d/podman-docker.conf",
	"usr/share/user-tmpfiles.d/podman-docker.conf",
	"usr/share/man/man1/docker*.1",
	"usr/share/man/man5/docker*.5",
}

function build()
	once.run("built", function()
		sh.run(go_env .. [[
			cd "$SRC"
			make EXTRA_LDFLAGS='-linkmode=external' ]] .. make_vars .. [[

			make docker-docs ]] .. make_vars .. [[

			# Upstream's build tags were all detected.
			tags="$(go version -m bin/podman | sed -n 's/.*-tags=//p')"
			for t in apparmor seccomp systemd libsqlite3 libsubid; do
				case ",$tags," in
					*",$t,"*) ;;
					*) echo "podman built without $t ($tags)" >&2; exit 1 ;;
				esac
			done
			case ",$tags," in *exclude_graphdriver_btrfs*) echo "no btrfs ($tags)" >&2; exit 1 ;; esac
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run(go_env .. [[
		cd "$SRC"
		make install install.completions install.docker-full DESTDIR="$ROOT" ]] .. make_vars .. [[

	]], { SRC = src })
	if sub == "docker" then
		files.keep(docker_files)
	else
		files.remove(docker_files)
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "docker" then
		sh.run([[
			test -x "$ROOT/usr/bin/docker"
			grep -q '/usr/bin/podman' "$ROOT/usr/bin/docker"
			test -f "$ROOT/etc/profile.d/podman-docker.sh"
			test -s "$ROOT/usr/share/man/man1/docker.1"
		]])
		return true
	end
	-- Upstream's unit tests need containers and root; the staged podman
	-- reports its version, and Quadlet turns a .container file into a
	-- systemd service without running anything.
	sh.run(
		[=[
		p="$ROOT/usr/bin/podman"
		"$p" --version | grep -qF "podman version $VER"
		"$ROOT/usr/bin/podman-remote" --version | grep -qF "$VER"
		test -x "$ROOT/usr/lib/podman/rootlessport"
		test -L "$ROOT/usr/lib/systemd/system-generators/podman-system-generator"
		test -f "$ROOT/usr/lib/systemd/system/podman.socket"
		test -f "$ROOT/usr/lib/systemd/user/podman.socket"
		test -f "$ROOT/usr/lib/tmpfiles.d/podman.conf"
		test ! -e "$ROOT/usr/bin/docker"
		test -s "$ROOT/usr/share/man/man1/podman-run.1"
		d="$(mktemp -d "$PWD/quadlet.XXXXXX")"
		printf '[Container]\nImage=docker.io/library/alpine\nExec=sleep 60\n' > "$d/zoi.container"
		QUADLET_UNIT_DIRS="$d" "$ROOT/usr/lib/podman/quadlet" -dryrun > "$d/out" 2>&1
		grep -q '^\[Service\]' "$d/out"
		grep -q 'ExecStart=/usr/bin/podman run' "$d/out"
		rm -rf "$d"
	]=],
		{ VER = version }
	)
	return true
end
