local version = ZOI.VERSION or "1.106.7"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release's tag; upstream publishes no source
-- archive or checksum of its own.
local sha256 = "2d94275c1370e6cf1e759fb292ba2b9907cf96de53094b9af19b12ae52abc38e"
-- The commit the tag is on (the archive names it: git get-tar-commit-id).
-- The programs report it with their version. Update it with the version.
local commit = "d2641f8fb86254fe12d145ff57e6846603ef0257"

-- Tailscale: a WireGuard network between one's own computers. tailscaled is
-- the daemon, tailscale the command that controls it. Built with the flags
-- and version stamps of upstream's build_dist.sh, as it asks distributions
-- to, and with upstream's systemd units. What differs from upstream:
--
--   updates: built without the updater (ts_omit_clientupdate). On a system
--     it does not know, it downloads upstream's binaries over the package's,
--     and a network's administrator can start that from afar.
--   logs:    tailscaled sends its log to log.tailscale.com from its start,
--     before anybody logged in. /etc/default/tailscaled turns that off
--     (--no-logs-no-support) and says how to turn it on.
--
-- The service is not enabled, and with the logs off nothing is sent to
-- Tailscale before `tailscale up`.
--
-- Nothing has to be set in the firewall or with sysctl to reach other
-- computers. tailscaled adds its own rules, with nftables itself or with
-- iptables where that is installed. firewalld still decides what may come in
-- from the network's computers: tailscale0 is in its default zone. A subnet
-- router or exit node needs IP forwarding turned on by its administrator.

metadata({
	name = "tailscale",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Private WireGuard network between your computers",
	website = "https://tailscale.com",
	git = "https://github.com/tailscale/tailscale",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Tailscale Inc and contributors",
		website = "https://tailscale.com",
	},
	bins = { "tailscale", "tailscaled" },
	backup = { "${usrroot}/etc/default/tailscaled" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "tailscale", "tailscaled" },
		hints = { dnf = "tailscale", pacman = "tailscale" },
	},
	tags = { "go", "daemon", "vpn", "wireguard", "networking" },
	sources = {
		{
			url = "https://github.com/tailscale/tailscale/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "tailscale-" .. version .. ".tar.gz",
			sha256 = sha256,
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
			"zoi:@core/ca-certificates",
			"zoi:@core/glibc",
			"zoi:@core/systemd",
		},
	},
})

service({
	units = {
		systemd = { "tailscaled.service" },
	},
	-- Installing it starts nothing.
	run_at_load = false,
})

-- GOFLAGS are Arch Linux's.
local env = {
	VER = version,
	COMMIT = commit,
	GOFLAGS = "-buildmode=pie -trimpath -mod=readonly -modcacherw",
}

function prepare()
	-- Fetches the Go modules (verified against go.sum) into the build
	-- directory, so that build() needs no network.
	once.run("prepared", function()
		sh.run(
			[[
			export GOPATH="$PWD/gopath"
			export GOMODCACHE="$GOPATH/pkg/mod"
			cd "tailscale-$VER"
			test "$(cat VERSION.txt)" = "$VER"
			sed -i 's|/usr/sbin/|/usr/bin/|g' cmd/tailscaled/tailscaled.service
			go mod download
			go mod verify
		]],
			env
		)
	end)
end

function build()
	-- build_dist.sh, with the version from here instead of git and the
	-- distribution's compiler and linker flags.
	sh.run(
		[[
		export GOPATH="$PWD/gopath"
		export GOMODCACHE="$GOPATH/pkg/mod"
		export GOPROXY=off
		export CGO_CPPFLAGS="${CPPFLAGS:-}"
		export CGO_CFLAGS="${CFLAGS:-}"
		export CGO_CXXFLAGS="${CXXFLAGS:-}"
		export CGO_LDFLAGS="${LDFLAGS:-}"
		cd "tailscale-$VER"
		long="$VER-t$(printf %.9s "$COMMIT")"
		v=tailscale.com/version
		for p in tailscale tailscaled; do
			go build -tags=ts_omit_clientupdate \
				-ldflags "-X $v.longStamp=$long -X $v.shortStamp=$VER -X $v.gitCommitStamp=$COMMIT -linkmode external -extldflags \"${LDFLAGS:-}\"" \
				-o "$p" "./cmd/$p"
		done
		for s in bash fish zsh; do
			./tailscale completion "$s" > "completion.$s"
		done
	]],
		env
	)
end

function package()
	sh.run(
		[[
		cd "tailscale-$VER"
		install -Dm755 -t "$ROOT/usr/bin" tailscale tailscaled
		units="$ROOT/usr/lib/systemd/system"
		install -Dm644 -t "$units" cmd/tailscaled/tailscaled.service \
			cmd/tailscaled/tailscale-wait-online.service \
			cmd/tailscaled/tailscale-online.target
		install -Dm644 "$PKGLUADIR/files/tailscaled.default" "$ROOT/etc/default/tailscaled"
		share="$ROOT/usr/share"
		install -Dm644 completion.bash "$share/bash-completion/completions/tailscale"
		install -Dm644 completion.fish "$share/fish/vendor_completions.d/tailscale.fish"
		install -Dm644 completion.zsh "$share/zsh/site-functions/_tailscale"
	]],
		env
	)
	zlicense("tailscale-" .. version .. "/LICENSE")
	zlicense("tailscale-" .. version .. "/PATENTS")
end

function test()
	-- The staged daemon starts without a network, a TUN device or root, with
	-- the flags of the staged configuration, and waits for a login: no log
	-- upload, and no try to reach Tailscale (it would stop with a panic:
	-- TS_PANIC_IF_HIT_MAIN_CONTROL). (Upstream's own tests want
	-- root, a network and tools of their own; Arch Linux runs none either.)
	sh.run(
		[[
		B="$ROOT/usr/bin"
		fail() { echo "$*" >&2; exit 1; }
		"$B/tailscale" version | tee version.txt
		grep -qxF "$VER" version.txt
		grep -qF "$COMMIT" version.txt
		"$B/tailscaled" --version > version.txt
		grep -qxF "$VER" version.txt
		"$B/tailscale" --help > help.txt 2>&1 || true
		grep -qE '^ +up ' help.txt
		if grep -qE '^ +update ' help.txt; then fail "the updater is built in"; fi
		for f in bash-completion/completions/tailscale fish/vendor_completions.d/tailscale.fish zsh/site-functions/_tailscale; do
			grep -q __complete "$ROOT/usr/share/$f"
		done
		unit="$ROOT/usr/lib/systemd/system/tailscaled.service"
		grep -q '^ExecStart=/usr/bin/tailscaled ' "$unit"
		if grep -q sbin "$unit"; then fail "the unit has a path in sbin"; fi

		. "$ROOT/etc/default/tailscaled"
		test "$PORT" = 41641
		T="$(mktemp -d /tmp/tailscale.XXXXXX)"
		TS_PANIC_IF_HIT_MAIN_CONTROL=1 "$B/tailscaled" --tun=userspace-networking --statedir="$T" \
			--socket="$T/s" --port=0 $FLAGS > "$T/log" 2>&1 &
		pid=$!
		trap 'kill "$pid" 2>/dev/null || true; cat "$T/log"; rm -rf "$T"' EXIT
		state=
		for i in $(seq 60); do
			"$B/tailscale" --socket="$T/s" status --json > "$T/status" 2>/dev/null || true
			if grep -q '"BackendState": "NeedsLogin"' "$T/status"; then state=ok; break; fi
			sleep 1
		done
		test "$state" = ok || fail "tailscaled does not wait for a login"
		sleep 3
		grep -q 'You have disabled logging' "$T/log"
		kill -0 "$pid" || fail "tailscaled ended by itself"
		kill "$pid"
		wait "$pid"
	]],
		env
	)
	return true
end
