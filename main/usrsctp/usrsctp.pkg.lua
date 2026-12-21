local version = ZOI.VERSION or "0.9.5.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Fedora's sources
-- file (sha512). Upstream publishes no tarball of its own and signs
-- nothing.
local sha512 =
	"7b28706449f9365ba9750fd39925e7171516a1e3145d123ec69a12486637ae2393ad4c587b056403298dc13c149f0b01a262cbe4852abca42e425d7680c77ee3"

-- usrsctp, the portable userland SCTP stack (WebRTC data channels run
-- over it), as Fedora builds it with Meson: IPv4 and IPv6, no debug
-- output, no example programs, warnings not fatal. Arch Linux has no
-- usrsctp package (its libdatachannel builds the bundled git submodule);
-- @main/libdatachannel builds against this one, as Fedora and Alpine Linux
-- do.
--   main: libusrsctp.so.2
--   dev:  usrsctp.h, libusrsctp.so and the pkg-config file

metadata({
	name = "usrsctp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable SCTP userland stack",
	website = "https://github.com/sctplab/usrsctp",
	git = "https://github.com/sctplab/usrsctp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The usrsctp authors",
		website = "https://github.com/sctplab/usrsctp",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libusrsctp.so" },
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
			libs = { "libusrsctp.so.2" },
			hints = { dnf = "usrsctp", apt = "libusrsctp2" },
		},
	},
	tags = { "c", "library", "networking", "sctp", "webrtc" },
	sources = {
		{
			url = "https://github.com/sctplab/usrsctp/archive/" .. version .. "/usrsctp-" .. version .. ".tar.gz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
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
					"zoi:@main/usrsctp",
				},
			},
		},
	},
})

local src = "usrsctp-" .. version
local dev_files = { "usr/include", "usr/lib/libusrsctp.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dwerror=false",
			"-Dsctp_debug=false",
			"-Dsctp_inet=true",
			"-Dsctp_inet6=true",
			"-Dsctp_build_programs=false",
		})
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	meson.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE.md")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (Fedora's %check), then a program that starts
		-- the stack over UDP encapsulation, opens an SCTP socket and shuts
		-- down through the staged library.
		main = [=[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libusrsctp.so.2"
			w="$(mktemp -d "$PWD/usrsctp-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <usrsctp.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
int main(void) {
	usrsctp_init(0, NULL, NULL);
	struct socket *s = usrsctp_socket(AF_INET, SOCK_STREAM, IPPROTO_SCTP, NULL, NULL, 0, NULL);
	if (s == NULL)
		return 1;
	usrsctp_close(s);
	for (int i = 0; i < 50 && usrsctp_finish() != 0; i++)
		usleep(100000);
	return 0;
}
EOF
			cc -I"$SRC/usrsctplib" -o "$w/t" "$w/t.c" -L"$ROOT/usr/lib" -l:libusrsctp.so.2 -lpthread
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/usrsctp.h"
			test -L "$ROOT/usr/lib/libusrsctp.so"
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" usrsctp
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
