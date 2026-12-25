local version = ZOI.VERSION or "0.68.0"
local sha512 = "3b1d2a51a03004f0d97e250072979a534e9977f0cb2adf366aec7d85933624c9929eab893d00040d6fa436eac834588cf8fb87a273bf2be6b1a3c7e25196c522"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v0.68.0 tag (the source Arch Linux's PKGBUILD uses),
-- pinned by hash. The archive matches Arch's checksums.

metadata({
	name = "lazygit",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Simple terminal UI for git commands",
	website = "https://github.com/jesseduffield/lazygit",
	git = "https://github.com/jesseduffield/lazygit",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jesse Duffield",
		website = "https://github.com/jesseduffield",
	},
	bins = { "lazygit" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "go", "git", "tui" },
	sources = {
		{
			url = "https://github.com/jesseduffield/lazygit/archive/v" .. version .. "/lazygit-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/git",
					"zoi:@core/go",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/git",
			"zoi:@core/glibc",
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
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw -x -v",
	},
}

function prepare()
	-- Fetches the Go modules into the build directory (-mod=readonly builds
	-- from the module cache, not the bundled vendor directory), so that
	-- build() needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "lazygit-$VER"
		go mod download
	]],
		opts
	)
end

function build()
	-- The build date is SOURCE_DATE_EPOCH's when it is set, as in Arch
	-- Linux; otherwise the current time.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		cd "lazygit-$VER"
		builddate="$(date -u ${SOURCE_DATE_EPOCH:+--date=@$SOURCE_DATE_EPOCH} +%Y-%m-%dT%H:%M:%SZ)"
		go build \
			-ldflags "\
				-linkmode external \
				-extldflags '${LDFLAGS:-}' \
				-X main.date=$builddate \
				-X main.buildSource=binaryRelease \
				-X main.version=$VER \
				-X main.commit=v$VER \
			"
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "lazygit-$VER"
		install -Dm755 lazygit -t "$DEST/usr/bin"
		install -Dm644 README*.md -t "$DEST/usr/share/doc/lazygit"
		cp -r docs/* -t "$DEST/usr/share/doc/lazygit"
	]],
		opts
	)

	zlicense("lazygit-" .. version .. "/LICENSE")
end

function test()
	-- lazygit is interactive; the staged lazygit reports its version and
	-- prints its default configuration.
	cmd(
		[=[
		export HOME="$(mktemp -d "$PWD/lazygit-home.XXXXXX")"
		L="$ROOT/usr/bin/lazygit"
		"$L" --version | grep -qF "version=$VER"
		"$L" --config | grep -q '^gui:'
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
