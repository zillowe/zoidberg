local version = ZOI.VERSION or "1.8.3"
local sh = REQUIRE("sh")
-- GitHub's archive of the v1.8.3 tag, pinned by hash; it matches Alpine
-- Linux's APKBUILD (sha512).
local sha512 =
	"157896de58c42cf6aaeb2ae20a7e881c7c1be49a72170f952562e74590b4069c05d44e3adf3c65e4f75db8be4624911d251b7d1918dc33ec5bb04ad752e0f863"

-- CrowdSec, which reads the logs of services, finds attacks (guessed
-- passwords, scans of websites) and decides which addresses to ban, with its
-- tool cscli, its notification plugins, the system SQLite (as Alpine Linux)
-- and RE2. It blocks nothing by itself: @main/crowdsec-firewall-bouncer
-- does, in the firewall.
--
-- crowdsec.service is off until enabled. Its first start does what
-- upstream's packages do when installed (files/first-start): an account at
-- its own API (localhost:8080), and rules from CrowdSec's hub for the
-- services found here. crowdsec-hubupdate.timer, enabled with it, updates
-- those. Unlike them, it does not join CrowdSec's network, which shares the
-- addresses of attackers and gives a list of known ones in return:
--   sudo cscli capi register && sudo systemctl reload crowdsec
-- It runs as root, as upstream's, to read every log, but in a sandbox, and
-- logs to the journal. Its data is in /var/lib/crowdsec, which only root can
-- read.

metadata({
	name = "crowdsec",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Finds attacks in logs and shares who attacks",
	website = "https://www.crowdsec.net/",
	git = "https://github.com/crowdsecurity/crowdsec",
	-- CrowdSec is MIT; the modules linked in add the rest.
	license = "MIT AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "CrowdSec",
		website = "https://www.crowdsec.net/",
	},
	bins = { "crowdsec", "cscli" },
	backup = {
		"${usrroot}/etc/crowdsec/acquis.yaml",
		"${usrroot}/etc/crowdsec/config.yaml",
		"${usrroot}/etc/crowdsec/console.yaml",
		"${usrroot}/etc/crowdsec/console/context.yaml",
		"${usrroot}/etc/crowdsec/notifications/email.yaml",
		"${usrroot}/etc/crowdsec/notifications/file.yaml",
		"${usrroot}/etc/crowdsec/notifications/http.yaml",
		"${usrroot}/etc/crowdsec/notifications/sentinel.yaml",
		"${usrroot}/etc/crowdsec/notifications/slack.yaml",
		"${usrroot}/etc/crowdsec/notifications/splunk.yaml",
		"${usrroot}/etc/crowdsec/profiles.yaml",
		"${usrroot}/etc/crowdsec/simulation.yaml",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "crowdsec", "cscli" },
		hints = { dnf = "crowdsec", apt = "crowdsec" },
	},
	tags = { "go", "security", "daemon", "networking", "firewall" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://github.com/crowdsecurity/crowdsec/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "crowdsec-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/go",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
					"zoi:@main/re2:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/ca-certificates",
			"zoi:@core/coreutils",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/sqlite",
			-- journalctl and systemctl
			"zoi:@core/systemd",
			"zoi:@main/re2",
		},
		optional = {
			"zoi:@main/crowdsec-firewall-bouncer: blocks banned addresses in the firewall",
		},
	},
})

service({
	units = {
		systemd = { "crowdsec.service" },
	},
})

local src = "crowdsec-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-buildmode=pie -trimpath -mod=readonly -modcacherw"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]

function prepare()
	sh.run(go_env .. [[
		cd "$SRC"
		# The system SQLite, and symbols for the debug package.
		sed -i \
			-e 's/^GO_TAGS := netgo,/GO_TAGS := libsqlite3,netgo,/' \
			-e 's/^STRIP_SYMBOLS := -s$/STRIP_SYMBOLS :=/' \
			Makefile
		grep -q '^GO_TAGS := libsqlite3,' Makefile
		if grep -q '^STRIP_SYMBOLS := -s' Makefile; then exit 1; fi
		sed -i \
			-e 's|^  log_media: file|  log_media: stdout|' \
			-e '/^  daemonize:/d' \
			-e 's|/usr/local/lib/crowdsec|/usr/lib/crowdsec|' \
			-e 's|^  group: nogroup|  group: nobody|' \
			config/config.yaml
		grep -q '^  log_media: stdout' config/config.yaml
		grep -q '^  plugin_dir: /usr/lib/crowdsec/plugins/' config/config.yaml
		grep -q '^  group: nobody' config/config.yaml
		go mod download
		go mod verify
	]], { SRC = src })
end

function build()
	-- The date is fixed, so that a build can be repeated.
	sh.run(go_env .. [[
		export GOPROXY=off
		cd "$SRC"
		make build BUILD_VERSION="v$VER" BUILD_TAG=zoidberg BUILD_TIMESTAMP=unknown
		for s in bash zsh fish; do
			./cmd/crowdsec-cli/cscli completion "$s" > "completion.$s"
		done
	]], { SRC = src, VER = version })
end

function package()
	sh.run([[
		f="$PKGLUADIR/files"
		e="$ROOT/etc/crowdsec"
		cd "$SRC"
		install -Dm755 cmd/crowdsec/crowdsec "$ROOT/usr/bin/crowdsec"
		install -Dm755 cmd/crowdsec-cli/cscli "$ROOT/usr/bin/cscli"
		install -Dm755 -t "$ROOT/usr/lib/crowdsec" "$f/first-start" "$f/hubupdate"
		for p in email file http sentinel slack splunk; do
			install -Dm755 "cmd/notification-$p/notification-$p" "$ROOT/usr/lib/crowdsec/plugins/notification-$p"
			# They can hold passwords.
			install -Dm600 "cmd/notification-$p/$p.yaml" "$e/notifications/$p.yaml"
		done
		install -d "$e/acquis.d"
		install -Dm600 config/config.yaml "$e/config.yaml"
		install -Dm644 -t "$e" config/acquis.yaml config/console.yaml config/profiles.yaml config/simulation.yaml
		install -Dm644 config/context.yaml "$e/console/context.yaml"
		install -Dm644 -t "$e/patterns" config/patterns/*
		install -Dm644 config/detect.yaml "$ROOT/usr/share/crowdsec/detect.yaml"
		install -Dm644 -t "$ROOT/usr/lib/systemd/system" \
			"$f/crowdsec.service" "$f/crowdsec-hubupdate.service" "$f/crowdsec-hubupdate.timer"
		install -Dm644 "$f/crowdsec.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/crowdsec.conf"
		install -Dm644 completion.bash "$ROOT/usr/share/bash-completion/completions/cscli"
		install -Dm644 completion.zsh "$ROOT/usr/share/zsh/site-functions/_cscli"
		install -Dm644 completion.fish "$ROOT/usr/share/fish/vendor_completions.d/cscli.fish"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- Most of upstream's tests need its hub, containers or a network; those
	-- of addresses, profiles and the setup do not. The staged programs, with
	-- the installed configuration moved to a directory and port of the
	-- test, then run their API, and ban an address.
	sh.run(go_env .. [[
		export GOPROXY=off
		( cd "$SRC" && go test -tags libsqlite3,re2_cgo ./pkg/csnet/... ./pkg/csprofiles/... ./cmd/crowdsec-cli/clisetup/... )
		b="$ROOT/usr/bin"
		"$b/cscli" version 2>&1 | grep -qF "v$VER"
		readelf -d "$b/crowdsec" | grep -qF '[libsqlite3.so.0]'
		readelf -d "$b/crowdsec" | grep -q '\[libre2\.so'
		d="$(mktemp -d /tmp/crowdsec-test.XXXXXX)"
		mkdir -p "$d/etc" "$d/data"
		cp -r "$ROOT/etc/crowdsec/." "$d/etc/"
		sed -i \
			-e "s|/etc/crowdsec/|$d/etc/|" \
			-e "s|/var/lib/crowdsec/data/|$d/data/|" \
			-e "s|/usr/lib/crowdsec/|$ROOT/usr/lib/crowdsec/|" \
			-e 's|127.0.0.1:8080|127.0.0.1:18082|' \
			-e 's|listen_port: 6060|listen_port: 16060|' \
			-e 's|listen_port: 6092|listen_port: 16092|' \
			"$d/etc/config.yaml"
		: > "$d/etc/local_api_credentials.yaml"
		: > "$d/etc/online_api_credentials.yaml"
		c="$b/cscli -c $d/etc/config.yaml"
		$c machines add --auto --force -f "$d/etc/local_api_credentials.yaml"
		"$b/crowdsec" -c "$d/etc/config.yaml" -no-cs > "$d/log" 2>&1 &
		pid=$!
		ok=
		# (lapi status needs the hub's list.)
		for i in $(seq 30); do
			if $c decisions list > /dev/null 2>&1; then ok=1; break; fi
			sleep 1
		done
		if [ "$ok" = 1 ]; then
			$c decisions add --ip 192.0.2.1 && $c decisions list | grep -qF 192.0.2.1 || ok=
		fi
		kill "$pid"
		wait "$pid" || true
		test "$ok" = 1 || { cat "$d/log"; exit 1; }
		rm -rf "$d"
	]], { SRC = src, VER = version })
	return true
end
