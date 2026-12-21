local version = ZOI.VERSION or "0.5.13.6"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
local sha512 =
	"71ffe0b8cce03278dc2a4a0d94a3e0b6497eae49b36f42914b392f22bcb304a31ace97ee57253d44f1f439bffc6f1ef42086131919a4790c824d898a4a9d9d5e"
-- Upstream publishes no signed releases; as Arch Linux, the source is
-- kernel.org's snapshot of the release tag. Hashed from a download whose
-- files match the v0.5.13.6 tag in kernel.org's git (Arch is still on
-- 0.5.13.5).

-- As Arch Linux builds it, with libedit line editing. Upstream has no test
-- suite (Arch runs none); test() runs POSIX shell scripts with the staged
-- dash. Rocky Linux does not ship dash.

metadata({
	name = "dash",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "POSIX compliant shell that aims to be as small as possible",
	website = "http://gondor.apana.org.au/~herbert/dash/",
	license = "BSD-3-Clause AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Herbert Xu and the dash contributors",
		website = "http://gondor.apana.org.au/~herbert/dash/",
	},
	-- Only /usr/bin/dash: /bin/sh stays bash's.
	bins = { "dash" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "dash" },
		hints = { dnf = "dash", pacman = "dash" },
	},
	tags = { "c", "shell", "posix" },
	sources = {
		{
			url = "https://git.kernel.org/pub/scm/utils/dash/dash.git/snapshot/dash-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libedit",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libedit",
		},
	},
})

-- As Arch Linux's dash.install: dash is a valid login shell (both paths, as
-- core/bash registers its own).
hooks({
	post_install = {
		"[ -f /etc/shells ] && grep -qe '^/bin/dash$' /etc/shells || echo '/bin/dash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/dash$' /etc/shells || echo '/usr/bin/dash' >> /etc/shells",
	},
	post_upgrade = {
		"[ -f /etc/shells ] && grep -qe '^/bin/dash$' /etc/shells || echo '/bin/dash' >> /etc/shells",
		"[ -f /etc/shells ] && grep -qe '^/usr/bin/dash$' /etc/shells || echo '/usr/bin/dash' >> /etc/shells",
	},
	pre_remove = {
		"[ ! -f /etc/shells ] || sed -i -e '/^\\/bin\\/dash$/d' -e '/^\\/usr\\/bin\\/dash$/d' /etc/shells",
	},
})

local src = "dash-" .. version

function prepare()
	-- The snapshot has no generated configure.
	sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
end

function build()
	-- Arch Linux's options: dash in /usr/bin (an empty exec prefix keeps
	-- the bindir as given).
	autotools.configure(src, {
		"--bindir=/usr/bin",
		"--mandir=/usr/share/man",
		"--exec-prefix=",
		"--with-libedit",
	})
	autotools.make(src, { "V=1" })
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged dash runs a script using POSIX features: arithmetic,
	-- parameter expansion, functions with local variables, here-documents,
	-- case, traps on exit, set -e, and command substitution.
	sh.run([[
		d="$ROOT/usr/bin/dash"
		cat > dash-test.sh <<'SH'
set -e
f() { local x="$1"; echo "${x%.tar.gz}-$((6 * 7))"; }
r="$(f zoi.tar.gz)"
[ "$r" = zoi-42 ]
case "$r" in zoi-*) ;; *) exit 1 ;; esac
n=0
while read -r line; do n=$((n + 1)); done <<LINES
a
b
c
LINES
[ "$n" -eq 3 ]
v=abcdef
[ "${#v}" -eq 6 ] && [ "${v#abc}" = def ]
trap 'echo trapped' EXIT
SH
		test "$("$d" dash-test.sh)" = trapped
		if "$d" -c 'set -e; false; echo not reached'; then
			echo "set -e did not stop dash" >&2
			exit 1
		fi
		test -f "$ROOT/usr/share/man/man1/dash.1"
	]])
	return true
end
