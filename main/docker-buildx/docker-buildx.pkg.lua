local version = ZOI.VERSION or "0.39.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.39.1 tag, pinned by hash; it matches Fedora's
-- sources and Alpine Linux's APKBUILD (sha512). The Go modules are vendored
-- in the tag (vendor/).
local sha512 =
	"35f9fbca1b322c42908d2eeda06ef723e5f3cdd0cca33a2827bf477e287cda9d12763842ea15484f544ffc5ac9e34d14a81e788ee0db6698ce5748f1dc6aa567"

-- buildx, `docker build` and `docker buildx`: Docker's client for building
-- images with BuildKit, as Arch Linux builds it.

metadata({
	name = "docker-buildx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Docker CLI plugin for building images with BuildKit",
	website = "https://docs.docker.com/build/",
	git = "https://github.com/docker/buildx",
	-- As Fedora: buildx is Apache-2.0; the vendored modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MIT AND MIT-0 AND MPL-2.0 AND Unicode-DFS-2016",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Docker, Inc. and the buildx contributors",
		website = "https://github.com/docker/buildx",
	},
	bins = {},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		hints = { dnf = "docker-buildx", pacman = "docker-buildx", apt = "docker-buildx" },
	},
	tags = { "go", "containers", "cli" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/docker/buildx/archive/v" .. version .. ".tar.gz",
			name = "buildx-" .. version .. ".tar.gz",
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
					"zoi:@core/go",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/git: building from Git repositories",
			"zoi:@main/docker:cli: the docker command this extends",
		},
	},
})

local src = "buildx-" .. version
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
		pkg=github.com/docker/buildx
		go build -buildmode=pie -o docker-buildx -ldflags "-linkmode=external \
			-X $pkg/version.Version=v$VER \
			-X $pkg/version.Revision=v$VER \
			-X $pkg/version.Package=$pkg" ./cmd/buildx
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		install -Dm755 "$SRC/docker-buildx" "$ROOT/usr/lib/docker/cli-plugins/docker-buildx"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests need BuildKit; the staged plugin answers the docker
	-- command's question for its description, and by itself.
	sh.run([[
		p="$ROOT/usr/lib/docker/cli-plugins/docker-buildx"
		"$p" docker-cli-plugin-metadata | grep -qF "v$VER"
		"$p" version | grep -qF "v$VER"
	]], { VER = version })
	return true
end
