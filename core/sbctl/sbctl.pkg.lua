local version = ZOI.VERSION or "0.18"
-- The release tarball (upstream's `git archive` of the tag plus a VERSION
-- file; Arch Linux builds the signed tag). The hash matches Gentoo's
-- Manifest (app-crypt/sbctl).
local sha512 = "afe029aaee85a561b8060769fcfdfd9114e7a840847c713fae91fba1c910d2de22bb9ad6e8168188d2f72f2dd1a49b503af679625fc24ce63e33c95f02d23f52"
-- Release signing key (Morten Linderud), as listed by Arch Linux.
local signing_key = "C100346676634E80C940FB9E9C02FF419FECBE16"

metadata({
	name = "sbctl",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Secure Boot key manager",
	website = "https://github.com/Foxboron/sbctl",
	git = "https://github.com/Foxboron/sbctl",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Morten Linderud",
		website = "https://github.com/Foxboron",
	},
	bins = { "sbctl" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "sbctl" },
		hints = { dnf = "sbctl", pacman = "sbctl" },
	},
	tags = { "go", "cli", "efi", "secure-boot", "boot" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- a2x, for the man pages (with docbook-xsl and xsltproc).
					"zoi:@core/asciidoc",
					"zoi:@core/curl",
					"zoi:@core/docbook-xsl",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					-- piv-go (YubiKey-held keys) links libpcsclite through cgo.
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			-- objcopy, to build unified kernel images (sbctl bundle).
			"zoi:@core/binutils",
			"zoi:@core/glibc",
			"zoi:@core/pcsclite",
			"zoi:@core/util-linux",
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
		SHA512 = sha512,
		GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
	},
}

function prepare()
	local tarball = "sbctl-" .. version .. ".tar.gz"
	cmd(
		[[
		base="https://github.com/Foxboron/sbctl/releases/download/$VER"
		curl -sSfL --retry 3 --retry-all-errors "$base/sbctl-$VER.tar.gz" -o "sbctl-$VER.tar.gz"
		curl -sSfL --retry 3 --retry-all-errors "$base/sbctl-$VER.tar.gz.sig" -o "sbctl-$VER.tar.gz.sig"
		echo "$SHA512  sbctl-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "sbctl-$VER.tar.gz"]], opts)
	-- Fetches the Go modules (pinned by go.sum) into the build directory,
	-- so that build() needs no network.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "sbctl-$VER"
		go mod download
	]],
		opts
	)
end

function build()
	-- As Arch Linux: the program (its version from the tarball's VERSION
	-- file) and the man pages.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_LDFLAGS="${LDFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		cd "sbctl-$VER"
		test "$(cat VERSION)" = "$VER"
		make
	]],
		opts
	)
end

function package()
	-- The program, man pages, shell completions and the kernel-install
	-- plugin that signs kernels installed with systemd's kernel-install.
	-- Arch Linux's pacman and mkinitcpio hooks have no counterpart here.
	-- (The install target rebuilds the program, so it gets the same flags.)
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_LDFLAGS="${LDFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		cd "sbctl-$VER"
		make PREFIX=/usr DESTDIR="$ROOT" install
		# The license goes where zlicense() puts it.
		rm -rf "$ROOT/usr/share/licenses/sbctl"
	]],
		opts
	)

	zlicense("sbctl-" .. version .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (`go test`; the integration tests boot a VM and
	-- are behind a build tag), then the installed program.
	cmd(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		cd "sbctl-$VER"
		go test ./...
		"$ROOT/usr/bin/sbctl" --help >/dev/null
		"$ROOT/usr/bin/sbctl" completion bash | grep -q sbctl
	]],
		opts
	)
	return true
end
