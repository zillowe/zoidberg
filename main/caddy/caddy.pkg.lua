local version = ZOI.VERSION or "2.11.9"
local sh = REQUIRE("sh")
-- GitHub's archive of the v2.11.9 tag, pinned by hash; it matches Fedora's
-- sources and Gentoo's Manifest (sha512).
local sha512 =
	"44e7832221a6050bee5faf06902c02c64dc5fff252990abb134984185ca578043532eeefe1d4fc197d2dff39b3afa55c3f38745e6db3b663efa7f024b5956633"

-- Caddy, a web server that gets its TLS certificates by itself, as Arch
-- Linux builds it, with its patches: the last configuration is kept in
-- /var/lib/caddy, not /etc, and the commands that download another caddy are
-- gone. Its services are off until enabled and run as the user caddy in a
-- sandbox (files/): caddy.service with /etc/caddy/Caddyfile, or
-- caddy-api.service, which is set up through the API. In that Caddyfile the
-- API is a socket only the user caddy can reach, not upstream's open
-- localhost:2019. For certificates, ports 80 and 443 must be reachable from
-- the internet.
--
-- The Go modules (not in the archive) are fetched and verified against
-- go.sum in prepare(), in newer versions than the release's where those have
-- security fixes (patch 0003, from upstream; the next release has them).
-- Plugins are compiled in, so they need a build of one's own (xcaddy).

metadata({
	name = "caddy",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Web server with automatic HTTPS",
	website = "https://caddyserver.com/",
	git = "https://github.com/caddyserver/caddy",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Matthew Holt and the Caddy authors",
		website = "https://caddyserver.com/",
	},
	bins = { "caddy" },
	backup = { "${usrroot}/etc/caddy/Caddyfile" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "caddy" },
		hints = { dnf = "caddy", pacman = "caddy", apt = "caddy" },
	},
	tags = { "go", "http", "server", "daemon", "proxy" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/caddyserver/caddy/archive/v" .. version .. ".tar.gz",
			name = "caddy-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/patch",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/curl",
		},
	},
	runtime = {
		required = {
			"zoi:@core/ca-certificates",
			"zoi:@core/coreutils",
			"zoi:@core/glibc",
			-- MIME types, as Arch Linux
			"zoi:@main/mailcap",
		},
	},
})

service({
	units = {
		systemd = { "caddy.service" },
	},
})

local src = "caddy-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-buildmode=pie -trimpath -mod=readonly -modcacherw"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	sh.run(go_env .. [[
		cd "$SRC"
		for p in "$PKGLUADIR"/patches/*.patch; do
			patch -Np1 -i "$p"
		done
		go mod download
		go mod verify
	]], { SRC = src })
end

function build()
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		go build -o caddy -ldflags "-linkmode=external \
			-X github.com/caddyserver/caddy/v2.CustomVersion=v$VER" ./cmd/caddy
		mkdir man
		./caddy manpage --directory man
		for s in bash zsh fish; do
			./caddy completion "$s" > "completion.$s"
		done
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		f="$PKGLUADIR/files"
		install -Dm755 "$SRC/caddy" "$ROOT/usr/bin/caddy"
		install -Dm644 -t "$ROOT/usr/share/man/man8" "$SRC"/man/*.8
		install -Dm644 "$SRC/completion.bash" "$ROOT/usr/share/bash-completion/completions/caddy"
		install -Dm644 "$SRC/completion.zsh" "$ROOT/usr/share/zsh/site-functions/_caddy"
		install -Dm644 "$SRC/completion.fish" "$ROOT/usr/share/fish/vendor_completions.d/caddy.fish"
		install -Dm644 "$f/Caddyfile" "$ROOT/etc/caddy/Caddyfile"
		install -d "$ROOT/etc/caddy/conf.d"
		install -Dm644 "$f/index.html" "$ROOT/usr/share/caddy/index.html"
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" "$f/caddy.service" "$f/caddy-api.service"
		install -Dm644 "$f/caddy.sysusers" "$ROOT/usr/lib/sysusers.d/caddy.conf"
		install -Dm644 "$f/caddy.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/caddy.conf"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's tests of the configuration and the commands (others start
	-- servers on fixed ports); then the staged caddy accepts the installed
	-- Caddyfile and serves its page.
	sh.run(go_env .. [[
		export GOPROXY=off
		( cd "$SRC" && go test -short ./caddyconfig/... ./cmd/... ./modules/caddyhttp/rewrite/... )
		c="$ROOT/usr/bin/caddy"
		test "$("$c" version)" = "v$VER"
		if "$c" help | grep -qw upgrade; then exit 1; fi
		d="$(mktemp -d /tmp/caddy-test.XXXXXX)"
		export HOME="$d" XDG_DATA_HOME="$d" XDG_CONFIG_HOME="$d"
		sed -e "s|unix//run/caddy|unix/$d|" -e "s|/usr/share/caddy|$ROOT/usr/share/caddy|" \
			-e 's|^http:// {|http://127.0.0.1:18081 {|' -e '/^import/d' \
			"$ROOT/etc/caddy/Caddyfile" > "$d/Caddyfile"
		"$c" validate --config "$d/Caddyfile" --adapter caddyfile
		"$c" run --config "$d/Caddyfile" --adapter caddyfile > "$d/log" 2>&1 &
		pid=$!
		rc=0
		curl -sS --retry 10 --retry-connrefused http://127.0.0.1:18081/ | grep -q 'Caddy works' || rc=1
		kill "$pid"
		wait "$pid" || true
		test "$rc" = 0 || { cat "$d/log"; exit 1; }
		rm -rf "$d"
	]], { SRC = src, VER = version })
	return true
end
