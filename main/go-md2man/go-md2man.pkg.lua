local version = ZOI.VERSION or "2.0.7"
-- Upstream publishes no tarball or signature. This is GitHub's archive of the
-- v2.0.7 tag, pinned by hash; it matches Gentoo's Manifest (sha512).
local sha512 =
	"cc6878af3cfdb0c06ee46b39aa407ec5e48814dc8f68eeae885607407833ac263995fe61c0870217e7c2b2102904f1cf732fa210d89ba38e2443ab1436212905"

-- go-md2man, as Arch Linux builds it: the converter and its own manual page.
-- The container tools (podman, buildah, skopeo, crun, netavark, toolbox and
-- containers-common) write their manual pages with it.

metadata({
	name = "go-md2man",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Converts markdown into roff (man pages)",
	website = "https://github.com/cpuguy83/go-md2man",
	git = "https://github.com/cpuguy83/go-md2man",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Brian Goff and the go-md2man contributors",
		website = "https://github.com/cpuguy83/go-md2man",
	},
	bins = { "go-md2man" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "go-md2man" },
		hints = { dnf = "golang-github-cpuguy83-md2man", pacman = "go-md2man", apt = "go-md2man" },
	},
	tags = { "go", "cli", "documentation", "man" },
	sources = {
		{
			url = "https://github.com/cpuguy83/go-md2man/archive/v" .. version .. ".tar.gz",
			name = "go-md2man-" .. version .. ".tar.gz",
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
-- Go's caches stay in the build directory.
local go_env = [[
	export GOPATH="$PWD/gopath"
	export GOMODCACHE="$GOPATH/pkg/mod" GOCACHE="$PWD/gocache"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}"
]]

function prepare()
	-- Fetches the Go modules (checked against go.sum) into the build
	-- directory, so that build() needs no network.
	cmd(
		go_env .. [[
		cd "go-md2man-$VER"
		go mod download
		go mod verify
	]],
		opts
	)
end

function build()
	cmd(
		go_env .. [[
		export GOPROXY=off
		cd "go-md2man-$VER"
		go build -o go-md2man .
		./go-md2man -in=go-md2man.1.md -out=go-md2man.1
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd "go-md2man-$VER"
		install -Dm755 go-md2man "$ROOT/usr/bin/go-md2man"
	]],
		opts
	)
	zman("go-md2man-" .. version .. "/go-md2man.1")
	zlicense("go-md2man-" .. version .. "/LICENSE.md")
end

function test()
	-- Upstream's unit tests, then the staged converter renders a page.
	cmd(
		go_env .. [[
		export GOPROXY=off
		(cd "go-md2man-$VER" && go test ./...)
		printf '%% zoi 1\n\n# NAME\nzoi - a test page\n\n# OPTIONS\n**--help**\n: shows help\n' > t.md
		"$ROOT/usr/bin/go-md2man" -in t.md -out t.1
		grep -q '^\.TH "ZOI" "1"' t.1
		grep -q 'a test page' t.1
		rm -f t.md t.1
	]],
		opts
	)
	return true
end
