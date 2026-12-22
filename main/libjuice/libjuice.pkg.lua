local version = ZOI.VERSION or "1.7.3"
local cmake = REQUIRE("cmake")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Arch Linux's
-- PKGBUILD (sha512), the only published hash (newer releases have none
-- yet). Upstream publishes no tarball of its own and signs nothing.
local sha512 =
	"7e2dadbdb1fed947caac8080df81bf8126d9d8f7ee99df3d6e0973c1e58cff03a9df9f444b3a8cf8830f3641026aa168e43436eeda7e9dd173e27b0bcc8f06eb"

-- libjuice, the UDP Interactive Connectivity Establishment (ICE) library
-- (with its STUN/TURN server), as Arch Linux builds it: a shared library,
-- its own hash functions (no Nettle), the headers and CMake package
-- (LibJuice::LibJuice). @main/libdatachannel uses it for ICE, as Arch
-- Linux's does. Not run: upstream's tests (as Arch Linux, which builds
-- none: several reach public STUN servers). test() gathers local
-- candidates through the staged library instead.
--   main: libjuice.so.<version>
--   dev:  the headers, libjuice.so and the CMake package

metadata({
	name = "libjuice",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "UDP Interactive Connectivity Establishment (ICE) library",
	website = "https://github.com/paullouisageneau/libjuice",
	git = "https://github.com/paullouisageneau/libjuice",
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
		main = { "libjuice.so" },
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
			hints = { pacman = "libjuice", apt = "libjuice1" },
		},
	},
	tags = { "c", "library", "networking", "ice", "webrtc" },
	sources = {
		{
			url = "https://github.com/paullouisageneau/libjuice/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "libjuice-" .. version .. ".tar.gz",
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
					"zoi:@main/libjuice",
				},
			},
		},
	},
})

local src = "libjuice-" .. version
local dev_files = { "usr/include", "usr/lib/libjuice.so", "usr/lib/cmake" }

function build()
	once.run("built", function()
		cmake.configure(src, "build", {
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
		-- An ICE agent made through the staged library writes a local
		-- description with its ICE credentials (offline: no STUN server).
		main = [=[
			so="$(ls "$ROOT"/usr/lib/libjuice.so.* | head -n 1)"
			test -e "$so"
			w="$(mktemp -d "$PWD/libjuice-test.XXXXXX")"
			cat > "$w/t.c" <<'EOF'
#include <juice/juice.h>
#include <string.h>
int main(void) {
	juice_config_t config;
	memset(&config, 0, sizeof config);
	juice_agent_t *agent = juice_create(&config);
	if (agent == NULL)
		return 1;
	char sdp[JUICE_MAX_SDP_STRING_LEN];
	if (juice_get_local_description(agent, sdp, sizeof sdp) != 0)
		return 2;
	juice_destroy(agent);
	return strstr(sdp, "a=ice-ufrag:") ? 0 : 3;
}
EOF
			cc -I"$SRC/include" -o "$w/t" "$w/t.c" "$so"
			LD_LIBRARY_PATH="$ROOT/usr/lib" "$w/t"
			rm -rf "$w"
		]=],
		dev = [[
			test -f "$ROOT/usr/include/juice/juice.h"
			test -f "$ROOT/usr/lib/cmake/LibJuice/LibJuiceConfig.cmake"
			test -L "$ROOT/usr/lib/libjuice.so"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src })
	end
	return true
end
