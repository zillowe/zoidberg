local version = ZOI.VERSION or "5.8.1"
local sh = REQUIRE("sh")
-- GitHub's archive of the v5.8.1 tag, pinned by hash; it matches Fedora's
-- sources and Alpine Linux's APKBUILD (sha512).
local sha512 =
	"179a28936b33b44cf1423449124322b1ad7c6aa8a8a31c579ce3f9beaf8014918778732f4dffea4b7a3c84ac50b421d5f958ef76a0595cc5b15b62df229ee2bb"

-- Docker Compose, `docker compose`: several containers described in one
-- file, as Arch Linux builds it, also as the command docker-compose, which
-- `podman compose` can use too. The Go modules (not in the archive) are
-- fetched and verified against go.sum in prepare(), some in newer versions
-- than the release's, for their security fixes (patches/).

metadata({
	name = "docker-compose",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Define and run multi-container applications with Docker",
	website = "https://docs.docker.com/compose/",
	git = "https://github.com/docker/compose",
	-- As Fedora: Compose is Apache-2.0; the modules add the rest.
	license = "Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND MIT AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Docker, Inc. and the Compose contributors",
		website = "https://github.com/docker/compose",
	},
	bins = { "docker-compose" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "docker-compose" },
		hints = { dnf = "docker-compose", pacman = "docker-compose", apt = "docker-compose" },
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
			url = "https://github.com/docker/compose/archive/v" .. version .. ".tar.gz",
			name = "docker-compose-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/patch",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@main/docker:cli: docker compose",
			"zoi:@main/docker-buildx: building images",
			"zoi:@main/podman: podman compose",
		},
	},
})

local src = "compose-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-buildmode=pie -trimpath -mod=readonly -modcacherw"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	sh.run(go_env .. [[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		go mod download
		go mod verify
	]], { SRC = src })
end

function build()
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		go build -tags "e2e,kube" -o docker-compose -ldflags "-linkmode=external \
			-X github.com/docker/compose/v5/internal.Version=v$VER" ./cmd
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		install -Dm755 "$SRC/docker-compose" "$ROOT/usr/lib/docker/cli-plugins/docker-compose"
		install -d "$ROOT/usr/bin"
		ln -s ../lib/docker/cli-plugins/docker-compose "$ROOT/usr/bin/docker-compose"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests of the file format's transformations (the others
	-- want a Docker); then the staged program, as a plugin and by itself,
	-- reads a file.
	sh.run(go_env .. [=[
		export GOPROXY=off
		( cd "$SRC" && go test -short ./pkg/utils/... ./cmd/formatter/... )
		p="$ROOT/usr/lib/docker/cli-plugins/docker-compose"
		"$p" docker-cli-plugin-metadata | grep -qF "v$VER"
		"$ROOT/usr/bin/docker-compose" version | grep -qF "v$VER"
		mkdir compose-test
		printf 'services:\n  zoi:\n    image: alpine\n    ports: ["8080:80"]\n' > compose-test/compose.yaml
		"$p" -f compose-test/compose.yaml config | grep -q 'published: "8080"'
	]=], { SRC = src, VER = version })
	return true
end
