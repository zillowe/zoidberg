local version = ZOI.VERSION or "51.0"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"a72a1c875df6d684575f5561bd56c2c09aad7bd19b5fae5fadb6425280d05b9f4d0b2a26c661afcb8df7162925945cd43554237bd88ab41c89afaf2586d76e87"
local major = version:match("^(%d+)")

-- GNOME's icon theme (Adwaita) and cursor theme, the default of GTK 3 and
-- GTK 4, built and split as Arch Linux's adwaita-icon-theme pkgbase:
--   main:    the Adwaita icon theme (symbolic and scalable icons) and its
--            data-only pkg-config file
--   cursors: the Adwaita cursors with their X11 alias names, deduplicated
--            with hard links (Arch's adwaita-cursors); @main/default-cursors
--            inherits them
-- Upstream's installed licence copies are dropped (zlicense ships them).
-- The icon cache is not part of the package: Zoi's update-icon-cache hook
-- builds it on the installed system.

-- First build: while true, the build goes without
-- @main/gnome/gtk4:update-icon-cache (meson.build requires the tool only
-- for an install script skipped under DESTDIR, so a native file names
-- `false` for it; test() does not index the theme with it). GTK 4 needs
-- this theme, a cycle among packages never published before.
-- The dependencies only the full build has are wrapped in
-- full_build_only(...), last in their lists. Set false after the first
-- publish (history rewrite second pass).
local first_build = false

-- Its arguments, or nothing while first_build is true.
local function full_build_only(...)
	if first_build then
		return
	end
	return ...
end

metadata({
	name = "adwaita-icon-theme",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "GNOME standard icons",
	website = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme",
	git = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme",
	license = "CC-BY-SA-3.0 OR LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Design Team",
		website = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme",
	},
	sub_packages = { "main", "cursors" },
	main_subs = { "main" },
	sub_bins = {
		main = {},
		cursors = {},
	},
	sub_provides = {
		main = {},
		cursors = {},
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
			files = { "/usr/share/icons/Adwaita/index.theme" },
			hints = { dnf = "adwaita-icon-theme", pacman = "adwaita-icon-theme", apt = "adwaita-icon-theme" },
		},
		cursors = {
			files = { "/usr/share/icons/Adwaita/cursors/default" },
			hints = { dnf = "adwaita-cursor-theme", pacman = "adwaita-cursors", apt = "adwaita-icon-theme" },
		},
	},
	tags = { "data", "icons", "cursor", "theme", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/adwaita-icon-theme/"
					.. major
					.. "/adwaita-icon-theme-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/adwaita-icon-theme/"
					.. major
					.. "/adwaita-icon-theme-"
					.. version
					.. ".tar.xz",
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
					"zoi:@core/meson",
					"zoi:@core/ninja",
					"zoi:@core/pkgconf",
					"zoi:@core/python",
					-- hardlink, for the cursors.
					"zoi:@core/util-linux",
					-- meson.build requires the icon cache tool.
					full_build_only("zoi:@main/gnome/gtk4:update-icon-cache"),
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/hicolor-icon-theme",
					"zoi:@main/gnome/adwaita-icon-theme-legacy",
					"zoi:@main/gnome/adwaita-icon-theme:cursors",
				},
			},
			cursors = {},
		},
	},
})

local src = "adwaita-icon-theme-" .. version
local cursor_files = { "usr/share/icons/Adwaita/cursors" }

function build()
	once.run("built", function()
		if first_build then
			-- The icon cache tool meson.build requires; its install
			-- script is skipped under DESTDIR, so it never runs.
			sh.run([[
				printf "[binaries]\ngtk4-update-icon-cache = '%s'\n" \
					"$(command -v false)" > first-build.ini
			]])
		end
		meson.setup(src, "build", first_build and { "--native-file=first-build.ini" } or nil)
		meson.compile("build")
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[meson install -C build --no-rebuild --destdir "$ROOT"]])
	-- Covered by zlicense, as Arch Linux drops them.
	files.remove({ "usr/share/licenses" })
	if sub == "main" then
		files.remove(cursor_files)
	elseif sub == "cursors" then
		files.keep(cursor_files)
		-- As Arch Linux: deduplicate the cursors.
		sh.run([[hardlink -c "$ROOT/usr"]])
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING_CCBYSA3")
	zlicense(src .. "/COPYING_LGPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged theme: its index lists directories that are installed, common
		-- icons are there, the folder-open link resolves, and
		-- gtk-update-icon-cache indexes it.
		main = [[
			t="$ROOT/usr/share/icons/Adwaita"
			head -1 "$t/index.theme" | grep -qxF '[Icon Theme]'
			grep -q '^Inherits=AdwaitaLegacy' "$t/index.theme"
			dirs="$(sed -n 's/^Directories=//p' "$t/index.theme" | tr ',' ' ')"
			test -n "$dirs"
			n=0
			for d in $dirs; do if [ -d "$t/$d" ]; then n=$((n + 1)); fi; done
			test "$n" -ge 5
			test -f "$t/scalable/places/folder.svg"
			test -f "$t/symbolic/actions/edit-copy-symbolic.svg"
			test -e "$t/scalable/status/folder-open.svg"
			test ! -e "$t/cursors"
			if [ "$FIRST_BUILD" = 0 ]; then
				cp -r "$t" theme-copy
				gtk-update-icon-cache -q -f -t theme-copy
				test -s theme-copy/icon-theme.cache
			fi
			pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion adwaita-icon-theme | grep -qxF "$VER"
		]],
		-- The cursors and their X11 aliases.
		cursors = [[
			c="$ROOT/usr/share/icons/Adwaita/cursors"
			for n in default pointer text wait left_ptr hand2 xterm watch; do test -e "$c/$n"; done
			test "$(readlink "$c/left_ptr")" = default
			test ! -e "$ROOT/usr/share/icons/Adwaita/index.theme"
		]],
	}
	sh.run(checks[sub], {
		VER = version,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end
