local version = ZOI.VERSION or "0.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball; the hash matches Alpine Linux's APKBUILD,
-- Gentoo's Manifest and Fedora's sources file (sha512). Upstream publishes
-- no signature.
local sha512 =
	"e25e6968a3183ac0628ce1000840fd6f9f636e92ba984d6a72b76fb2a98ec632d2de4c66a8e4c05ef30655c2a4a13ab35f89606fa7d79a54cfa8506543ca57af"

-- opusfile, Xiph.Org's library for opening, seeking and decoding .opus
-- files (and http(s) streams, through OpenSSL), as Arch Linux builds it,
-- with upstream's fix for CVE-2022-47021 (commit 0a4cd79, patches/; Fedora
-- and Alpine Linux apply it too, and its sha512 matches Alpine Linux's
-- APKBUILD) and without the Doxygen API reference. @main/opus-tools and
-- @main/sox use it. Split:
--   main: libopusfile.so.0 and libopusurl.so.0
--   dev:  the headers, .so links and pkg-config files

metadata({
	name = "opusfile",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library for opening, seeking and decoding .opus files",
	website = "https://opus-codec.org/",
	git = "https://gitlab.xiph.org/xiph/opusfile",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Xiph.Org Foundation",
		website = "https://opus-codec.org/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libopusfile.so", "libopusurl.so" },
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			libs = { "libopusfile.so.0", "libopusurl.so.0" },
			hints = { dnf = "opusfile", pacman = "opusfile", apt = "libopusfile0" },
		},
	},
	tags = { "c", "library", "audio", "opus", "ogg" },
	sources = {
		{
			url = "https://downloads.xiph.org/releases/opus/opusfile-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{ path = "patches/opusfile-CVE-2022-47021.patch" },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/libogg:dev",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libogg",
					"zoi:@core/openssl",
					"zoi:@core/opus",
				},
			},
			dev = {
				required = {
					"zoi:@core/libogg:dev",
					"zoi:@core/openssl",
					"zoi:@core/opus:dev",
					"zoi:@main/opusfile",
				},
			},
		},
	},
})

local src = "opusfile-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i ../opusfile-CVE-2022-47021.patch]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--disable-doc" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its files; no libtool
	-- archives.
	autotools.install(src)
	files.remove({ "usr/lib/*.la" })
	if sub == "main" then
		files.keep({ "usr/lib/libopusfile.so.*", "usr/lib/libopusurl.so.*" })
	elseif sub == "dev" then
		files.keep({ "usr/include", "usr/lib/libopusfile.so", "usr/lib/libopusurl.so", "usr/lib/pkgconfig" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		main = [[
			test -e "$ROOT/usr/lib/libopusfile.so.0"
			readelf -d "$ROOT/usr/lib/libopusurl.so.0" | grep -q 'NEEDED.*\[libssl\.so'
		]],
		-- Through the staged headers and libraries: a buffer that is not
		-- Ogg Opus is rejected, and an unreachable URL fails cleanly.
		dev = [[
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion opusfile)" = "$VER"
			w="$(mktemp -d "$PWD/opusfile-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <opusfile.h>
int main(void)
{
	static const unsigned char junk[64] = { 'R', 'I', 'F', 'F' };
	int err = 0;
	if (op_test(NULL, junk, sizeof junk) != OP_ENOTFORMAT)
		return 1;
	if (op_open_url("http://127.0.0.1:1/x.opus", &err, NULL) != NULL || err == 0)
		return 2;
	return 0;
}
EOF
			cc -I"$ROOT/usr/include/opus" $(pkg-config --cflags ogg opus) \
				"$w/t.c" -o "$w/t" -L"$PWD/$SRC/.libs" -lopusurl -lopusfile
			LD_LIBRARY_PATH="$PWD/$SRC/.libs" "$w/t"
			rm -rf "$w"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
