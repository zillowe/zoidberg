local version = ZOI.VERSION or "8.30.1"
local sha512 = "efe8ef4ce3a7d0581b600ae9c8d22bf2473cb85e5cb1336424bef616883b0c1e402e41889092986796b00adb570cb5ebb18ea8e9d894019405490a557d4d21dc"
-- Upstream publishes no signature or source tarball (its checksum file
-- covers only the prebuilt binaries). This is GitHub's archive of the
-- v8.30.1 tag at commit 83d9cd68. Upstream moved the tag there from 8d1f98c7
-- before the release; Fedora's `sources` has the older one, which differs
-- only in .goreleaser.yml.

-- gitleaks, built as Arch Linux builds it: one program, linked with the
-- system linker, its version stamped in, with completions for bash, zsh and
-- fish (generated without descriptions, as Arch does) and the README.
-- Upstream's tests run in test(), as Arch's check(). The Go modules (not
-- in the archive) are fetched and verified against go.sum in prepare().

metadata({
	name = "gitleaks",
	repo = "main/git",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Detect secrets such as passwords and API keys in git repositories and files",
	website = "https://gitleaks.io/",
	git = "https://github.com/gitleaks/gitleaks",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zachary Rice and the gitleaks contributors",
		website = "https://github.com/gitleaks/gitleaks",
	},
	bins = { "gitleaks" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "gitleaks" },
		hints = { dnf = "gitleaks", pacman = "gitleaks", apt = "gitleaks" },
	},
	tags = { "go", "cli", "git", "security", "secrets" },
	sources = {
		{
			url = "https://github.com/gitleaks/gitleaks/archive/v" .. version .. ".tar.gz",
			name = "gitleaks-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/git",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
		optional = {
			"zoi:@core/git: scanning the history of git repositories (gitleaks git)",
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
-- GOFLAGS are Arch Linux's.
local opts = {
	check = true,
	env = {
		VER = version,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
	},
}

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "gitleaks-$VER"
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
		cd "gitleaks-$VER"
		go build \
			-ldflags "-linkmode=external -X=github.com/zricethezav/gitleaks/v8/version.Version=$VER" \
			-o gitleaks .
		mkdir -p completions
		./gitleaks completion bash --no-descriptions > completions/gitleaks
		./gitleaks completion zsh --no-descriptions > completions/_gitleaks
		./gitleaks completion fish --no-descriptions > completions/gitleaks.fish
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "gitleaks-$VER"
		install -Dm755 gitleaks "$DEST/usr/bin/gitleaks"
		install -Dm644 README.md "$DEST/usr/share/doc/gitleaks/README.md"
	]],
		opts
	)

	local src = "gitleaks-" .. version
	zshell(src .. "/completions/gitleaks", "bash")
	zshell(src .. "/completions/_gitleaks", "zsh")
	zshell(src .. "/completions/gitleaks.fish", "fish")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged gitleaks: it
	-- finds a planted AWS key in a directory and a git repository, and
	-- reports nothing in a clean one.
	cmd(
		[=[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		(cd "gitleaks-$VER" && go test ./...)

		export HOME="$(mktemp -d "$PWD/gitleaks-home.XXXXXX")"
		G="$ROOT/usr/bin/gitleaks"
		"$G" version | grep -qF "$VER"
		mkdir "$HOME/clean" "$HOME/leaky"
		printf 'hello zoidberg\n' > "$HOME/clean/a.txt"
		"$G" dir --no-banner "$HOME/clean"
		# In two parts: secret scanners would take the recipe for a leak.
		printf 'aws_access_key_id = %s%s\n' AKIA ZOIDBERGQ7XKW3MP > "$HOME/leaky/config"
		if "$G" dir --no-banner "$HOME/leaky"; then
			echo "gitleaks missed the planted key" >&2
			exit 1
		fi
		cd "$HOME/leaky"
		git init -q .
		git -c user.name=zoi -c user.email=zoi@example.invalid add config
		git -c user.name=zoi -c user.email=zoi@example.invalid commit -qm leak
		if "$G" git --no-banner .; then
			echo "gitleaks missed the committed key" >&2
			exit 1
		fi
		cd - >/dev/null
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
