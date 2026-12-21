local version = ZOI.VERSION or "3"
local sh = REQUIRE("sh")

-- As Arch Linux's default-cursors (its own package, no upstream source): the
-- "default" cursor theme, which X11 and Wayland clients use when nothing
-- else is configured, inheriting Adwaita's cursors (from GNOME's
-- adwaita-icon-theme). KDE Plasma sets its Breeze cursors itself. Without an
-- Adwaita cursor theme installed, clients fall back to their built-in
-- cursors.

metadata({
	name = "default-cursors",
	repo = "main",
	version = version,
	revision = "1",
	description = "Default cursor theme, inheriting Adwaita's cursors",
	website = "https://gitlab.archlinux.org/archlinux/packaging/packages/default-cursors",
	license = "CC0-1.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Arch Linux",
		website = "https://archlinux.org/",
	},
	backup = { "${usrroot}/usr/share/icons/default/index.theme" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "cursor", "theme", "x11", "wayland" },
	sources = {
		{
			path = "files/index.theme",
		},
	},
})

function package()
	sh.run([[install -Dm644 "$PKGLUADIR/files/index.theme" "$ROOT/usr/share/icons/default/index.theme"]])
end

function test()
	-- The staged theme is a valid icon theme that inherits Adwaita.
	sh.run([[
		f="$ROOT/usr/share/icons/default/index.theme"
		head -1 "$f" | grep -qxF '[Icon Theme]'
		grep -qxF 'Inherits=Adwaita' "$f"
	]])
	return true
end
