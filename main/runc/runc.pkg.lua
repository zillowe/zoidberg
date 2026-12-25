local version = ZOI.VERSION or "1.6.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.6.1 tag, pinned by hash; it matches Fedora's
-- sources and Alpine Linux's APKBUILD (sha512). The Go modules are vendored
-- in the tag (vendor/).
local sha512 =
	"a49520a5733bde3170a00563099085310929c7c90e57c516711f539a66db2cdfbf04531dc330d18130c0542db1d6948e64c40d93b87c076bd7776eba84f52a78"

-- runc, the OCI runtime containerd and Docker start containers with, as
-- Arch Linux builds it: with seccomp and libpathrs (upstream's defaults);
-- AppArmor and SELinux need no library. Podman uses @main/crun.

metadata({
	name = "runc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "CLI tool for running containers according to the OCI specification",
	website = "https://github.com/opencontainers/runc",
	git = "https://github.com/opencontainers/runc",
	-- As Fedora: runc is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND MIT AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Open Containers Initiative",
		website = "https://opencontainers.org/",
	},
	bins = { "runc" },
	provides = { "oci-runtime" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "runc" },
		hints = { dnf = "runc", pacman = "runc", apt = "runc" },
	},
	tags = { "go", "containers", "oci", "runtime" },
	sources = {
		{
			url = "https://github.com/opencontainers/runc/archive/v" .. version .. ".tar.gz",
			name = "runc-" .. version .. ".tar.gz",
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
					"zoi:@core/go",
					"zoi:@core/libseccomp",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@main/go-md2man",
					"zoi:@main/libpathrs",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libseccomp",
			"zoi:@main/libpathrs",
		},
		optional = {
			"zoi:@main/criu: container checkpoint and restore",
		},
	},
})

local src = "runc-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-trimpath -mod=vendor"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function build()
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		make COMMIT="v$VER" runc man
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[install -Dm755 "$SRC/runc" "$ROOT/usr/bin/runc"]], { SRC = src })
	zman(src .. "/man/man8")
	zshell(src .. "/contrib/completions/bash/runc", "bash")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/NOTICE")
end

function test()
	-- Upstream's integration tests need root and cgroups; the staged runc
	-- was built with both libraries and writes a container's configuration.
	sh.run([[
		r="$ROOT/usr/bin/runc"
		"$r" --version | grep -qF "runc version $VER"
		readelf -d "$r" | grep -qF '[libseccomp.so.2]'
		readelf -d "$r" | grep -qF '[libpathrs.so.0]'
		mkdir runc-test
		"$r" spec --bundle runc-test
		grep -q '"ociVersion"' runc-test/config.json
	]], { VER = version })
	return true
end
