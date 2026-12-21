local version = ZOI.VERSION or "2.7.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball with the Go modules vendored (src-deps), as
-- Arch Linux downloads it; the hash matches Arch Linux's PKGBUILD (sha256:
-- Fedora is still at 2.6.1), and the tarball is checked against its
-- signature with the key Arch Linux lists.
local sha256 = "52a271a12bcab3b2e51c0e7baa53a2beeebc9f811d8b28d6b23662a2b70e5680"
-- Jakob Unterwurzacher's gocryptfs signing key (listed by Arch Linux).
local signing_keys = { "FFF3E01444FED7C316A3545A895F5BC123A02740" }

-- gocryptfs, the encrypted overlay filesystem (FUSE 3), as Arch Linux builds
-- it: gocryptfs and gocryptfs-xray, position-independent, with OpenSSL's
-- AES-GCM (cgo) and the vendored modules, and the manual pages, rendered
-- with @main/pandoc (make build, as Arch Linux). Plasma Vault creates
-- and opens its vaults with it. Upstream's test suite mounts filesystems
-- (FUSE), so test() runs the unit tests of the crypto and configuration
-- packages and creates a vault with the staged program.

metadata({
	name = "gocryptfs",
	repo = "main",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Encrypted overlay filesystem written in Go",
	website = "https://nuetzlich.net/gocryptfs/",
	git = "https://github.com/rfjakob/gocryptfs",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jakob Unterwurzacher and the gocryptfs contributors",
		website = "https://nuetzlich.net/gocryptfs/",
	},
	bins = { "gocryptfs", "gocryptfs-xray" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		hints = { dnf = "gocryptfs", pacman = "gocryptfs", apt = "gocryptfs" },
	},
	tags = { "go", "encryption", "filesystem", "fuse", "cli" },
	sources = {
		{
			url = "https://github.com/rfjakob/gocryptfs/releases/download/v"
				.. version
				.. "/gocryptfs_v"
				.. version
				.. "_src-deps.tar.gz",
			sha256 = sha256,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					-- The manual pages.
					"zoi:@main/pandoc",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/fuse3",
			"zoi:@core/glibc",
			"zoi:@core/openssl",
		},
	},
})

local src = "gocryptfs_v" .. version .. "_src-deps"
-- Go's caches stay in the build directory; GOPROXY=off keeps the build on
-- the vendored modules.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOPROXY=off
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}"
	export GOFLAGS="-buildmode=pie -trimpath -mod=vendor"
]]

function build()
	once.run("built", function()
		-- As Arch Linux (make build: the programs, then the manual pages).
		sh.run(go_env .. [[
			cd "$SRC"
			./build.bash
			./Documentation/MANPAGE-render.bash
		]], { SRC = src })
	end)
end

function package()
	sh.run(
		[[
		install -Dm755 -t "$ROOT/usr/bin" "$SRC/gocryptfs" "$SRC/gocryptfs-xray/gocryptfs-xray"
		install -Dm644 -t "$ROOT/usr/share/man/man1" \
			"$SRC/Documentation/gocryptfs.1" "$SRC/Documentation/gocryptfs-xray.1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Unit tests that need no FUSE mount, then a vault created and read
	-- with the staged program.
	sh.run(
		go_env
			.. [[
		(cd "$SRC" && go test ./internal/configfile/ ./internal/contentenc/ ./internal/cryptocore/ ./internal/nametransform/)
		g="$ROOT/usr/bin/gocryptfs"
		"$g" -version | grep -q "gocryptfs v$VER"
		readelf -d "$g" | grep -q 'libcrypto\.so'
		rm -rf test-vault && mkdir test-vault
		"$g" -init -q -scryptn 10 -extpass 'echo test-password' test-vault
		test -f test-vault/gocryptfs.conf
		"$g" -info test-vault | grep -q 'Creator:'
		test -x "$ROOT/usr/bin/gocryptfs-xray"
		grep -q '^\.TH' "$ROOT/usr/share/man/man1/gocryptfs.1"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
