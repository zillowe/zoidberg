local version = ZOI.VERSION or "1.10.8"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archives of XADMaster's v1.10.8 tag and of universal-detector's
-- 1.1 tag (its charset detector, a sibling directory of the build), as
-- Arch Linux builds them; the hashes match Fedora's sources file and
-- Gentoo's Manifest (sha512). Upstream signs nothing.
local sha512 =
	"34c6c47806877763e022720ac3f6097c9c369481f2bb4a1c1c22e65e2c6250835c73bc3f73e71764810acec8950b05ae9f2dc29348ff192ef22968776fc7efe4"
local detector_version = "1.1"
local detector_sha512 =
	"e514670b3d37b2472ed3e9cb0fdc3298a8479772264b7573411f104be554222bec2e01f73e1f35db95620fe785bee2dcf9ddc9c2b1f4ff6b522fa64d14d020f5"

-- The Unarchiver's command-line tools, unar and lsar, built from MacPaw's
-- XADMaster on GNUstep Base (@main/gnustep-base) as Arch Linux builds
-- them: RAR (including RAR5), 7-Zip, StuffIt, LZH, ARJ, CAB, ISO, WavPack
-- and dozens of older formats, filename encodings guessed with
-- universal-detector and ICU, with Arch's patch (patches/) that uses
-- GNUstep's exception macros instead of native Objective-C exceptions,
-- and the manual pages and bash completions. Ark (@main/kde/ark) uses
-- unar and lsar for RAR archives when unrar (non-free, @extra/unrar) is
-- not installed.

metadata({
	name = "unarchiver",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "unar and lsar: Objective-C tools for uncompressing archive files",
	website = "https://theunarchiver.com/command-line",
	git = "https://github.com/MacPaw/XADMaster",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dag Ågren and MacPaw",
		website = "https://github.com/MacPaw/XADMaster",
	},
	bins = { "unar", "lsar" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "unar", "lsar" },
		hints = { dnf = "unar", pacman = "unarchiver", apt = "unar" },
	},
	tags = { "objective-c", "cli", "archive", "compression" },
	sources = {
		{
			url = "https://github.com/MacPaw/XADMaster/archive/v" .. version .. ".tar.gz",
			name = "XADMaster-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
		{
			url = "https://github.com/MacPaw/universal-detector/archive/" .. detector_version .. ".tar.gz",
			name = "universal-detector-" .. detector_version .. ".tar.gz",
			sha512 = detector_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bzip2",
					"zoi:@core/gcc",
					"zoi:@core/gcc:gcc-objc",
					"zoi:@core/gcc:libobjc",
					"zoi:@core/icu",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/patch",
					"zoi:@core/pkgconf",
					"zoi:@core/tar",
					"zoi:@core/zlib",
					"zoi:@main/gnustep-base",
					"zoi:@main/gnustep-make",
					"zoi:@main/wavpack:dev",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/bzip2",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libobjc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/icu",
			"zoi:@core/openssl",
			"zoi:@core/zlib",
			"zoi:@main/gnustep-base",
			"zoi:@main/wavpack",
		},
	},
	test = {
		required = {
			-- the zip archive of the test
			"zoi:@core/python",
		},
	},
})

local src = "XADMaster-" .. version

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			ln -sfn "universal-detector-$DVER" UniversalDetector
			patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/native_obj_exceptions.patch"
		]],
			{ SRC = src, DVER = detector_version }
		)
	end)
end

function build()
	sh.run(
		[[
		cd "$SRC"
		# As Arch Linux: GCC 14 made int conversions errors.
		export CFLAGS="${CFLAGS:-} -Wno-int-conversion"
		. /usr/share/GNUstep/Makefiles/GNUstep.sh
		make -f Makefile.linux -j"$(nproc)"
	]],
		{ SRC = src }
	)
end

function package()
	sh.run(
		[[
		cd "$SRC"
		install -Dm755 unar lsar -t "$ROOT/usr/bin/"
		install -Dm644 Extra/lsar.1 Extra/unar.1 -t "$ROOT/usr/share/man/man1/"
		install -Dm644 Extra/unar.bash_completion "$ROOT/usr/share/bash-completion/completions/unar"
		install -Dm644 Extra/lsar.bash_completion "$ROOT/usr/share/bash-completion/completions/lsar"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- Upstream has no tests: archives made here (tar.gz, tar.bz2, zip)
	-- are listed by the staged lsar and extracted by unar, contents
	-- intact.
	sh.run([[
		B="$ROOT/usr/bin"
		w="$(mktemp -d "$PWD/unar-test.XXXXXX")"
		cd "$w"
		mkdir src && printf 'Zoi archive test\n' > src/hello.txt
		tar czf t.tar.gz src
		tar cjf t.tar.bz2 src
		python3 -c 'import zipfile; z = zipfile.ZipFile("t.zip", "w", zipfile.ZIP_DEFLATED); z.write("src/hello.txt"); z.close()'
		for a in t.tar.gz t.tar.bz2 t.zip; do
			HOME="$w" "$B/lsar" "$a" | grep -q 'hello.txt'
			rm -rf out && mkdir out
			HOME="$w" "$B/unar" -q -o out -D "$a"
			test "$(cat out/src/hello.txt 2>/dev/null || cat out/hello.txt)" = 'Zoi archive test'
		done
		cd - >/dev/null
		rm -rf "$w"
	]])
	return true
end
