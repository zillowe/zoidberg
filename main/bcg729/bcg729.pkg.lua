local version = ZOI.VERSION or "1.1.2"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- GitHub's archive of the 1.1.2 tag, pinned by hash; it matches Arch
-- Linux's PKGBUILD, Fedora's sources and Alpine Linux's APKBUILD (sha512).
local sha512 =
	"54befb0795176cbb7a37aa222491634b67e79268beaecc4713a3020d64773682ff78ec9c5d8c223c05ef939a38b64c85df9a79708f5f2647643ce4329abc29a8"

-- bcg729, a decoder and encoder of the G.729 speech codec, as Arch Linux
-- builds it. Wireshark plays recorded phone calls with it.

metadata({
	name = "bcg729",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Encoder and decoder of the ITU G.729 Annex A/B speech codec",
	website = "https://linphone.org/",
	git = "https://github.com/BelledonneCommunications/bcg729",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Belledonne Communications SARL",
		website = "https://linphone.org/",
	},
	bins = {},
	provides = { "libbcg729.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		libs = { "libbcg729.so.0" },
		hints = { dnf = "bcg729", pacman = "bcg729", apt = "libbcg729-0" },
	},
	tags = { "c", "library", "audio", "codec" },
	sources = {
		{
			url = "https://github.com/BelledonneCommunications/bcg729/archive/" .. version .. ".tar.gz",
			name = "bcg729-" .. version .. ".tar.gz",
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
	test = {
		required = {
			"zoi:@core/gcc",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
		},
	},
})

local src = "bcg729-" .. version

function build()
	cmake.configure(src, "build", {
		"-Wno-dev",
		"-DBUILD_SHARED_LIBS=ON",
		"-DENABLE_STRICT=OFF",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/LICENSE.txt")
end

function test()
	-- Upstream's tests need recordings that are not in the archive: a
	-- frame of silence goes through the staged encoder and decoder.
	sh.run([[
		readelf -d "$ROOT/usr/lib/libbcg729.so" | grep -qF 'soname: [libbcg729.so.0]'
		cat > bcg729-test.c <<'EOT'
#include <stdint.h>
#include <stdlib.h>
#include <bcg729/encoder.h>
#include <bcg729/decoder.h>

int main(void) {
	int16_t in[80] = {0}, out[80];
	uint8_t bits[10], length = 0;
	bcg729EncoderChannelContextStruct *e = initBcg729EncoderChannel(0);
	bcg729DecoderChannelContextStruct *d = initBcg729DecoderChannel();
	bcg729Encoder(e, in, bits, &length);
	if (length != 10)
		return 1;
	bcg729Decoder(d, bits, length, 0, 0, 0, out);
	for (int i = 0; i < 80; i++)
		if (abs(out[i]) > 100)
			return 2;
	closeBcg729EncoderChannel(e);
	closeBcg729DecoderChannel(d);
	return 0;
}
EOT
		gcc -I"$ROOT/usr/include" -o bcg729-test bcg729-test.c -L"$ROOT/usr/lib" -lbcg729
		LD_LIBRARY_PATH="$ROOT/usr/lib" ./bcg729-test
	]])
	return true
end
