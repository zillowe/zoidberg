local version = ZOI.VERSION or "1.32.0"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNUstep's release tarball (GitHub release asset, mirrored on
-- ftp.gnustep.org); the hash matches Arch Linux's PKGBUILD and Fedora's
-- sources file (sha512). Its signature is made with GNUstep's DSA-1024
-- key (83AAE47CE829A4146EF83420CA868D4C99149679, the one Arch lists),
-- which Zoi rejects, so the tarball is pinned by hash.
local sha512 =
	"300ddec1ac30184982aba4e2949e5c1e51f18cbfe89bfb05d1073dd91902d350164b963bac3589b978a20b96959d98b3c1d745c61490df20087396ea1276d659"

-- GNUstep Base, the Foundation library (NSString, NSArray, NSData,
-- NSRunLoop, NSURL, ...) of GNUstep in Objective-C on GCC's libobjc, as
-- Arch Linux builds it: TLS through GnuTLS (with Arch's removal of the
-- gnutls_transport_set_lowat call GnuTLS dropped), ICU, libffi for
-- NSInvocation, libxml2 and libxslt for NSXMLDocument, Avahi for
-- NSNetServices (zeroconf), GMP for NSDecimal, zlib, and the gdomap,
-- defaults, plmerge and other tools, with Arch's patch (patches/) that
-- builds the tools as C17 for GCC 15. The Unarchiver (@main/unarchiver)
-- is built on it.

metadata({
	name = "gnustep-base",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "The GNUstep base library",
	website = "https://www.gnustep.org",
	git = "https://github.com/gnustep/libs-base",
	license = "GPL-2.0-only AND GPL-3.0-only AND LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNUstep developers",
		website = "https://www.gnustep.org",
	},
	bins = { "autogsdoc", "defaults", "gdnc", "gdomap", "plmerge", "plparse" },
	provides = { "libgnustep-base.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libgnustep-base.so.1.32" },
		hints = { dnf = "gnustep-base", pacman = "gnustep-base", apt = "libgnustep-base1.31" },
	},
	tags = { "objective-c", "library", "gnustep", "foundation" },
	sources = {
		{
			url = {
				"https://github.com/gnustep/libs-base/releases/download/base-"
					.. (version:gsub("%.", "_"))
					.. "/gnustep-base-"
					.. version
					.. ".tar.gz",
				"https://ftp.gnustep.org/pub/gnustep/core/gnustep-base-" .. version .. ".tar.gz",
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
					"zoi:@core/gcc:gcc-objc",
					"zoi:@core/gcc:libobjc",
					"zoi:@core/gmp",
					"zoi:@core/gnutls",
					"zoi:@core/icu",
					"zoi:@core/libffi",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/avahi:dev",
					"zoi:@main/gnustep-make",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libobjc",
			"zoi:@core/glibc",
			"zoi:@core/gmp",
			"zoi:@core/gnutls",
			"zoi:@core/icu",
			"zoi:@core/libffi",
			"zoi:@core/libxml2",
			"zoi:@core/libxslt",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
			"zoi:@main/avahi",
		},
	},
})

local src = "gnustep-base-" .. version

function prepare()
	once.run("prepared", function()
		sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/ftbfs-gcc15.patch"]], { SRC = src })
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux: _FORTIFY_SOURCE=2 (level 3 breaks the build).
		export CFLAGS="${CFLAGS:-}"; CFLAGS="${CFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
		export CXXFLAGS="${CXXFLAGS:-}"; CXXFLAGS="${CXXFLAGS/_FORTIFY_SOURCE=3/_FORTIFY_SOURCE=2}"
		. /usr/share/GNUstep/Makefiles/GNUstep.sh
		./configure --prefix=/usr --sysconfdir=/etc/GNUstep
		sed -i 's|.*gnutls_transport_set_lowat.*||' Source/GSSocketStream.m
		# One job, as Arch Linux (the build is not parallel-safe).
		make
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		. /usr/share/GNUstep/Makefiles/GNUstep.sh
		make DESTDIR="$ROOT" install
	]],
		{ SRC = src }
	)
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.LIB")
	zdoc(src .. "/NEWS")
	zdoc(src .. "/README.md")
end

function test()
	-- Upstream's suite needs a GNUstep user environment; a Foundation
	-- program built against the staged library instead: strings, a
	-- mutable array, a property list round trip and a date.
	sh.run([[
		cat > gsb-test.m <<'M'
#import <Foundation/Foundation.h>
int main(void)
{
	NSAutoreleasePool *pool = [NSAutoreleasePool new];
	NSString *s = [NSString stringWithFormat: @"%@-%d", @"zoi", 42];
	if (![s isEqualToString: @"zoi-42"]) return 2;
	NSMutableArray *a = [NSMutableArray arrayWithObjects: @"b", @"a", nil];
	[a sortUsingSelector: @selector(compare:)];
	if (![[a objectAtIndex: 0] isEqual: @"a"]) return 3;
	NSDictionary *d = [NSDictionary dictionaryWithObject: a forKey: @"k"];
	NSData *pl = [NSPropertyListSerialization dataFromPropertyList: d
		format: NSPropertyListXMLFormat_v1_0 errorDescription: NULL];
	NSDictionary *back = [NSPropertyListSerialization propertyListFromData: pl
		mutabilityOption: NSPropertyListImmutable format: NULL errorDescription: NULL];
	if (![back isEqual: d]) return 4;
	if ([[NSDate date] timeIntervalSince1970] < 1.0e9) return 5;
	[pool release];
	return 0;
}
M
		gcc -x objective-c gsb-test.m -o gsb-test \
			-DGNUSTEP -DGNUSTEP_BASE_LIBRARY=1 -DGNU_RUNTIME=1 \
			-fgnu-runtime -fexceptions -fobjc-exceptions -fconstant-string-class=NSConstantString \
			-I"$ROOT/usr/include" -L"$ROOT/usr/lib" -lgnustep-base -lobjc
		HOME="$PWD" LD_LIBRARY_PATH="$ROOT/usr/lib" ./gsb-test
		readelf -d "$ROOT"/usr/lib/libgnustep-base.so.* | grep -q 'libgnutls'
		readelf -d "$ROOT"/usr/lib/libgnustep-base.so.* | grep -q 'libicu'
		test -x "$ROOT/usr/bin/defaults"
	]])
	return true
end
