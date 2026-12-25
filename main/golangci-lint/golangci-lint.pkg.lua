local version = ZOI.VERSION or "2.16.0"
local sha256 = "6d8f0164bfd1fad0f891b12a92ef8b0a850fb228db93b629665e3f8a5c731386"
-- Upstream's source archive (unsigned), pinned by the sha256 of upstream's
-- golangci-lint-2.16.0-checksums.txt, published with the release (nobody
-- publishes a sha512 for it; Arch Linux clones the tag).

-- golangci-lint, built as Arch Linux builds it: linked with the system
-- linker, version and build date stamped in, with completions for bash,
-- zsh and fish. Upstream's unit tests run in test(), as Arch's check(),
-- without the packages Arch leaves out. The Go modules (not in the
-- archive; Arch vendors them in prepare()) are fetched and verified
-- against go.sum in prepare().

metadata({
	name = "golangci-lint",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Fast linters runner for Go",
	website = "https://golangci-lint.run/",
	git = "https://github.com/golangci/golangci-lint",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The golangci-lint contributors",
		website = "https://github.com/golangci/golangci-lint",
	},
	bins = { "golangci-lint" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "golangci-lint" },
		hints = { dnf = "golangci-lint", pacman = "golangci-lint", apt = "golangci-lint" },
	},
	tags = { "go", "cli", "linter", "development" },
	sources = {
		{
			url = "https://github.com/golangci/golangci-lint/releases/download/v"
				.. version
				.. "/golangci-lint-"
				.. version
				.. "-source.tar.gz",
			sha256 = sha256,
			-- The archive has no top directory.
			extract = "golangci-lint-" .. version,
		},
	},
	ci = { tags = { ["linux-amd64"] = "saas-linux-2xlarge-amd64", linux = "saas-linux-2xlarge-amd64" }, timeout = "5h" },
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
			-- It runs the go command to load the packages it lints.
			"zoi:@core/go",
		},
	},
})

-- Where package() stages files: the system root in system scope; in user or
-- project scope the package's store directory (Zoi puts shims in front of
-- the programs there).
local function stage_root()
	if ZOI.scope == "system" then
		return LOCATION.ROOT
	end
	return LOCATION.PKGSTORE
end

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- GOFLAGS are Arch Linux's (with the module cache instead of a vendor
-- directory).
local opts = {
	check = true,
	env = {
		VER = version,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
	},
}

local src = "golangci-lint-" .. version

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "golangci-lint-$VER"
		go mod download
		go mod verify
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		export CGO_LDFLAGS="${LDFLAGS:-}"
		cd "golangci-lint-$VER"
		date=$(date -u -d "@${SOURCE_DATE_EPOCH:-$(date +%s)}" +'%FT%TZ')
		go build -v \
			-ldflags "-compressdwarf=false -linkmode=external -X=main.version=$VER -X=main.date=$date" \
			-o build/ ./cmd/golangci-lint/
		mkdir -p completions
		build/golangci-lint completion bash > completions/golangci-lint
		build/golangci-lint completion zsh > completions/_golangci-lint
		build/golangci-lint completion fish > completions/golangci-lint.fish
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "golangci-lint-$VER"
		install -Dm755 build/golangci-lint "$DEST/usr/bin/golangci-lint"
		install -Dm644 README.md "$DEST/usr/share/doc/golangci-lint/README.md"
	]],
		opts
	)

	zshell(src .. "/completions/golangci-lint", "bash")
	zshell(src .. "/completions/_golangci-lint", "zsh")
	zshell(src .. "/completions/golangci-lint.fish", "fish")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (Arch Linux's check(), without the linter
	-- packages and the test helper Arch leaves out), then the staged
	-- golangci-lint: it finds an unchecked error in a small module and
	-- passes a clean one.
	cmd(
		[=[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		(
			cd "golangci-lint-$VER"
			pkgs=$(go list ./... | grep -Ev '/pkg/golinters/(arangolint|clickhouselint|exptostd|ginkgolinter|gomodguard|loggercheck|protogetter|spancheck|testifylint|zerologlint)$|/test/testshared$')
			go test $pkgs
		)

		export HOME="$(mktemp -d "$PWD/golangci-home.XXXXXX")"
		export GOCACHE="$HOME/go-build" GOLANGCI_LINT_CACHE="$HOME/lint-cache"
		L="$ROOT/usr/bin/golangci-lint"
		"$L" version | grep -qF "$VER"
		mkdir "$HOME/mod"
		cd "$HOME/mod"
		printf 'module zoi.test/mod\n\ngo 1.21\n' > go.mod
		cat > main.go <<'EOF'
package main

import "os"

func main() {
	os.Remove("zoidberg")
}
EOF
		if "$L" run --default=none -E errcheck ./...; then
			echo "golangci-lint missed the unchecked error" >&2
			exit 1
		fi
		sed -i 's/os.Remove("zoidberg")/_ = os.Remove("zoidberg")/' main.go
		"$L" run --default=none -E errcheck ./...
		cd /
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
