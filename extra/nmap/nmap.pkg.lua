local version = ZOI.VERSION or "7.993"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Arch Linux's PKGBUILD
-- (sha512). Its signature is made with the Nmap Project's DSA-1024 key
-- (436D66AB9A798425FDA0E3F801AF9F036B9355D0, the one Arch lists), which
-- Zoi rejects, so the tarball is pinned by hash.
local sha512 =
	"782e53591aff0e87e8a4685f439f7a74fec64d69a5052fd45b76a2ba0cdb848d7a7b8b9dc302424de826a3731a634ce4cfa08c49ac38a2cf8832433f0f7bdb3a"

-- Nmap, the network scanner, with Ncat (the netcat of the Nmap project,
-- Fedora's nmap-ncat), Nping and the Nmap Scripting Engine, as Arch Linux
-- builds it: against the system's libpcap, PCRE2, zlib, libssh2, OpenSSL
-- and Lua 5.4 (@main/lua54; the bundled copies are deleted first), and
-- split as Arch: nmap (with ncat and nping) and ndiff (the Python tool
-- comparing two scans). In extra: since 7.90 Nmap is under the Nmap
-- Public Source License, which neither the OSI nor the FSF has approved
-- (Fedora stays at 7.92 for that reason). Left out: Arch's zenmap
-- sub-package (the GTK front end), whose build needs setuptools-gettext,
-- not packaged.

metadata({
	name = "nmap",
	repo = "extra",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Utility for network discovery and security auditing",
	website = "https://nmap.org",
	git = "https://github.com/nmap/nmap",
	license = "LicenseRef-NPSL-0.95",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Gordon Lyon and the Nmap Project",
		website = "https://nmap.org",
	},
	sub_packages = { "main", "ndiff" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nmap", "ncat", "nping" },
		ndiff = { "ndiff" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "nmap", "ncat", "nping" },
			hints = { dnf = "nmap", pacman = "nmap", apt = "nmap" },
		},
		ndiff = {
			commands = { "ndiff" },
			hints = { pacman = "ndiff", apt = "ndiff" },
		},
	},
	tags = { "c++", "cli", "networking", "security", "scanner" },
	sources = {
		{
			url = "https://nmap.org/dist/nmap-" .. version .. ".tar.bz2",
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
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/libpcap",
					"zoi:@core/libssh2",
					"zoi:@core/libtool",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					"zoi:@core/python/build",
					"zoi:@core/python/installer",
					"zoi:@core/python/setuptools",
					"zoi:@core/python/wheel",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/lua54",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/glibc",
					"zoi:@core/libpcap",
					"zoi:@core/libssh2",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/zlib",
					"zoi:@main/lua54",
				},
			},
			ndiff = {
				required = {
					"zoi:@core/python",
				},
			},
		},
	},
})

local src = "nmap-" .. version

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: no bundled libraries, and the build system
		-- regenerated.
		sh.run(
			[[
			cd "$SRC"
			rm -r liblua libpcap libpcre macosx mswin32 libssh2 libz
			autoreconf -fiv -I /usr/share/gettext/m4
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run(
			[[
			cd "$SRC"
			./configure \
				--prefix=/usr \
				--with-libpcap=/usr \
				--with-libpcre=/usr \
				--with-zlib=/usr \
				--with-libssh2=/usr \
				--with-liblua=/usr \
				--without-ndiff \
				--without-zenmap
			make -j"$(nproc)"
			python -m build --wheel --no-isolation ndiff
		]],
			{ SRC = src }
		)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	if sub == "ndiff" then
		sh.run(
			[[
			cd "$SRC"
			python -m installer --destdir="$ROOT" ndiff/dist/*.whl
			install -Dm644 -t "$ROOT/usr/share/man/man1" ndiff/docs/ndiff.1
		]],
			{ SRC = src }
		)
	else
		sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
		zlicense(src .. "/docs/3rd-party-licenses.txt")
		zdoc(src .. "/README.md")
		zdoc(src .. "/docs/nmap.usage.txt")
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "ndiff" then
		-- ndiff's own tests (as Arch Linux's check()), and the staged tool.
		sh.run(
			[=[
			cd "$SRC/ndiff"
			python ndifftest.py
			site="$(ls -d "$ROOT"/usr/lib/python3*/site-packages)"
			PYTHONPATH="$site" "$ROOT/usr/bin/ndiff" --help | grep -qi 'usage'
		]=],
			{ SRC = src }
		)
		return true
	end
	-- Upstream's tests (as Arch Linux's check()), then the staged
	-- programs: their features, a scan of the loopback interface (an
	-- unprivileged TCP connect scan) that finds a port Ncat listens on,
	-- and an NSE script run against it.
	sh.run([[make -C "$SRC" check]], { SRC = src })
	sh.run(
		[[
		B="$ROOT/usr/bin"
		export NMAPDIR="$ROOT/usr/share/nmap"
		v="$("$B/nmap" --version)"
		printf '%s\n' "$v"
		printf '%s\n' "$v" | grep -F "Nmap version $VER"
		for l in liblua-5.4 openssl- libssh2- libpcre2- libpcap- libz-; do
			printf '%s\n' "$v" | grep -q -- "$l" || { echo "missing $l" >&2; exit 1; }
		done
		"$B/ncat" --version 2>&1 | grep -q 'Ncat'
		port=47391
		"$B/ncat" -l 127.0.0.1 "$port" --keep-open --sh-exec 'echo zoi-banner' &
		ncat_pid=$!
		trap 'kill "$ncat_pid" 2>/dev/null || true' EXIT
		sleep 1
		out="$("$B/nmap" -sT -Pn -p "$port" --script banner 127.0.0.1)"
		printf '%s\n' "$out"
		printf '%s\n' "$out" | grep -q "^$port/tcp open"
		printf '%s\n' "$out" | grep -q 'zoi-banner'
		test "$(printf 'x\n' | "$B/ncat" 127.0.0.1 "$port")" = zoi-banner
	]],
		{ VER = version }
	)
	return true
end
