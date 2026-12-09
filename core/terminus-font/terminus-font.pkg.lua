local version = ZOI.VERSION or "4.49.1"
-- The release tarball. Upstream does not sign it; the hash matches
-- Gentoo's Manifest (media-fonts/terminus-font).
local sha512 = "2e3a99960c459a453b5879bebbebeb653f0a22060177bf75c67bbeb7d32cfe1acce9e74a88fdc42e299b6dc402e0708552487abd26e80e985c7d6059b0d445a8"
-- Releases live in a directory named after the major.minor version.
local series = version:match("^(%d+%.%d+)")

metadata({
	name = "terminus-font",
	repo = "core",
	version = version,
	revision = "1",
	description = "Monospace bitmap font (console fonts)",
	website = "https://terminus-font.sourceforge.net/",
	-- The fonts are OFL-1.1; the GPL-2.0 conversion scripts in bin/ are
	-- only run at build time and not installed.
	license = "OFL-1.1",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Dimitar Zhekov",
		website = "https://terminus-font.sourceforge.net/",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/kbd/consolefonts/ter-v16n.psf.gz" },
		hints = { dnf = "terminus-fonts-console", pacman = "terminus-font" },
	},
	tags = { "font", "console", "bitmap" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gzip",
					"zoi:@core/make",
					"zoi:@core/python",
				},
			},
		},
	},
	runtime = {
		optional = {
			"zoi:@core/kbd:to load the fonts with setfont",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = { VER = version, SERIES = series, SHA512 = sha512 },
}

function prepare()
	cmd(
		[[
		fetch() {
			for base in \
				"https://downloads.sourceforge.net/project/terminus-font/terminus-font-$SERIES" \
				"https://sourceforge.net/projects/terminus-font/files/terminus-font-$SERIES"; do
				curl -sSfL --retry 3 --retry-all-errors "$base/$1" -o "$1" && return 0
			done
			return 1
		}
		fetch "terminus-font-$VER.tar.gz"
		echo "$SHA512  terminus-font-$VER.tar.gz" | sha512sum -c -
		tar -xf "terminus-font-$VER.tar.gz"
		# Compressed fonts without gzip's file name and time stamp, so the
		# package builds reproducibly.
		sed -i 's/gzip -c /gzip -n -c /' "terminus-font-$VER/Makefile"
	]],
		opts
	)
end

function build()
	-- Only the console (PSF) fonts, installed where kbd's setfont looks, as
	-- Arch Linux does. The X11, OpenType bitmap and GRUB fonts Arch also
	-- builds are left out: Parlex uses them nowhere yet, and they need
	-- bdftopcf and grub-mkfont.
	cmd(
		[[
		cd "terminus-font-$VER"
		./configure \
			--prefix=/usr \
			--psfdir=/usr/share/kbd/consolefonts
		make psf
	]],
		opts
	)
end

function package()
	cmd([[make -C "terminus-font-$VER" DESTDIR="$ROOT" install-psf]], opts)

	local src = "terminus-font-" .. version
	zlicense(src .. "/OFL.TXT")
	zdoc(src .. "/README")
end

function test()
	-- Every font is a valid gzip stream holding a PSF font (bdftopsf writes
	-- PSF1, magic 36 04, where the glyphs fit and PSF2, magic 72 b5 4a 86,
	-- otherwise), among them the ones a HiDPI console uses.
	cmd(
		[[
		dir="$ROOT/usr/share/kbd/consolefonts"
		test -s "$dir/ter-v16n.psf.gz"
		test -s "$dir/ter-v32b.psf.gz"
		for f in "$dir"/ter-*.psf.gz; do
			magic="$(gzip -dc "$f" | head -c 4 | od -An -tx1 | tr -d ' \n')"
			case "$magic" in
			3604*|72b54a86) ;;
			*) echo "not a PSF font: $f" >&2; exit 1 ;;
			esac
		done
	]],
		opts
	)
	return true
end
