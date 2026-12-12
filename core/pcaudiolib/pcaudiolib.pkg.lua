local version = ZOI.VERSION or "1.3"
-- The release tarball upstream attaches to its GitHub release (it ships
-- configure; Arch Linux builds GitHub's archive of the tag instead).
-- Upstream does not sign its releases, so it is pinned by hash only,
-- computed from the download.
local sha512 =
	"ed5e5bbb8fab89195d647260610d92d823dd3ac171b9d86159772674ffea973e46136e4d991a18cac393c9a8c0fa848f69cb61087e315a12a15435003a983fb2"

metadata({
	name = "pcaudiolib",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Portable C Audio Library",
	website = "https://github.com/espeak-ng/pcaudiolib",
	git = "https://github.com/espeak-ng/pcaudiolib",
	license = "GPL-3.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Reece H. Dunn and the eSpeak NG contributors",
		website = "https://github.com/espeak-ng/pcaudiolib",
	},
	provides = { "libpcaudio.so" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		libs = { "libpcaudio.so.0" },
		hints = { dnf = "pcaudiolib", pacman = "pcaudiolib" },
	},
	tags = { "c", "library", "audio", "alsa", "accessibility" },
	sources = {
		{
			url = "https://github.com/espeak-ng/pcaudiolib/releases/download/"
				.. version
				.. "/pcaudiolib-"
				.. version
				.. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa-lib",
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/alsa-lib",
			"zoi:@core/glibc",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = { check = true, env = { VER = version } }

function build()
	-- As Arch Linux, but with the ALSA (and OSS, which needs no library)
	-- output only: Zoidberg packages neither PulseAudio nor PipeWire.
	-- PipeWire's and PulseAudio's ALSA plugins still reach a sound server
	-- through the ALSA output.
	cmd(
		[[
		cd "pcaudiolib-$VER"
		./configure \
			--prefix=/usr \
			--disable-static \
			--with-alsa \
			--with-oss \
			--without-pulseaudio \
			--without-qsa \
			--without-coreaudio
		make -j"$(nproc)"
	]],
		opts
	)
end

function package()
	cmd([[make -C "pcaudiolib-$VER" DESTDIR="$ROOT" install]], opts)

	local src = "pcaudiolib-" .. version
	zdoc(src .. "/README.md")
	zdoc(src .. "/ChangeLog.md")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream has no test suite: check that the library was built with
	-- the ALSA output (it links libasound).
	cmd(
		[[
		test -e "$ROOT/usr/lib/libpcaudio.so.0"
		test -f "$ROOT/usr/include/pcaudiolib/audio.h"
		grep -q "libasound\.so\.2" "$ROOT"/usr/lib/libpcaudio.so.0.*
	]],
		opts
	)
	return true
end
