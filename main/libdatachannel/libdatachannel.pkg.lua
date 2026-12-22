local version = ZOI.VERSION or "0.24.8"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag (without the git submodules, which
-- this build does not use); the hash matches Alpine Linux's APKBUILD
-- (sha512). Arch Linux builds the git tag of an older release; upstream
-- signs nothing.
local sha512 =
	"99eaecf794695534bd2220469b9d575bc110eb777131d158ef529acacc2812fd8793b827eb7685e2ea6f48aa224ad87633e379b83e2ccb898fca8bb91917f64c"

-- libdatachannel, the C/C++ WebRTC network library (data channels, media
-- transport, WebSockets), as Arch Linux builds it: OpenSSL for DTLS and
-- TLS, libjuice for ICE (not libnice), the system libSRTP. Unlike Arch
-- Linux, which builds the bundled usrsctp and plog git submodules, every
-- dependency is the system's (PREFER_SYSTEM_LIB, as Fedora and Alpine
-- Linux build it): @main/usrsctp, @main/plog and nlohmann-json too. No
-- examples. obs-studio's WebRTC (WHIP) output uses it.
-- Not run: upstream's tests (Arch Linux builds none; several connect to
-- public STUN and WebSocket servers). test() makes a data channel offer
-- through the staged library instead.
--   main: libdatachannel.so.0.<minor>
--   dev:  the headers, libdatachannel.so and the CMake package

metadata({
	name = "libdatachannel",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "C/C++ WebRTC network library featuring Data Channels, Media Transport, and WebSockets",
	website = "https://libdatachannel.org/",
	git = "https://github.com/paullouisageneau/libdatachannel",
	license = "MPL-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Paul-Louis Ageneau",
		website = "https://github.com/paullouisageneau",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
	},
	sub_provides = {
		main = { "libdatachannel.so" },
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
			hints = { dnf = "libdatachannel", pacman = "libdatachannel", apt = "libdatachannel0.23" },
		},
	},
	tags = { "c++", "library", "webrtc", "networking", "websocket" },
	sources = {
		{
			url = "https://github.com/paullouisageneau/libdatachannel/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libdatachannel-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/ninja",
					"zoi:@core/nlohmann-json",
					"zoi:@core/openssl",
					"zoi:@core/pkgconf",
					"zoi:@main/libjuice:dev",
					"zoi:@main/libsrtp:dev",
					"zoi:@main/plog",
					"zoi:@main/usrsctp:dev",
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
					"zoi:@core/openssl",
					"zoi:@main/libjuice",
					"zoi:@main/libsrtp",
					"zoi:@main/usrsctp",
				},
			},
			dev = {
				required = {
					"zoi:@main/libdatachannel",
				},
			},
		},
	},
})

local src = "libdatachannel-" .. version
local dev_files = { "usr/include", "usr/lib/libdatachannel.so", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
			"-DPREFER_SYSTEM_LIB=ON",
			"-DUSE_GNUTLS=OFF",
			"-DUSE_MBEDTLS=OFF",
			"-DUSE_NICE=OFF",
			"-DNO_EXAMPLES=ON",
			"-DNO_TESTS=ON",
			"-Wno-dev",
		})
		cmake.build("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	cmake.install("build")
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The system libraries are linked, not bundled copies; a peer
		-- connection made through the staged library's C API creates a
		-- data channel and writes an SDP offer for it (host candidates
		-- only, offline).
		main = [=[
			so="$(ls "$ROOT"/usr/lib/libdatachannel.so.* | head -n 1)"
			needed=$(readelf -d "$so" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
			for l in libjuice libsrtp2 libusrsctp libssl; do
				printf '%s\n' "$needed" | grep -q "^$l\.so" || { echo "missing $l"; exit 1; }
			done
			w="$(mktemp -d "$PWD/libdatachannel-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <rtc/rtc.h>
#include <string.h>
#include <unistd.h>
static volatile int got_offer = 0;
static void on_desc(int pc, const char *sdp, const char *type, void *ptr) {
	(void) pc; (void) ptr;
	if (strcmp(type, "offer") == 0 && strstr(sdp, "m=application"))
		got_offer = 1;
}
int main(void) {
	rtcConfiguration config;
	memset(&config, 0, sizeof config);
	int pc = rtcCreatePeerConnection(&config);
	if (pc < 0)
		return 1;
	rtcSetLocalDescriptionCallback(pc, on_desc);
	if (rtcCreateDataChannel(pc, "zoi") < 0)
		return 2;
	for (int i = 0; i < 100 && !got_offer; i++)
		usleep(100000);
	rtcDeletePeerConnection(pc);
	rtcCleanup();
	return got_offer ? 0 : 3;
}
EOF
			cc -I"$SRC/include" -o "$w/t" "$w/t.c" "$so"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/rtc/rtc.hpp"
			test -f "$ROOT/usr/lib/cmake/LibDataChannel/LibDataChannelConfig.cmake"
			test -L "$ROOT/usr/lib/libdatachannel.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
