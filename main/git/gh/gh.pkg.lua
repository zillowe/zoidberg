local version = ZOI.VERSION or "2.108.0"
local sha512 = "486021dffa60513d9f8b23ceb1447238f6588bef485cb7a85cbbeed95f7775b466873a52a7f492875dabd705a70333e7f4af7e9e9a99912e33803e6813e45db1"
-- Upstream publishes no signature or source tarball (its checksum file
-- covers only the prebuilt binaries). This is GitHub's archive of the
-- v2.108.0 tag, pinned by the sha512 Alpine Linux's APKBUILD publishes;
-- its sha256 matches Arch Linux's PKGBUILD.

-- gh, the GitHub CLI (Arch Linux's github-cli), built as Arch Linux builds
-- it: through upstream's script/build with the `noupdateable` tag (no
-- update notices; Zoi updates it), telemetry off by default (Arch's patch,
-- patches/0001), with upstream's man pages (one per command) and
-- completions for bash, zsh and fish. Upstream's tests run in test(), as
-- Arch's check(), without the three Arch drops (they need a terminal or
-- start other servers). The Go modules (not in the archive) are fetched
-- and verified against go.sum in prepare().

metadata({
	name = "gh",
	repo = "main/git",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "GitHub's official command line tool",
	website = "https://cli.github.com/",
	git = "https://github.com/cli/cli",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "GitHub and the gh contributors",
		website = "https://github.com/cli/cli",
	},
	bins = { "gh" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "gh" },
		hints = { dnf = "gh", pacman = "github-cli", apt = "gh" },
	},
	tags = { "go", "cli", "github", "git" },
	sources = {
		{
			url = "https://github.com/cli/cli/archive/v" .. version .. ".tar.gz",
			name = "github-cli-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					"zoi:@core/patch",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/git",
			"zoi:@core/openssh",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			-- MIME types of release assets and gists, as Arch Linux.
			"zoi:@main/mailcap",
		},
		optional = {
			"zoi:@core/git: working with repositories (clone, pr checkout, repo sync)",
			"zoi:@main/gnome/gnome-keyring: keeping the token in the desktop's secret service",
			"zoi:@core/openssh: SSH keys and git over SSH (gh ssh-key, codespace ssh)",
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
-- GOFLAGS and the build tag are Arch Linux's.
local opts = {
	check = true,
	env = {
		VER = version,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
		GO_BUILDTAGS = "noupdateable",
	},
}

local src = "cli-" .. version

function prepare()
	-- Telemetry off by default, then the Go modules (verified against
	-- go.sum) into the build directory, so that build() needs no network.
	cmd(
		[[
		cd "cli-$VER"
		patch -Np1 -i "$PKGLUADIR/patches/0001-disable-telemetry-by-default.patch"
		export GOPATH="$PWD/../gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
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
		export GO_LDFLAGS="-linkmode=external"
		cd "cli-$VER"
		make GH_VERSION="v$VER" bin/gh manpages
		mkdir -p completions
		bin/gh completion -s bash > completions/gh
		bin/gh completion -s zsh > completions/_gh
		bin/gh completion -s fish > completions/gh.fish
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "cli-$VER"
		install -Dm755 bin/gh "$DEST/usr/bin/gh"
		install -Dm644 README.md "$DEST/usr/share/doc/gh/README.md"
	]],
		opts
	)

	zshell(src .. "/completions/gh", "bash")
	zshell(src .. "/completions/_gh", "zsh")
	zshell(src .. "/completions/gh.fish", "fish")
	-- One page per command.
	zman(src .. "/share/man/man1")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests (Arch Linux's check(), without the tests Arch drops:
	-- the login test needs a terminal, the other two start servers), then
	-- the staged gh with a home of its own (no GitHub needed): its version,
	-- telemetry off by default, and a configuration value read back.
	cmd(
		[=[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		(
			cd "cli-$VER"
			rm -f pkg/cmd/auth/login/login_test.go \
				pkg/cmd/search/shared/shared_test.go \
				internal/codespaces/rpc/invoker_test.go
			# Root ignores the file modes these use to make a write fail.
			skip='^$'
			if [ "$(id -u)" = 0 ]; then
				skip='^TestMigrationWriteErrors$|^TestRefreshTelemetry$/^(rejected_but_removal_failed|persist_failed)$|^TestActiveTokenWithRefresh$/^skips_the_refresh_when_the_credential_cannot_be_stored$'
			fi
			go test -skip "$skip" ./...
		)

		export HOME="$(mktemp -d "$PWD/gh-home.XXXXXX")" XDG_CONFIG_HOME= GH_CONFIG_DIR=
		G="$ROOT/usr/bin/gh"
		"$G" --version | grep -qF "gh version $VER"
		test "$("$G" config get telemetry)" = disabled
		"$G" config set editor zoi-editor
		test "$(env -u EDITOR -u VISUAL -u GH_EDITOR "$G" config get editor)" = zoi-editor
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
