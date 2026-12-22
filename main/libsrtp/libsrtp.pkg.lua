local version = ZOI.VERSION or "2.8.3"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the tag; the hash matches Fedora's sources file.
-- Arch Linux builds the git tag. Upstream publishes no signature.
local sha512 =
	"3de17fac1960370e8ab9cd85e6addc543136012e6c4a28e44ecf14ad9274702fe04ca5819142e8b54c68fce37d4dd51e4171820dd68fb020a2d08a86bc03b584"

-- As Arch Linux builds it: libsrtp2 with NSS as its crypto library (AES-GCM
-- and AES-ICM 192/256), without NSS's KDF, upstream's tests (with libpcap
-- for the pcap tests). main has libsrtp2; dev the headers, .so link and
-- pkg-config file; docs the Doxygen API reference (Arch's libsrtp-docs).

metadata({
	name = "libsrtp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library implementing the Secure Real-time Transport Protocol (SRTP)",
	website = "https://github.com/cisco/libsrtp",
	git = "https://github.com/cisco/libsrtp",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Cisco Systems and the libSRTP contributors",
		website = "https://github.com/cisco/libsrtp",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libsrtp2.so" },
		dev = {},
		docs = {},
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
			libs = { "libsrtp2.so.1" },
			hints = { dnf = "libsrtp", pacman = "libsrtp", apt = "libsrtp2-1" },
		},
	},
	tags = {
		"c",
		"library",
		"networking",
		"crypto",
		"rtp",
	},
	sources = {
		{
			url = "https://github.com/cisco/libsrtp/archive/v" .. version .. "/libsrtp-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libpcap",
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/nspr",
					"zoi:@core/nss",
					"zoi:@core/pkgconf",
					-- ps, for upstream's tests (Arch's checkdepends)
					"zoi:@core/procps-ng",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/nspr",
					"zoi:@core/nss",
				},
			},
			dev = {
				required = {
					"zoi:@main/libsrtp",
				},
			},
			docs = {},
		},
	},
})

local src = "libsrtp-" .. version
local dev_files = { "usr/include", "usr/lib/libsrtp2.so", "usr/lib/pkgconfig" }

function build()
	once.run("built", function()
		meson.setup(src, "build", {
			"-Dcrypto-library=nss",
			"-Dcrypto-library-kdf=disabled",
			"-Ddoc=enabled",
			"-Dtests=enabled",
			"-Dpcap-tests=enabled",
			"-Dfuzzer=disabled",
		})
		meson.compile("build")
		sh.run([[meson compile -C build doc]])
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "docs" then
		sh.run([[
			install -dm755 "$ROOT/usr/share/doc"
			cp -a build/html "$ROOT/usr/share/doc/libsrtp"
		]])
	else
		meson.install("build")
		if sub == "main" then
			files.remove(dev_files)
		elseif sub == "dev" then
			files.keep(dev_files)
		end
	end

	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux's check()).
		main = [[
			meson test -C build --print-errorlogs
			test -e "$ROOT/usr/lib/libsrtp2.so.1"
			readelf -d "$ROOT/usr/lib/libsrtp2.so.1" | grep -q 'libnss3'
		]],
		dev = [[
			test -f "$ROOT/usr/include/srtp2/srtp.h"
			test "$(pkg-config --with-path="$ROOT/usr/lib/pkgconfig" --modversion libsrtp2)" = "$VER"
		]],
		docs = [[
			test -f "$ROOT/usr/share/doc/libsrtp/index.html"
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], { SRC = src, VER = version })
	end
	return true
end
