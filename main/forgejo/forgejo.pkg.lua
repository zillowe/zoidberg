local version = ZOI.VERSION or "17.0.5"
local sh = REQUIRE("sh")
-- Upstream's source release, checked against its signature (Forgejo's
-- release key) and the sha256 published next to it. It has the Go modules
-- (vendor/) and a built web interface, which is built again here.
local sha256 = "aa6c032454423cd4d462b5e76ad019903ba0c8ef0beee242a1db1fa3df34c7aa"
local signing_key = "EB114F5E6C0DC2BCDD183550A4B61A2DC5923710"

-- Forgejo, a self-hosted software forge: Git repositories with issues, pull
-- requests, packages and a website, as Arch Linux builds it (PAM logins and
-- the system SQLite). The latest version, which gets fixes until the next
-- one, three months later; there is also a long-term one (15.0).
--
-- forgejo.service, off until enabled, runs as the user forgejo in a sandbox
-- (files/), with everything in /var/lib/forgejo, which others cannot read.
-- Unlike upstream's, its first setup is only reachable from this computer
-- and nobody can register: files/app.ini. The npm packages of the web
-- interface are fetched in prepare(), pinned by package-lock.json.

metadata({
	name = "forgejo",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Self-hosted lightweight software forge",
	website = "https://forgejo.org/",
	git = "https://codeberg.org/forgejo/forgejo",
	-- Forgejo is GPL-3.0-or-later with MIT parts (from Gitea); the Go and
	-- npm modules add the rest (public/assets/licenses.txt).
	license = "GPL-3.0-or-later AND MIT AND Apache-2.0 AND BSD-2-Clause AND BSD-3-Clause AND ISC AND MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Forgejo contributors",
		website = "https://forgejo.org/",
	},
	bins = { "forgejo" },
	backup = { "${usrroot}/etc/forgejo/app.ini" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		commands = { "forgejo" },
		hints = { dnf = "forgejo", pacman = "forgejo" },
	},
	tags = { "go", "git", "server", "daemon", "web" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-2xlarge-amd64",
			linux = "saas-linux-2xlarge-amd64",
		},
	},
	sources = {
		{
			url = "https://codeberg.org/forgejo/forgejo/releases/download/v"
				.. version
				.. "/forgejo-src-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/bash",
					"zoi:@core/ca-certificates",
					"zoi:@core/gcc",
					"zoi:@core/git",
					"zoi:@core/go",
					"zoi:@core/make",
					"zoi:@core/nodejs:npm",
					"zoi:@core/pam",
					"zoi:@core/pkgconf",
					"zoi:@core/sqlite",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/ca-certificates",
			"zoi:@core/git",
			"zoi:@core/glibc",
			"zoi:@core/pam",
			"zoi:@core/sqlite",
		},
		optional = {
			"zoi:@core/gnupg: signing merges",
			"zoi:@core/openssh: Git over SSH",
			"zoi:@main/git-lfs: large files",
			"zoi:@main/mariadb: MariaDB as the database",
			"zoi:@core/postgresql: PostgreSQL as the database",
		},
	},
})

service({
	units = {
		systemd = { "forgejo.service" },
	},
})

local src = "forgejo-src-" .. version
-- Go's caches stay in the build directory; the flags are Arch Linux's.
local go_env = [[
	export GOPATH="$PWD/gopath" GOCACHE="$PWD/gocache" GOTOOLCHAIN=local
	export GOFLAGS="-trimpath -mod=vendor"
	export CGO_LDFLAGS="${LDFLAGS:-}" CGO_CFLAGS="${CFLAGS:-}" CGO_CPPFLAGS="${CPPFLAGS:-}" CGO_CXXFLAGS="${CXXFLAGS:-}"
]]
-- As Arch Linux: where Forgejo looks for its files and settings.
local make_env = [[
	unset LDFLAGS
	export TAGS="bindata sqlite sqlite_unlock_notify libsqlite3 pam"
	export EXTRA_GOFLAGS="-buildmode=pie"
	s=forgejo.org/modules/setting
	export LDFLAGS="-linkmode=external -X $s.AppWorkPath=/var/lib/forgejo/ -X $s.CustomConf=/etc/forgejo/app.ini"
	export npm_config_cache="$PWD/npm-cache"
]]

function prepare()
	sh.run(make_env .. [[
		cd "$SRC"
		test -d vendor
		rm -rf public/assets/js public/assets/css public/assets/fonts
		npm ci --no-audit --no-fund
		touch node_modules
	]], { SRC = src })
end

function build()
	sh.run(go_env .. make_env .. [[
		export GOPROXY=off npm_config_offline=true
		cd "$SRC"
		make frontend
		make backend
		# The program is still called gitea.
		./gitea --version
		sed "s|^if \[ -z.*|PROG=forgejo\n&|" contrib/autocompletion/bash_autocomplete > forgejo.bash
	]], { SRC = src })
end

function package()
	sh.run([[
		f="$PKGLUADIR/files"
		install -Dm755 "$SRC/gitea" "$ROOT/usr/bin/forgejo"
		install -Dm660 "$f/app.ini" "$ROOT/etc/forgejo/app.ini"
		chmod 750 "$ROOT/etc/forgejo"
		install -Dm644 "$f/forgejo.service" "$ROOT/usr/lib/systemd/system/forgejo.service"
		install -Dm644 "$f/forgejo.sysusers" "$ROOT/usr/lib/sysusers.d/forgejo.conf"
		install -Dm644 "$f/forgejo.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/forgejo.conf"
		install -Dm644 "$SRC/forgejo.bash" "$ROOT/usr/share/bash-completion/completions/forgejo"
		install -Dm644 "$SRC/custom/conf/app.example.ini" "$ROOT/usr/share/doc/forgejo/app.example.ini"
	]], { SRC = src })
	zchown("${usrroot}/etc/forgejo", "root", "forgejo")
	zchown("${usrroot}/etc/forgejo/app.ini", "root", "forgejo")
	zlicense(src .. "/LICENSE")
	zlicense(src .. "/public/assets/licenses.txt", "LICENSE.web")
end

function test()
	-- Upstream's tests need servers. The staged forgejo makes a database
	-- and a user in a directory of the test (as root, which it refuses
	-- otherwise), and has its web interface built in.
	sh.run([[
		p="$ROOT/usr/bin/forgejo"
		"$p" --version | grep -qF "$VER"
		"$p" --version | grep -q 'libsqlite3.*pam'
		d="$(mktemp -d "$PWD/forgejo-test.XXXXXX")"
		export HOME="$d" FORGEJO_WORK_DIR="$d"
		sed -e "s|^RUN_USER.*|RUN_USER = $(id -un)\nI_AM_BEING_UNSAFE_RUNNING_AS_ROOT = true|" \
			-e "s|/var/lib/forgejo|$d|" \
			-e 's|^\[database\]|[security]\nINSTALL_LOCK = true\n\n&|' \
			"$ROOT/etc/forgejo/app.ini" > "$d/app.ini"
		# As root it stops without this app.ini.
		"$p" --config "$d/app.ini" embedded list 'public/assets/js/index.js' | grep -q 'index.js'
		"$p" --config "$d/app.ini" migrate
		"$p" --config "$d/app.ini" admin user create --username zoi --password 'Zoi-test-1' --email zoi@example.org
		"$p" --config "$d/app.ini" admin user list | grep -q 'zoi@example.org'
		rm -rf "$d"
	]], { VER = version })
	return true
end
