local version = ZOI.VERSION or "4.99.7"
local sha512 = "5f6bf26d72fd12d31320ab06cd9051226df513bdc9a1ed682f290fac0170d402fe6727a416d437f8cef15c2015512a63bbfecd68c9b36cc3a93c8ef952b0c730"
-- Release signing key (The Tcpdump Group), matching Arch Linux's
-- validpgpkeys (the same key as @core/libpcap). The hash matches Arch's
-- PKGBUILD, Gentoo's Manifest and Alpine Linux's APKBUILD (sha512).
local signing_key = "1F166A5742ABB9E0249A8D30E089DEF1D9C15D0D"

metadata({
	name = "tcpdump",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Powerful command-line packet analyzer",
	website = "https://www.tcpdump.org/",
	git = "https://github.com/the-tcpdump-group/tcpdump",
	license = "BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The Tcpdump Group",
		website = "https://www.tcpdump.org",
	},
	bins = { "tcpdump" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "tcpdump" },
		hints = { dnf = "tcpdump", pacman = "tcpdump" },
	},
	tags = { "c", "cli", "packet-capture", "networking" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/cmake",
					"zoi:@core/curl",
					"zoi:@core/gcc",
					"zoi:@core/libcap-ng",
					"zoi:@core/libpcap",
					"zoi:@core/make",
					"zoi:@core/openssl",
					-- The test suite (tests/TESTrun) is a Perl script.
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/libcap-ng",
			"zoi:@core/libpcap",
			"zoi:@core/openssl",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version, SHA512 = sha512 } }

function prepare()
	local tarball = "tcpdump-" .. version .. ".tar.gz"
	cmd(
		[[
		fetch() {
			for base in \
				"https://www.tcpdump.org/release"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "tcpdump-$VER.tar.gz"
		fetch "tcpdump-$VER.tar.gz.sig"
		echo "$SHA512  tcpdump-$VER.tar.gz" | sha512sum -c -
	]],
		opts
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig", key) then
		error("bad upstream signature on " .. tarball)
	end
	cmd([[tar -xf "tcpdump-$VER.tar.gz"]], opts)
end

function build()
	-- As Arch Linux's PKGBUILD (CMake; libcap-ng privilege dropping and
	-- OpenSSL for ESP decryption are found automatically), with its check().
	cmd(
		[[
		cmake \
			-DCMAKE_INSTALL_PREFIX=/usr \
			-DCMAKE_BUILD_TYPE=None \
			-Wno-dev \
			-B build \
			-S "tcpdump-$VER"
		cmake --build build --verbose
		make VERBOSE=1 check -C build
	]],
		opts
	)
end

function package()
	cmd(
		[[
		DESTDIR="$ROOT" cmake --install build
		# Parlex has no /usr/sbin.
		if [ -d "$ROOT/usr/sbin" ]; then
			mkdir -p "$ROOT/usr/bin"
			mv "$ROOT"/usr/sbin/* "$ROOT/usr/bin/"
			rmdir "$ROOT/usr/sbin"
		fi
	]],
		opts
	)

	zlicense("tcpdump-" .. version .. "/LICENSE")
	zdoc("tcpdump-" .. version .. "/CHANGES")
	zdoc("tcpdump-" .. version .. "/README.md")
end

function test()
	cmd(
		[[
		"$ROOT/usr/bin/tcpdump" --version
		"$ROOT/usr/bin/tcpdump" --version | grep -qF "tcpdump version $VER"
		# Reads one of the upstream test captures (no capture privileges needed).
		"$ROOT/usr/bin/tcpdump" -nr "tcpdump-$VER/tests/print-flags.pcap" >/dev/null
	]],
		opts
	)
	return true
end
