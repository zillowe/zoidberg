local version = ZOI.VERSION or "1.17"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, hashed from a download (Arch Linux
-- builds the same tag from git). Upstream publishes no signature.
local sha512 =
	"fe9fb4bb272d0480f01462410309de136cceeb4a058b801fae0ec63d1e07e80ab93cc1d873825538f106ce6711f57535c9c0e89d12fc72f718edc6a046867c63"

-- A small, static web server in one C file (mkparlex serve hands out
-- network boot files with it), as Arch Linux builds it: with Arch's units
-- (darkhttpd.service serves /srv/http as the http user, darkhttpd@ADDRESS
-- on one address) and test suite. Rocky Linux leaves it to EPEL.

metadata({
	name = "darkhttpd",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Small and secure static web server",
	website = "https://unix4lyfe.org/darkhttpd/",
	git = "https://github.com/emikulic/darkhttpd",
	license = "ISC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Emil Mikulic",
		website = "https://unix4lyfe.org/darkhttpd/",
	},
	bins = { "darkhttpd" },
	backup = { "${usrroot}/etc/conf.d/mimetypes" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "darkhttpd" },
		hints = { dnf = "darkhttpd", pacman = "darkhttpd", apt = "darkhttpd" },
	},
	tags = { "c", "daemon", "web", "http", "server" },
	sources = {
		{
			url = "https://github.com/emikulic/darkhttpd/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "darkhttpd-" .. version .. ".tar.gz",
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
					"zoi:@core/make",
					-- the test suite (built with AddressSanitizer and UBSan)
					"zoi:@core/gcc:libasan",
					"zoi:@core/gcc:libubsan",
					"zoi:@core/python",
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

local src = "darkhttpd-" .. version

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" CFLAGS="${CFLAGS:--O2}"]], { SRC = src })
	end)
end

function package()
	sh.run(
		[[
		install -Dm755 "$SRC/darkhttpd" "$ROOT/usr/bin/darkhttpd"
		install -Dm644 "$PKGLUADIR/files/darkhttpd.service" "$PKGLUADIR/files/darkhttpd@.service" \
			-t "$ROOT/usr/lib/systemd/system"
		# The units' --mimetypes file, for extra types (empty: the built-in
		# ones).
		install -d "$ROOT/etc/conf.d"
		: > "$ROOT/etc/conf.d/mimetypes"
		install -Dm644 "$SRC/README.md" -t "$ROOT/usr/share/doc/darkhttpd"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's test suite (as Arch Linux's check), then the staged
	-- server serves a file. Its forbidden and unreadable cases expect a 403
	-- for directories without read permission, which root reads anyway:
	-- built as root (as on CI), they are left out.
	sh.run(
		[[
		if [ "$(id -u)" = 0 ]; then
			sed -i -E '/^\s*\["(forbidden|unreadable)",/d' "$SRC/devel/test.py"
			if grep -Eq '^\s*\["(forbidden|unreadable)",' "$SRC/devel/test.py"; then
				echo "the root-only cases are still in test.py" >&2
				exit 1
			fi
		fi
		make -C "$SRC" test
		dir="$(mktemp -d)"
		echo parlex > "$dir/index.txt"
		"$ROOT/usr/bin/darkhttpd" "$dir" --addr 127.0.0.1 --port 18980 --daemon --pidfile "$dir.pid"
		sleep 1
		python3 -c 'import urllib.request; assert urllib.request.urlopen("http://127.0.0.1:18980/index.txt").read() == b"parlex\n"'
		kill "$(cat "$dir.pid")"
		rm -rf "$dir" "$dir.pid"
	]],
		{ SRC = src }
	)
	return true
end
