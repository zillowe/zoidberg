local version = ZOI.VERSION or "13.68"
local perl = REQUIRE("perl")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge mirror of exiftool.org's
-- production release); the hash matches Alpine Linux's
-- perl-image-exiftool APKBUILD (sha512). Arch Linux builds the git tag;
-- upstream signs nothing.
local sha512 =
	"9e2fa73a2e6e3da8ee42a4f603d95e7b7f3322ed7f3871360c93b0edee5d7a93d678ef48615a50b6ee3eb2a2e1ce0e4f54dc62e53147317a734091a4766cf9ae"

-- ExifTool, the Image::ExifTool Perl library and the exiftool command that
-- read and write EXIF, IPTC, XMP and other metadata in images, audio,
-- video and documents, as Arch Linux's perl-image-exiftool builds it: into
-- Perl's vendor directories, with upstream's tests, the manual pages, and
-- the format, configuration and argument example files in
-- /usr/share/perl-image-exiftool. Arch Linux's optional Archive::Zip (ZIP
-- and EPUB files) and IO::Compress::Brotli are not packaged.
-- extra/superfile's metadata plugin runs it.

metadata({
	name = "exiftool",
	repo = "main",
	version = version,
	revision = "1",
	description = "Read and write meta information in image, audio, video and document files",
	website = "https://exiftool.org/",
	git = "https://github.com/exiftool/exiftool",
	license = "Artistic-1.0-Perl OR GPL-1.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Phil Harvey",
		website = "https://exiftool.org/",
	},
	bins = { "exiftool" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "exiftool" },
		hints = { dnf = "perl-Image-ExifTool", pacman = "perl-image-exiftool", apt = "libimage-exiftool-perl" },
	},
	tags = { "perl", "cli", "metadata", "exif", "image" },
	sources = {
		{
			url = "https://downloads.sourceforge.net/project/exiftool/Image-ExifTool-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/make",
					"zoi:@core/perl",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/perl",
		},
	},
})

local src = "Image-ExifTool-" .. version

function build()
	perl.build(src)
end

function package()
	perl.install(src)
	-- Arch Linux's extra files.
	sh.run(
		[[
		d="$ROOT/usr/share/perl-image-exiftool"
		install -d "$d"
		cp -r "$SRC/fmt_files" "$SRC/config_files" "$SRC/arg_files" "$d/"
	]],
		{ SRC = src }
	)
	-- The licence terms are in the README (no separate file).
	zdoc(src .. "/README")
end

function test()
	-- Upstream's tests (Arch Linux's check()), then the staged exiftool
	-- writes and reads back a comment in a generated JPEG.
	sh.run(
		[=[
		make -C "$SRC" test
		vendorlib="$(perl -MConfig -e 'print $Config{vendorlib}')"
		export PERL5LIB="$ROOT$vendorlib"
		# Perl's vendor directory for programs.
		e="$(find "$ROOT/usr/bin" -name exiftool)"
		test "$("$e" -ver)" = "$VER"
		cp "$SRC/t/images/ExifTool.jpg" et-test.jpg
		"$e" -q -overwrite_original -Comment='zoi 42' et-test.jpg
		test "$("$e" -s3 -Comment et-test.jpg)" = 'zoi 42'
		rm -f et-test.jpg
		ls "$ROOT"/usr/share/man/man1/exiftool.1* >/dev/null
		test -d "$ROOT/usr/share/perl-image-exiftool/config_files"
	]=],
		{ SRC = src, VER = version }
	)
	return true
end
