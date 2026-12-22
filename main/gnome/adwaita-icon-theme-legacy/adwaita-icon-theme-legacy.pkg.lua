local version = ZOI.VERSION or "46.2"
local files = REQUIRE("files")
local meson = REQUIRE("meson")
local sh = REQUIRE("sh")
-- GNOME's release tarball; the hash matches Fedora's sources file (sha512),
-- and its sha256 GNOME's own checksum file. GNOME publishes no signature
-- for it (Arch Linux builds the git tag, unsigned).
local sha512 =
	"01e4711e353d44914ed69a5d815046260c360f6da5586e419f54b33e9661abbb90bc8b675a505107e713d5b872d0d464491589498f40bad00f03183ddd81e791"
local major = version:match("^(%d+)")

-- The full-colour fallback icons (AdwaitaLegacy) that Adwaita inherits, for
-- applications that still look up the old icon names, built as Arch
-- Linux's adwaita-icon-theme-legacy. Upstream's installed licence copies
-- are dropped (zlicense ships them; Arch's patch only renames their
-- directory). Arch's cherry-picked icons for GNOME Flashback are not added:
-- the commit adds binary images a patch file cannot carry, and Flashback is
-- not packaged.

-- First build: while true, the build goes without
-- @main/gnome/gtk4:update-icon-cache (meson.build requires the tool only
-- for an install script skipped under DESTDIR, so a native file names
-- `false` for it; test() does not index the theme with it). GTK 4 needs
-- this theme through @main/gnome/adwaita-icon-theme, a cycle among
-- packages never published before.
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
	name = "adwaita-icon-theme-legacy",
	repo = "main/gnome",
	version = version,
	revision = "1",
	description = "GNOME fallback icons for legacy applications",
	website = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme-legacy",
	git = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme-legacy",
	license = "CC-BY-SA-3.0 OR LGPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The GNOME Design Team",
		website = "https://gitlab.gnome.org/GNOME/adwaita-icon-theme-legacy",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		files = { "/usr/share/icons/AdwaitaLegacy/index.theme" },
		hints = { dnf = "adwaita-icon-theme-legacy", pacman = "adwaita-icon-theme-legacy" },
	},
	tags = { "data", "icons", "theme", "gnome" },
	sources = {
		{
			url = {
				"https://download.gnome.org/sources/adwaita-icon-theme-legacy/"
					.. major
					.. "/adwaita-icon-theme-legacy-"
					.. version
					.. ".tar.xz",
				"https://ftp.gnome.org/pub/GNOME/sources/adwaita-icon-theme-legacy/"
					.. major
					.. "/adwaita-icon-theme-legacy-"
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
					-- meson.build requires the icon cache tool.
					full_build_only("zoi:@main/gnome/gtk4:update-icon-cache"),
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/hicolor-icon-theme",
		},
	},
})

local src = "adwaita-icon-theme-legacy-" .. version

function build()
	if first_build then
		-- The icon cache tool meson.build requires; its install script is
		-- skipped under DESTDIR, so it never runs.
		sh.run([[
			printf "[binaries]\ngtk4-update-icon-cache = '%s'\n" \
				"$(command -v false)" > first-build.ini
		]])
	end
	meson.setup(src, "build", first_build and { "--native-file=first-build.ini" } or nil)
	meson.compile("build")
end

function package()
	meson.install("build")
	files.remove({ "usr/share/licenses" })
	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING_CCBYSA3")
	zlicense(src .. "/COPYING_LGPL")
end

function test()
	-- The staged theme: its index lists directories that are installed, it
	-- inherits hicolor, and gtk-update-icon-cache indexes it.
	sh.run([[
		t="$ROOT/usr/share/icons/AdwaitaLegacy"
		head -1 "$t/index.theme" | grep -qxF '[Icon Theme]'
		grep -qxF 'Inherits=hicolor' "$t/index.theme"
		dirs="$(sed -n 's/^Directories=//p' "$t/index.theme" | tr ',' ' ')"
		test -n "$dirs"
		n=0
		for d in $dirs; do if [ -d "$t/$d" ]; then n=$((n + 1)); fi; done
		test "$n" -ge 5
		test "$(find "$t" -name '*.png' | wc -l)" -gt 100
		if [ "$FIRST_BUILD" = 0 ]; then
			cp -r "$t" theme-copy
			gtk-update-icon-cache -q -f -t theme-copy
			test -s theme-copy/icon-theme.cache
		fi
		pkg-config --with-path="$ROOT/usr/share/pkgconfig" --modversion adwaita-icon-theme-legacy | grep -qxF "$VER"
	]], {
		VER = version,
		FIRST_BUILD = first_build and "1" or "0",
	})
	return true
end
