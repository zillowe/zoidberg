local version = ZOI.VERSION or "2027.01.01"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- The release tarball, pinned by hash. download.live555.com keeps only the
-- latest release; Fedora's lookaside cache, the second URL, has those
-- Fedora packages (live555). Upstream signs nothing.
local sha512 =
	"36b0320c2a006c4ef35e2119ee29e6d679d9ccd3f5bd1db24091f1d1119c5a51912984483c50ad33620037e36caf534fa21a029fb150537062d6763198128d2f"
local tarball = "live." .. version .. ".tar.gz"

-- LIVE555 Streaming Media, the RTSP/RTP/RTCP/SIP libraries, as Arch Linux's
-- live-media builds them: shared libraries (liveMedia, groupsock,
-- BasicUsageEnvironment, UsageEnvironment) with OpenSSL (RTSP over TLS,
-- SRTP), position-independent, with the synchronous RTSP client interface
-- VLC uses, in C++20, and the LIVE555 media and proxy servers. VLC's
-- RTP/RTSP access uses it (@main/vlc:plugin-live555).
-- Split into main (the libraries and servers) and dev (headers and .so
-- links; Arch keeps them in the one package).

metadata({
	name = "live-media",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "A set of C++ libraries for multimedia streaming (RTSP, RTP, RTCP, SIP)",
	website = "http://www.live555.com/liveMedia/",
	git = "http://www.live555.com/liveMedia/",
	license = "LGPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Live Networks, Inc.",
		website = "http://www.live555.com/",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "live555MediaServer", "live555ProxyServer" },
		dev = {},
	},
	sub_provides = {
		main = { "libliveMedia.so", "libgroupsock.so", "libBasicUsageEnvironment.so", "libUsageEnvironment.so" },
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
			hints = { dnf = "live555", pacman = "live-media", apt = "liblivemedia-dev" },
		},
	},
	tags = { "c++", "library", "streaming", "rtsp", "rtp" },
	sources = {
		{
			url = {
				"https://download.live555.com/" .. tarball,
				"https://src.fedoraproject.org/repo/pkgs/live555/" .. tarball .. "/sha512/" .. sha512 .. "/" .. tarball,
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
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/openssl",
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
				},
			},
			dev = {
				required = {
					"zoi:@main/live-media",
				},
			},
		},
	},
})

local src = "live"
local dev_files = {
	"usr/include",
	"usr/lib/libBasicUsageEnvironment.so",
	"usr/lib/libUsageEnvironment.so",
	"usr/lib/libgroupsock.so",
	"usr/lib/libliveMedia.so",
}

function prepare()
	once.run("prepared", function()
		-- As Arch Linux: /usr instead of /usr/local, position-independent
		-- code and the synchronous RTSP client interface (VLC's).
		sh.run(
			[[
			cd "$SRC"
			find . -name Makefile.head -exec sed -e 's|/local||g' -i {} +
			sed -E 's|(-DSOCKLEN_T=socklen_t)|\1 -fPIC -DRTSPCLIENT_SYNCHRONOUS_INTERFACE=1|g' \
				-i config.linux-with-shared-libraries
			./genMakefiles linux-with-shared-libraries
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		sh.run([[cd "$SRC" && CXXFLAGS="${CXXFLAGS:-} -std=c++20" make -j"$(nproc)"]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	end

	zlicense(src .. "/COPYING.LESSER")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged libraries: an RTSP server on a local port with a
		-- scheduler, and its URL formed, built with the staged headers.
		main = [==[
			ls "$ROOT"/usr/lib/libliveMedia.so.* "$ROOT"/usr/lib/libgroupsock.so.* >/dev/null
			test -x "$ROOT/usr/bin/live555MediaServer"
			# The headers and the .so link are in :dev: a whole copy to build with.
			all="$PWD/all"
			make -C "$SRC" DESTDIR="$all" install >/dev/null
			cat > live-test.cc <<'EOF'
#include <liveMedia.hh>
#include <BasicUsageEnvironment.hh>
#include <cstring>
int main() {
	TaskScheduler *s = BasicTaskScheduler::createNew();
	UsageEnvironment *env = BasicUsageEnvironment::createNew(*s);
	RTSPServer *srv = RTSPServer::createNew(*env, 18554, NULL);
	if (!srv) return 1;
	ServerMediaSession *sms = ServerMediaSession::createNew(*env, "zoi", "zoi", "Zoi test");
	srv->addServerMediaSession(sms);
	char *url = srv->rtspURL(sms);
	bool ok = url && std::strstr(url, ":18554/zoi") != NULL;
	delete[] url;
	Medium::close(srv);
	return ok ? 0 : 2;
}
EOF
			c++ -std=c++20 -o live-test live-test.cc \
				-I"$all/usr/include/liveMedia" -I"$all/usr/include/groupsock" \
				-I"$all/usr/include/BasicUsageEnvironment" -I"$all/usr/include/UsageEnvironment" \
				-L"$all/usr/lib" -lliveMedia -lgroupsock -lBasicUsageEnvironment -lUsageEnvironment -lssl -lcrypto
			LD_LIBRARY_PATH="$ROOT/usr/lib" ./live-test
		]==],
		dev = [[
			test -f "$ROOT/usr/include/liveMedia/liveMedia.hh"
			test -L "$ROOT/usr/lib/libliveMedia.so"
		]],
	}
	sh.run(checks[sub], { SRC = src })
	return true
end
