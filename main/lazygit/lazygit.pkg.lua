local version = ZOI.VERSION or "0.67.0"
local sha512 = "b2055655e8adea1ebb357a74e609e97efc6369126b67d42ab0a016e8ff3b3f012c3b9e1568d8b35aaa5226cf31ebd987de110d8c61b6b9979024b86409f321f0"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v0.67.0 tag (the source Arch Linux's PKGBUILD uses),
-- pinned by hash. The archive matches Arch's checksums (sha256 and b2)
-- and Alpine's APKBUILD (sha512).

metadata({
	name = "lazygit",
	repo = "main",
	version = version,
	revision = "2",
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
		DEST = stage_root(),
		VER = version,
		SHA512 = sha512,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw -x -v",
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/jesseduffield/lazygit/archive/v$VER/lazygit-$VER.tar.gz" \
			-o "lazygit-$VER.tar.gz"
		echo "$SHA512  lazygit-$VER.tar.gz" | sha512sum -c -
		tar -xf "lazygit-$VER.tar.gz"
	]],
		opts
	)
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
	cmd([["$ROOT/usr/bin/lazygit" --version]], opts)
	return true
end
