local version = ZOI.VERSION or "1.6.1"
local sha512 = "14e5bff94f1f261abd5495e32d86bf90082b8f0b382948ae54be0d7920d19d507699c69301ea1de920e12cadfec9ba92c5701ea151cbf8f90ca56e58a5fed74c"
-- Upstream publishes no source tarball or signature; this is GitHub's
-- archive of the v1.6.1 tag (the source Arch Linux's PKGBUILD uses),
-- pinned by hash. The archive matches Arch's checksum (sha256).

metadata({
	name = "superfile",
	repo = "extra",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Pretty fancy and modern terminal file manager",
	website = "https://superfile.netlify.app/",
	git = "https://github.com/yorukot/superfile",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Yorukot",
		website = "https://github.com/yorukot",
	},
	bins = { "spf" },
	scope = "system",
	-- Portable: the host provides glibc and the like (their compat tables),
	-- and in user or project scope it goes into the package store.
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	tags = { "go", "tui", "file-manager" },
	sources = {
		{
			url = "https://github.com/yorukot/superfile/archive/refs/tags/v" .. version .. "/superfile-" .. version .. ".tar.gz",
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
			"zoi:@core/glibc",
		},
		-- As Arch Linux.
		optional = {
			"zoi:@main/exiftool: metadata plugin",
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
		GOFLAGS = "-buildmode=pie -trimpath -ldflags=-linkmode=external -mod=readonly -modcacherw",
	},
}

function prepare()
	-- Fetches the Go modules into the build directory, so that build()
	-- needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "superfile-$VER"
		go mod download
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
		cd "superfile-$VER"
		go build -o ./bin/spf
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "superfile-$VER"
		install -Dm755 bin/spf -t "$DEST/usr/bin/"
	]],
		opts
	)

	zdoc("superfile-" .. version .. "/README.md")
	zlicense("superfile-" .. version .. "/LICENSE")
end

function test()
	cmd([["$ROOT/usr/bin/spf" --version]], opts)
	return true
end
