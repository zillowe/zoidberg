local version = ZOI.VERSION or "2.1.4"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Upstream (the Debian maintainer) publishes no tarballs of its own; the
-- release is distributed as Debian's orig tarball, generated from the
-- `upstream/<version>` tag. The hash matches the signed Debian .dsc, and the
-- contents match the salsa.debian.org tag archive.
local sha512 =
	"533becbe83709c98d55c1fad9995a3dc970c9c47de87c352f67dfd2bf1e3635568a2a08492cade00ec1567083e9c5360c75b8476a3b1049203ae98296b5f6775"

-- As Arch Linux builds it: SysV IPC between libfakeroot and faked, the
-- library in its own directory (found through ld.so.conf.d), translated
-- manual pages (po4a), and upstream's test suite as Arch runs it. Rocky
-- Linux does not ship fakeroot.

metadata({
	name = "fakeroot",
	repo = "core",
	version = version,
	revision = "3",
	debug = { sub_package = true },
	description = "Tool for simulating superuser privileges",
	website = "https://tracker.debian.org/pkg/fakeroot",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The fakeroot developers",
		website = "https://tracker.debian.org/pkg/fakeroot",
	},
	bins = { "fakeroot", "faked" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "fakeroot" },
		hints = { dnf = "fakeroot", pacman = "fakeroot" },
	},
	tags = { "c", "cli", "build-tool" },
	sources = {
		{
			url = {
				"https://deb.debian.org/debian/pool/main/f/fakeroot/fakeroot_" .. version .. ".orig.tar.xz",
				"https://ftp.debian.org/debian/pool/main/f/fakeroot/fakeroot_" .. version .. ".orig.tar.xz",
			},
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- Arch packaging assumes the base-devel group
					-- without its header, fakeroot fakes no ACLs
					"zoi:@core/acl:dev",
					"zoi:@core/autoconf",
					"zoi:@core/automake",
					"zoi:@core/gcc",
					"zoi:@core/libtool",
					"zoi:@core/make",
					-- the test suite's uudecode
					"zoi:@core/perl",
					"zoi:@core/po4a",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bash",
			"zoi:@core/filesystem",
			"zoi:@core/glibc",
			"zoi:@core/sed",
			"zoi:@core/util-linux",
		},
	},
})

local src = "fakeroot-" .. version

function prepare()
	-- The release tarball ships no generated build files (upstream no
	-- longer includes them), so configure has to be generated.
	sh.run([[cd "$SRC" && autoreconf -fi]], { SRC = src })
end

function build()
	-- Perl distributions install po4a into the vendor_perl script dir:
	-- configure looks for po4a, and make then builds the translated manual
	-- pages.
	sh.run(
		[[
		export PATH="$PATH:/usr/bin/vendor_perl"
		cd "$SRC"
		./configure --prefix=/usr --libdir=/usr/lib/libfakeroot --disable-static --with-ipc=sysv
		make -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		export PATH="$PATH:/usr/bin/vendor_perl"
		make -C "$SRC" DESTDIR="$ROOT" install
		install -dm755 "$ROOT/usr/lib/ld.so.conf.d/"
		echo '/usr/lib/libfakeroot' > "$ROOT/usr/lib/ld.so.conf.d/fakeroot.conf"
		find "$ROOT/usr/lib" -name '*.la' -delete
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	-- README for sysv/tcp usage
	zdoc(src .. "/README")
end

function test()
	-- Upstream's test suite, as Arch Linux runs it; then the staged
	-- fakeroot, with its staged library and daemon, makes a command
	-- believe it is root and keeps a faked owner for a file. The suite
	-- unpacks a uuencoded archive, and sharutils (uudecode) is not packaged.
	-- The build may run as root, whose chown would really change the owner:
	-- FAKEROOTDONTTRYCHOWN keeps fakeroot from trying.
	sh.run(
		[[
		mkdir -p tools
		cat >tools/uudecode <<'PERL'
#!/usr/bin/perl
while (<>) {
	if (!$out && /^begin [0-7]+ (\S+)/) { open($out, ">", $1) or die; binmode $out; next }
	last if /^end/;
	print $out unpack("u", $_) if $out;
}
PERL
		chmod +x tools/uudecode
		PATH="$PWD/tools:$PATH" make -C "$SRC" VERBOSE=1 check
	]],
		{ SRC = src }
	)
	sh.run(
		[[
		lib="$ROOT/usr/lib/libfakeroot/libfakeroot.so"
		test -f "$lib"
		"$ROOT/usr/bin/fakeroot" --version | grep -F "$VER"
		w="$(mktemp -d "$PWD/fakeroot-test.XXXXXX")"
		out="$(FAKEROOTDONTTRYCHOWN=1 "$ROOT/usr/bin/fakeroot" -l "$lib" -f "$ROOT/usr/bin/faked" -- \
			sh -c 'touch "$1/f" && chown 1234:4321 "$1/f" && echo "$(id -u) $(stat -c %u:%g "$1/f")"' _ "$w")"
		real="$(stat -c %u "$w/f")"
		echo "faked: $out, real: $real, running as $(id -u)"
		test "$out" = "0 1234:4321"
		test "$real" = "$(id -u)"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
