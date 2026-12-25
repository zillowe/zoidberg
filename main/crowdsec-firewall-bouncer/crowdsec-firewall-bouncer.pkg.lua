local version = ZOI.VERSION or "0.0.38"
local sh = REQUIRE("sh")
-- GitHub's archive of the v0.0.38 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512).
local sha512 =
	"1e1676f136473239823d45501774081b7f8fb3544687276425cf689ab0bbd6a5bba1b8cb64a8df904a5a919fa47a38d474fd8ada4e3126fadea2e9df0b7b9219"

-- The part of CrowdSec that blocks: it asks CrowdSec's API which addresses
-- are banned and drops their packets, here with nftables. It has tables of
-- its own (crowdsec, crowdsec6), so it works next to firewalld or one's own
-- rules, and the bans are gone when it stops.
--
-- crowdsec-firewall-bouncer.service, off until enabled, runs as a user of
-- its own that may only change the network, not as root as upstream's (its
-- iptables mode needs root). Its first start gets a key from the CrowdSec
-- on the same system, as upstream's packages do when installed
-- (files/first-start); for one on another system, the key and address go to
-- /etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml.local.

metadata({
	name = "crowdsec-firewall-bouncer",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Blocks the addresses CrowdSec has banned, with nftables",
	website = "https://docs.crowdsec.net/u/bouncers/firewall",
	git = "https://github.com/crowdsecurity/cs-firewall-bouncer",
	-- The bouncer is MIT; the modules linked in add the rest.
	license = "MIT AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "CrowdSec",
		website = "https://www.crowdsec.net/",
	},
	bins = { "crowdsec-firewall-bouncer" },
	backup = { "${usrroot}/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "crowdsec-firewall-bouncer" },
		hints = { apt = "crowdsec-firewall-bouncer" },
	},
	tags = { "go", "security", "daemon", "networking", "firewall" },
	sources = {
		{
			url = "https://github.com/crowdsecurity/cs-firewall-bouncer/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "cs-firewall-bouncer-" .. version .. ".tar.gz",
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
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/ca-certificates",
			"zoi:@core/coreutils",
			"zoi:@core/glibc",
			"zoi:@core/grep",
		},
		optional = {
			"zoi:@core/nftables: looking at the blocked addresses",
			"zoi:@main/crowdsec: finding attackers on this system",
		},
	},
})

service({
	units = {
		systemd = { "crowdsec-firewall-bouncer.service" },
	},
})

local src = "cs-firewall-bouncer-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-buildmode=pie -trimpath -mod=readonly -modcacherw"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	sh.run(go_env .. [[
		cd "$SRC"
		sed \
			-e 's|^mode: .*|mode: nftables|' \
			-e 's|^log_mode: file|log_mode: stdout|' \
			-e 's|^api_key: .*|api_key: ""|' \
			config/crowdsec-firewall-bouncer.yaml > bouncer.yaml
		if grep -q '[$]{' bouncer.yaml; then exit 1; fi
		grep -q '^log_mode: stdout' bouncer.yaml
		go mod download
		go mod verify
	]], { SRC = src })
end

function build()
	-- Upstream's Makefile links statically and strips.
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		v=github.com/crowdsecurity/go-cs-lib/version
		go build -o crowdsec-firewall-bouncer \
			-ldflags "-linkmode=external -X $v.Version=v$VER -X $v.Tag=zoidberg -X $v.BuildDate=unknown"
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		f="$PKGLUADIR/files"
		n=crowdsec-firewall-bouncer
		install -Dm755 "$SRC/$n" "$ROOT/usr/bin/$n"
		install -Dm755 "$f/first-start" "$ROOT/usr/lib/$n/first-start"
		install -Dm640 "$SRC/bouncer.yaml" "$ROOT/etc/crowdsec/bouncers/$n.yaml"
		install -Dm644 "$f/$n.service" "$ROOT/usr/lib/systemd/system/$n.service"
		install -Dm644 "$f/$n.sysusers" "$ROOT/usr/lib/sysusers.d/$n.conf"
	]], { SRC = src })
	zchown("${usrroot}/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml", "root", "crowdsec-firewall-bouncer")
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream's unit tests (the others change a firewall); then the staged
	-- program accepts the installed configuration, without touching one.
	sh.run(go_env .. [[
		export GOPROXY=off
		( cd "$SRC" && go test ./... )
		b="$ROOT/usr/bin/crowdsec-firewall-bouncer"
		"$b" -version | grep -qF "v$VER"
		c=bouncer-test.yaml
		cp "$ROOT/etc/crowdsec/bouncers/crowdsec-firewall-bouncer.yaml" "$c"
		# What files/first-start looks for: no key yet, then one.
		if "$b" -c "$c" -T | grep -Eq '^(api_key: *"?[^" ]|cert_path:)'; then exit 1; fi
		printf 'mode: dry-run\napi_key: "zoi"\n' > "$c.local"
		"$b" -c "$c" -T | grep -Eq '^(api_key: *"?[^" ]|cert_path:)'
		"$b" -c "$c" -t
	]], { SRC = src, VER = version })
	return true
end
