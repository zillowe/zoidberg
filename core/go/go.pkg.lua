local version = ZOI.VERSION or "1.27.5"
-- The hash matches Gentoo's Manifest. The release is also signed; the
-- signature is verified below.
local sha512 = "01f9ab35cf9860028a5f8528823658c7e4905404719e7714ea7e6978748c9817401c1361d3e025e12cc3f07b3cabdedc1910a5cc4a8adc75b3d578eb92dabace"
-- Google's Linux package signing key, which signs Go releases; listed as a
-- valid key by Arch Linux.
local signing_key = "EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796"

metadata({
	name = "go",
	repo = "core",
	version = version,
	revision = "1",
	description = "Core compiler tools for the Go programming language",
	website = "https://go.dev/",
	git = "https://go.googlesource.com/go",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Go Authors",
		website = "https://go.dev/",
	},
	bins = { "go", "gofmt" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "go" },
		hints = { dnf = "gcc-go", pacman = "go" },
	},
	-- As Arch Linux: GCC's Go front end also installs go and gofmt.
	conflicts = { "gcc:gcc-go" },
	tags = { "go", "compiler", "toolchain" },
	sources = {
		{
			url = "https://go.dev/dl/go" .. version .. ".src.tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					-- Go is built with Go (GOROOT_BOOTSTRAP).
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
local opts = { check = true, env = { VER = version } }

function build()
	-- As Arch Linux.
	cmd(
		[[
		export GOROOT_FINAL=/usr/lib/go
		export GOROOT_BOOTSTRAP=/usr/lib/go
		export GOEXPERIMENT=nodwarf5
		cd go/src
		./make.bash -v
	]],
		opts
	)
end

function package()
	cmd(
		[[
		cd go
		goarch="$(./bin/go env GOARCH)"
		install -d "$ROOT/usr/bin" "$ROOT/usr/lib/go" "$ROOT/usr/share/doc/go" \
			"$ROOT/usr/lib/go/pkg/linux_${goarch}_dynlink" "$ROOT/usr/lib/go/pkg/linux_${goarch}_race"
		cp -a bin pkg src lib misc api test "$ROOT/usr/lib/go"
		cp -r doc/* "$ROOT/usr/share/doc/go"
		ln -sf /usr/lib/go/bin/go "$ROOT/usr/bin/go"
		ln -sf /usr/lib/go/bin/gofmt "$ROOT/usr/bin/gofmt"
		ln -sf /usr/share/doc/go "$ROOT/usr/lib/go/doc"
		install -D -m644 VERSION "$ROOT/usr/lib/go/VERSION"
		rm -rf "$ROOT/usr/lib/go/pkg/bootstrap" "$ROOT/usr/lib/go/pkg/obj/go-build"
		install -D -m644 go.env "$ROOT/usr/lib/go/go.env"
	]],
		opts
	)
	zlicense("go/LICENSE")
end

function test()
	cmd(
		[[
		"$ROOT/usr/lib/go/bin/go" version | grep -F "go$VER"
	]],
		opts
	)
	return true
end
