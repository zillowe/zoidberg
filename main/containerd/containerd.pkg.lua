local version = ZOI.VERSION or "2.4.4"
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.4.4 tag, pinned by hash; it matches Fedora's
-- sources and Alpine Linux's APKBUILD (sha512). The Go modules are vendored
-- in the tag (vendor/).
local sha512 =
	"60a9f362c1a1b128e7e966b3bfdd6f8e46d912cdbcea1723ec775edf875dd78131d9a101d8ecb47aafebb469a3fce87bcdb0d11040f1c5c0676015cd7585d541"

-- containerd, the daemon that keeps images and runs containers for Docker,
-- as Arch Linux builds it, with ctr (its debugging client),
-- containerd-stress and the static shim. Its unit starts with docker.service
-- and is not restarted by upgrades. Without /etc/containerd/config.toml it
-- uses its defaults (`containerd config default` prints them). Kubernetes
-- also needs the CNI plugins, which are not packaged.

metadata({
	name = "containerd",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "An open and reliable container runtime",
	website = "https://containerd.io/",
	git = "https://github.com/containerd/containerd",
	-- As Fedora: containerd is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The containerd authors",
		website = "https://containerd.io/",
	},
	bins = { "containerd", "containerd-shim-runc-v2", "containerd-stress", "ctr" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "containerd", "ctr" },
		hints = { dnf = "containerd", pacman = "containerd", apt = "containerd" },
	},
	tags = { "go", "containers", "daemon", "oci" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/containerd/containerd/archive/v" .. version .. ".tar.gz",
			name = "containerd-" .. version .. ".tar.gz",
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
					"zoi:@core/btrfs-progs",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/go-md2man",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- modprobe overlay
			"zoi:@core/kmod",
			"zoi:@main/runc",
		},
		optional = {
			"zoi:@core/btrfs-progs: the btrfs snapshotter",
			"zoi:@main/criu: container checkpoint and restore",
		},
	},
})

-- Containers would survive a restart, but dockerd loses its connection.
service({
	units = {
		systemd = { "containerd.service" },
	},
	restart = false,
})

local src = "containerd-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-trimpath -mod=vendor"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function build()
	-- EXTRA_LDFLAGS empty: upstream's would strip the programs.
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		make VERSION="v$VER" REVISION="v$VER" EXTRA_LDFLAGS= binaries
		make VERSION="v$VER" REVISION="v$VER" EXTRA_LDFLAGS= man
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		cd "$SRC"
		install -Dm755 -t "$ROOT/usr/bin" \
			bin/containerd bin/containerd-shim-runc-v2 bin/containerd-stress bin/ctr
		install -Dm644 -t "$ROOT/usr/share/man/man5" man/*.5
		install -Dm644 -t "$ROOT/usr/share/man/man8" man/*.8
		install -Dm644 containerd.service "$ROOT/usr/lib/systemd/system/containerd.service"
		sed -i -e 's|/sbin/modprobe|/usr/bin/modprobe|' -e 's|/usr/local/bin/|/usr/bin/|' \
			"$ROOT/usr/lib/systemd/system/containerd.service"
	]], { SRC = src })
	zshell(src .. "/contrib/autocomplete/ctr", "bash")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test()
	-- Upstream's tests need root, cgroups and mounts; the staged programs
	-- report their version, and the daemon its default configuration.
	sh.run([[
		b="$ROOT/usr/bin"
		for p in containerd ctr containerd-shim-runc-v2; do
			"$b/$p" --version 2>&1 | grep -qF "$VER" || "$b/$p" -v 2>&1 | grep -qF "$VER"
		done
		"$b/containerd" config default | grep -q 'containerd.grpc.v1\|io.containerd'
		if readelf -l "$b/containerd-shim-runc-v2" | grep -q INTERP; then exit 1; fi
		grep -qx 'ExecStart=/usr/bin/containerd' "$ROOT/usr/lib/systemd/system/containerd.service"
		test -s "$ROOT/usr/share/man/man8/containerd.8"
	]], { VER = version })
	return true
end
