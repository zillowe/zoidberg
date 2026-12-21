local version = ZOI.VERSION or "021"
local sh = REQUIRE("sh")
-- Checked against Arch Linux's sha256sums and upstream's signature.
local sha512 =
	"2ae2a00a7cdfc5c74cc0cc8d7a4042eae9a0f78b83d8ead77fb2cb55f99095f463b6b2bb0aed3238eeb256e404f1427043f6bca5262b38cd19f0c3237d96a11b"
-- Release signing key (Michael Büsch), as listed by Arch Linux.
local signing_key = "757FAB7CED1814AE15B4836E5FB027474203454C"

-- As Arch Linux builds it (Rocky Linux does not ship it): the program and
-- its manual page. Upstream has no test suite.

metadata({
	name = "b43-fwcutter",
	repo = "core",
	version = version,
	revision = "2",
	debug = { sub_package = true },
	description = "Firmware extractor for the b43 kernel module",
	website = "https://wireless.docs.kernel.org/en/latest/en/users/drivers/b43.html",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Michael Büsch and the b43 developers",
		website = "https://bues.ch/b43/fwcutter/",
	},
	bins = { "b43-fwcutter" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "b43-fwcutter" },
		hints = { dnf = "b43-fwcutter", pacman = "b43-fwcutter" },
	},
	tags = { "c", "cli", "firmware", "wireless" },
	sources = {
		{
			url = "https://bues.ch/b43/fwcutter/b43-fwcutter-" .. version .. ".tar.xz",
			sha512 = sha512,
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
					"zoi:@core/gcc",
					"zoi:@core/make",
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

local src = "b43-fwcutter-" .. version

function build()
	-- The Makefile builds with -Os and no hardening unless CFLAGS is set:
	-- without it, Arch Linux's makepkg flags (optimised, with debugging
	-- information for the debug package, fortified string functions and a
	-- stack clash check), and full RELRO when linking; a
	-- position-independent program also where the compiler does not make
	-- one by default. They go in the environment, as makepkg passes them:
	-- the Makefile adds its own flags to them, which a CFLAGS= argument to
	-- make would replace.
	sh.run(
		[[
		cd "$SRC"
		export CFLAGS="${CFLAGS:--g -O2 -pipe -fno-plt -fexceptions -Wp,-D_FORTIFY_SOURCE=3 -Wformat -Werror=format-security -fstack-clash-protection -fcf-protection -fPIE}"
		export LDFLAGS="${LDFLAGS:--Wl,-O1 -Wl,--sort-common -Wl,--as-needed -Wl,-z,relro -Wl,-z,now -pie}"
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -Dm755 b43-fwcutter "$ROOT/usr/bin/b43-fwcutter"
		install -Dm644 b43-fwcutter.1 "$ROOT/usr/share/man/man1/b43-fwcutter.1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
end

function test()
	-- The staged program reports its version, lists the Broadcom driver
	-- files it knows, and refuses a file that is not one of them (it
	-- matches drivers by their MD5 sums) without writing any firmware.
	sh.run(
		[[
		b43="$ROOT/usr/bin/b43-fwcutter"
		"$b43" --version | grep -F "version $VER"
		"$b43" --list | grep -q wl_apsta
		printf 'not a driver\n' > not-a-driver.o
		mkdir -p fw-out
		if "$b43" -w fw-out not-a-driver.o > identify.log; then
			echo "b43-fwcutter accepted a file that is not a driver" >&2
			exit 1
		fi
		grep -q 'not supported by b43-fwcutter' identify.log
		[ -z "$(ls -A fw-out)" ]
	]],
		{ VER = version }
	)
	return true
end
