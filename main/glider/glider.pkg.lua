local version = ZOI.VERSION or "0.16.4"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, pinned by hash (upstream signs
-- nothing); the hash matches Arch Linux's PKGBUILD (sha512).
local sha512 =
	"f7ed47456636b63ae04f948f2a237831d5b4d48a1c336085268d00b14659545f06ef140cdd0afbaef3128aed4241c4b49558da3d8924e093fbc06e4cd1c53aaf"

-- A small proxy server that listens for and forwards with many protocols
-- (HTTP, SOCKS5, Shadowsocks, SSH, ...), as Arch Linux builds it, with
-- upstream's glider@.service (configurations in /etc/glider).
-- @main/parlex/hardening:outgoing lets programs out through it.

metadata({
	name = "glider",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Forward proxy with support for many protocols",
	website = "https://github.com/nadoo/glider",
	git = "https://github.com/nadoo/glider",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "nadoo and the glider contributors",
		website = "https://github.com/nadoo/glider",
	},
	bins = { "glider" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "go", "cli", "network", "proxy" },
	sources = {
		{
			url = "https://github.com/nadoo/glider/archive/v" .. version .. ".tar.gz",
			name = "glider-" .. version .. ".tar.gz",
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
			"zoi:@core/curl",
			"zoi:@core/python",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

-- GOFLAGS are Arch Linux's.
local env = {
	VER = version,
	GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
}

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		cd "glider-$VER"
		go mod download
		go mod verify
	]],
		env
	)
end

function build()
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		export CGO_LDFLAGS="${LDFLAGS:-}"
		cd "glider-$VER"
		go build -ldflags "-linkmode external -extldflags \"${LDFLAGS:-}\"" -o glider .
	]],
		env
	)
end

function package()
	sh.run(
		[[
		install -Dm755 "glider-$VER/glider" "$ROOT/usr/bin/glider"
		install -Dm644 -t "$ROOT/etc/glider" "glider-$VER/config/glider.conf.example"
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" "glider-$VER/systemd/glider@.service"
	]],
		env
	)
	zlicense("glider-" .. version .. "/LICENSE")
	zdoc("glider-" .. version .. "/README.md")
end

function test()
	-- Upstream's tests; then a page is fetched through the staged proxy
	-- over HTTP and over SOCKS5, which one port takes both.
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		(cd "glider-$VER" && go test ./...)

		w="$(mktemp -d "$PWD/glider-test.XXXXXX")"
		echo zoidberg > "$w/page"
		python3 -m http.server --bind 127.0.0.1 --directory "$w" 18080 >/dev/null 2>&1 &
		web=$!
		"$ROOT/usr/bin/glider" -listen mixed://127.0.0.1:18081 >/dev/null 2>&1 &
		proxy=$!
		trap 'kill $web $proxy' EXIT
		for scheme in http socks5h; do
			curl -fsS --noproxy '' --retry 10 --retry-delay 1 --retry-all-errors \
				-x "$scheme://127.0.0.1:18081" http://127.0.0.1:18080/page | grep -qx zoidberg
		done
	]],
		env
	)
	return true
end
