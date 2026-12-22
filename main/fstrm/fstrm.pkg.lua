local version = ZOI.VERSION or "0.6.1"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; the hash
-- matches Arch Linux's sha256sums. Upstream's own tarball server
-- (dl.farsightsecurity.com, which Fedora and Alpine Linux use) did not
-- answer. Upstream publishes no signature.
local sha256 = "4f0f7ad2b760119c441aba58271e84de683b3cc138530d02710896641866e2d2"

-- Frame Streams, a light-weight framing protocol for transporting data
-- (DNSTAP logs, for unbound and others), as Arch Linux builds it: the
-- library and the fstrm_capture, fstrm_dump and fstrm_replay tools (on
-- libevent), with the build system regenerated (autoreconf, the tag has no
-- configure) and upstream's checks. Split as Fedora splits it:
--   main:  libfstrm
--   dev:   headers, .so link and pkg-config file
--   utils: fstrm_capture, fstrm_dump, fstrm_replay

metadata({
	name = "fstrm",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C implementation of the Frame Streams data transport protocol",
	website = "https://github.com/farsightsec/fstrm",
	git = "https://github.com/farsightsec/fstrm",
	-- As Fedora has it: MIT, with the NTP license for code in the bundled
	-- libmy helpers.
	license = "MIT AND NTP",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Farsight Security and the fstrm contributors",
		website = "https://github.com/farsightsec/fstrm",
	},
	sub_packages = { "main", "dev", "utils" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		utils = { "fstrm_capture", "fstrm_dump", "fstrm_replay" },
	},
	sub_provides = {
		main = { "libfstrm.so" },
		dev = {},
		utils = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			libs = { "libfstrm.so.0" },
			hints = { dnf = "fstrm", pacman = "fstrm", apt = "libfstrm0" },
		},
		utils = {
			commands = { "fstrm_capture" },
			hints = { dnf = "fstrm-utils", pacman = "fstrm", apt = "fstrm-bin" },
		},
	},
	tags = { "c", "library", "dnstap", "networking" },
	sources = {
		{
			url = "https://github.com/farsightsec/fstrm/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "fstrm-" .. version .. ".tar.gz",
			sha256 = sha256,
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
					"zoi:@core/libevent",
					"zoi:@core/libtool",
					"zoi:@core/make",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/fstrm",
				},
			},
			utils = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libevent",
					"zoi:@main/fstrm",
				},
			},
		},
	},
})

local src = "fstrm-" .. version
local dev_files = {
	"usr/include",
	"usr/lib/libfstrm.so",
	"usr/lib/pkgconfig",
}
local utils_files = {
	"usr/bin",
	"usr/share/man/man1",
}

function prepare()
	once.run("prepared", function()
		sh.run([[cd "$SRC" && autoreconf -fiv]], { SRC = src })
	end)
end

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static" })
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[rm -f "$ROOT"/usr/lib/*.la]])
	if sub == "main" then
		files.remove(dev_files)
		files.remove(utils_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "utils" then
		files.keep(utils_files)
	end

	zlicense(src .. "/LICENSE")
	zlicense(src .. "/COPYRIGHT")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's checks (as Arch Linux's check()), then a control frame
		-- encoded and decoded with the staged library.
		main = [[
			make -C "$SRC" -k check
			test -e "$ROOT/usr/lib/libfstrm.so.0"
			w="$(mktemp -d "$PWD/fstrm-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <fstrm.h>
#include <string.h>
int main(void)
{
	static const char ct[] = "protobuf:dnstap.Dnstap";
	struct fstrm_control *c = fstrm_control_init();
	struct fstrm_control *d = fstrm_control_init();
	uint8_t buf[256];
	size_t len = sizeof(buf);
	const uint8_t *got;
	size_t got_len;
	fstrm_control_type t;
	fstrm_control_set_type(c, FSTRM_CONTROL_START);
	fstrm_control_add_field_content_type(c, (const uint8_t *)ct, strlen(ct));
	if (fstrm_control_encode(c, buf, &len, FSTRM_CONTROL_FLAG_WITH_HEADER) != fstrm_res_success)
		return 1;
	if (fstrm_control_decode(d, buf, len, FSTRM_CONTROL_FLAG_WITH_HEADER) != fstrm_res_success)
		return 2;
	if (fstrm_control_get_type(d, &t) != fstrm_res_success || t != FSTRM_CONTROL_START)
		return 3;
	if (fstrm_control_get_field_content_type(d, 0, &got, &got_len) != fstrm_res_success
		|| got_len != strlen(ct) || memcmp(got, ct, got_len) != 0)
		return 4;
	fstrm_control_destroy(&c);
	fstrm_control_destroy(&d);
	return 0;
}
EOF
			cc -I"$SRC/fstrm" -I"$SRC" "$w/t.c" -o "$w/t" -L"$ROOT/usr/lib" -l:libfstrm.so.0
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]],
		dev = [[
			test -f "$ROOT/usr/include/fstrm.h"
			test -f "$ROOT/usr/include/fstrm/control.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libfstrm)" = "$VER"
		]],
		-- The tools are built on libevent.
		utils = [[
			for t in fstrm_capture fstrm_dump fstrm_replay; do
				test -x "$ROOT/usr/bin/$t"
			done
			readelf -d "$ROOT/usr/bin/fstrm_capture" | grep -q 'libevent'
		]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
