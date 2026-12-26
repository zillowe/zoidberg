local version = ZOI.VERSION or "1.1.22"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball (SourceForge), as Arch Linux downloads it; the
-- hash matches Alpine Linux's APKBUILD and Fedora's sources file (sha512),
-- published for 1.1.22 (Arch Linux has 1.1.23), and the tarball is checked
-- against its signature with the key Arch Linux lists.
local sha512 =
	"97094b29073681da0c714b6c4aea2e5f35253a8d06229e60c0af46727413470e9da6be422d873449fc4dec6f9b8efce6d3edc657b9251182cc0a709859e99baa"
-- Marcus Meißner, who signs the releases (listed by Arch Linux).
local signing_keys = { "7C4AFD61D8AAE7570796A5172209D6902F969C95" }

-- The Media Transfer Protocol library (phones and media players: gvfs-mtp,
-- KDE's kio-extras), as Arch Linux builds it: libgcrypt for the encrypted
-- transfers, udev rules and hwdb in /usr/lib/udev, the example tools
-- (mtp-detect, mtp-files and others) and the doxygen API reference with its
-- manual pages. Split into:
--   main: libmtp.so.9, the tools, udev rules, hwdb and mtp-probe
--   dev:  its headers, libmtp.so, pkg-config file and API manual pages
--   docs: the HTML API reference

metadata({
	name = "libmtp",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Library implementation of the Media Transfer Protocol",
	website = "https://libmtp.sourceforge.net/",
	git = "https://github.com/libmtp/libmtp",
	license = "LGPL-2.1-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Linus Walleij, Marcus Meißner and the libmtp contributors",
		website = "https://libmtp.sourceforge.net/",
	},
	sub_packages = { "main", "dev", "docs" },
	main_subs = { "main" },
	sub_bins = {
		main = { "mtp-detect", "mtp-files", "mtp-folders", "mtp-getfile", "mtp-sendfile", "mtp-tracks" },
		dev = {},
		docs = {},
	},
	sub_provides = {
		main = { "libmtp.so" },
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
			libs = { "libmtp.so.9" },
			hints = { dnf = "libmtp", pacman = "libmtp", apt = "libmtp9t64" },
		},
	},
	tags = { "c", "library", "mtp", "usb", "media" },
	sources = {
		{
			-- SourceForge often sends CI another file.
			url = {
				"https://downloads.sourceforge.net/libmtp/libmtp-" .. version .. ".tar.gz",
				"https://src.fedoraproject.org/repo/pkgs/rpms/libmtp/libmtp-" .. version .. ".tar.gz/sha512/"
					.. sha512
					.. "/libmtp-"
					.. version
					.. ".tar.gz",
			},
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- The API reference.
					"zoi:@core/doxygen",
					"zoi:@core/gcc",
					"zoi:@core/libgcrypt",
					"zoi:@core/libusb",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libgcrypt",
					"zoi:@core/libusb",
					"zoi:@core/systemd",
				},
			},
			dev = {
				required = {
					"zoi:@core/libusb",
					"zoi:@main/libmtp",
				},
			},
			docs = {},
		},
	},
})

local src = "libmtp-" .. version
local dev_files = { "usr/include", "usr/lib/libmtp.so", "usr/lib/pkgconfig", "usr/share/man/man3" }
local docs_files = { "usr/share/doc" }

function build()
	once.run("built", function()
		autotools.configure(src, { "--disable-static", "--with-udev=/usr/lib/udev" })
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	autotools.install(src)
	sh.run([[find "$ROOT" -name '*.la' -delete]])
	-- As Arch Linux: the API manual pages doxygen made.
	sh.run([[install -Dm644 "$SRC"/doc/man/man3/*.3 -t "$ROOT/usr/share/man/man3/"]], { SRC = src })
	if sub == "main" then
		files.remove(dev_files)
		files.remove(docs_files)
	elseif sub == "dev" then
		files.keep(dev_files)
	elseif sub == "docs" then
		files.keep(docs_files)
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- Upstream's tests (as Arch Linux runs them), then the staged files.
		main = [[
			make -C "$SRC" -k check
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			test -e "$ROOT/usr/lib/libmtp.so.9"
			test -x "$ROOT/usr/bin/mtp-detect"
			test -x "$ROOT/usr/lib/udev/mtp-probe"
			test -f "$ROOT/usr/lib/udev/rules.d/69-libmtp.rules"
			ls "$ROOT"/usr/lib/udev/hwdb.d/*libmtp* >/dev/null
		]],
		dev = [[
			pkg-config --exists --print-errors --with-path="$ROOT/usr/lib/pkgconfig" libmtp
			ls "$ROOT"/usr/share/man/man3/*.3 >/dev/null
		]],
		docs = [[ls -d "$ROOT"/usr/share/doc/libmtp* >/dev/null]],
	}
	sh.run(checks[sub], { SRC = src, VER = version })
	return true
end
