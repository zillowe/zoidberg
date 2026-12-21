local version = ZOI.VERSION or "0.21.0"
local sha512 = "6bc9c53d77c43d067f42c52591db92812bfedbf7b2658d394d08bfd9d2b496fe0afa78548c5083070c2fdd150cc7ef7173d84d3a3be94893ef54609f0572418f"
-- Upstream publishes no source tarball or signature (Arch Linux clones the
-- v0.21.0 tag); this is GitHub's archive of the tag, pinned by hash. The
-- hash matches Alpine Linux's APKBUILD (sha512).

-- Built as Arch Linux builds it: the elvish program from ./cmd/... with the
-- build variant upstream's PACKAGING.md asks distributions to set (here
-- "zoi" and the recipe revision, as Arch's "archlinux<pkgrel>"), the
-- Markdown documentation, and upstream's tests in test(). As Arch's
-- elvish.install, elvish is listed in /etc/shells while installed.

local revision = "1"
-- What `elvish --version` reports after the version.
local build_variant = "zoi" .. revision

metadata({
	name = "elvish",
	repo = "main",
	version = version,
	revision = revision,
	debug = { sub_package = true },
	description = "Versatile interactive shell and powerful scripting language in one",
	website = "https://elv.sh/",
	git = "https://github.com/elves/elvish",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Qi Xiao and the Elvish contributors",
		website = "https://github.com/elves/elvish",
	},
	bins = { "elvish" },
	scope = "system",
	-- Portable: the host provides glibc (its compat table), and in user or
	-- project scope it goes into the package store (without the
	-- /etc/shells entry, which only system scope writes).
	scopes = { "system", "user", "project" },
	platforms = { "linux-amd64" },
	types = { "source" },
	compat = {
		commands = { "elvish" },
		hints = { dnf = "elvish", pacman = "elvish", apt = "elvish" },
	},
	tags = { "go", "shell", "elvish", "scripting" },
	sources = {
		{
			url = "https://github.com/elves/elvish/archive/v" .. version .. ".tar.gz",
			name = "elvish-" .. version .. ".tar.gz",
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
	},
})

-- As Arch Linux's elvish.install: elvish is listed in /etc/shells while
-- installed.
hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/elvish$' /etc/shells || echo '/usr/bin/elvish' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/elvish$' /etc/shells || echo '/usr/bin/elvish' >> /etc/shells",
	},
	pre_remove = {
		"[ ! -f /etc/shells ] || sed -i '/^\\/usr\\/bin\\/elvish$/d' /etc/shells",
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
		VARIANT = build_variant,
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
		cd "elvish-$VER"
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
		cd "elvish-$VER"
		mkdir -p build
		go build \
			-ldflags "-linkmode external -extldflags \"${LDFLAGS:-}\" -X src.elv.sh/pkg/buildinfo.BuildVariant=$VARIANT" \
			-o build ./cmd/...
	]],
		opts
	)
end

function package()
	-- Known once there is a staging area, so not when the recipe is loaded.
	opts.env.DEST = stage_root()
	cmd(
		[[
		cd "elvish-$VER"
		install -Dm755 build/elvish "$DEST/usr/bin/elvish"
		install -dm755 "$DEST/usr/share/doc/elvish"
		install -m644 ./*.md "$DEST/usr/share/doc/elvish/"
	]],
		opts
	)

	zlicense("elvish-" .. version .. "/LICENSE")
end

function test()
	-- The staged elvish reports the version with Zoi's build variant (as
	-- Arch's check()) and runs a script; then upstream's tests.
	cmd(
		[=[
		export HOME="$(mktemp -d "$PWD/elvish-home.XXXXXX")"
		E="$ROOT/usr/bin/elvish"
		"$E" --version | grep -Fqx "$VER+$VARIANT"
		test "$("$E" -norc -c 'echo (+ 40 2)')" = 42
		test "$("$E" -norc -c 'echo [&zoi=berg][zoi]')" = berg
		test -s "$ROOT/usr/share/doc/elvish/README.md"

		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		cd "elvish-$VER"
		go test ./...
		rm -rf "$HOME"
	]=],
		opts
	)
	return true
end
