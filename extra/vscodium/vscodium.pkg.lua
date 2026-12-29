local version = ZOI.VERSION or "1.143.17232"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): VSCodium is built
-- by scripts that clone Microsoft's repository, patch it and install its npm
-- packages, on top of Electron, which Zoidberg does not build. Move it to a
-- source build once Zoidberg builds Electron.
--
-- Upstream's tarball for the release. Its sha256 is the one upstream
-- publishes next to it, equal to GitHub's release metadata and the AUR's
-- vscodium-bin. Upstream signs nothing and publishes no sha512.
local sha256 = "ca1895aa040bd91a09c709d79eac7862d8c1aa0237fdc25b503deeb8bcd87efd"
-- The icon from the release's tag, which the tarball has only as a PNG; the
-- sha256 is the AUR's.
local icon_sha256 = "e622e6bdb70b0cfec57ad9df8717ea023b87e5e215003119b5a1a4d059fcd347"

-- Installed as the AUR's vscodium-bin: a /usr/bin/codium launcher
-- (files/codium.sh) that adds the flags in codium-flags.conf, a desktop file
-- and one for vscodium:// links, and the shell completions; in
-- /usr/lib/vscodium instead of /opt. The address VSCodium looks for updates
-- at is removed from product.json, as Zoi updates it. chrome-sandbox is
-- setuid root for systems without unprivileged user namespaces; with them,
-- Chromium sandboxes itself without it.

metadata({
	name = "vscodium",
	repo = "extra",
	version = version,
	revision = "1",
	-- Upstream's binaries, as they are.
	debug = { strip = false },
	description = "Code editor: VS Code without Microsoft's branding, telemetry and licensing",
	title = "VSCodium",
	long_description = [[
VSCodium is an editor for source code. It is built from the source of Microsoft's Visual Studio Code, without Microsoft's branding, telemetry and license.

- Completes, searches and changes code in many languages, more of them through extensions
- Runs and debugs programs
- Works with Git repositories
- Has a terminal built in

Extensions come from the Open VSX registry. Some of Microsoft's own extensions are licensed for Visual Studio Code only.
]],
	screenshots = {
		{ url = "https://raw.githubusercontent.com/VSCodium/vscodium.github.io/bddcfae719ea5a3edcba6d9225f3b42cee76f6a4/img/vscodium.png", caption = "Editing a C file" },
	},
	categories = { "develop" },
	website = "https://vscodium.com/",
	git = "https://github.com/VSCodium/vscodium",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The VSCodium contributors",
		website = "https://vscodium.com/",
	},
	bins = { "codium" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	-- Electron's own copies of FFmpeg, ANGLE, SwiftShader and the Vulkan
	-- loader, and the native modules: other packages must not resolve those
	-- libraries to them.
	provides_exclude = { "^so:.*$" },
	-- Not ZoiOS-only: an Electron app, which runs on other systems too.
	-- There, the host provides its ZoiOS-only dependencies (their compat
	-- tables).
	tags = { "editor", "ide", "development", "electron", "gui" },
	sources = {
		{
			url = "https://github.com/VSCodium/vscodium/releases/download/"
				.. version
				.. "/VSCodium-linux-x64-"
				.. version
				.. ".tar.gz",
			sha256 = sha256,
			-- The tarball has no top-level directory.
			extract = "vscodium",
		},
		{
			url = "https://raw.githubusercontent.com/VSCodium/vscodium/refs/tags/"
				.. version
				.. "/src/stable/resources/linux/code.svg",
			name = "vscodium-" .. version .. ".svg",
			sha256 = icon_sha256,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/python",
				},
			},
		},
	},
	-- The libraries Electron links and loads (as Arch Linux's electron), and
	-- those of VS Code's native modules (libxkbfile, Kerberos).
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/bash",
			"zoi:@core/dbus",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/grep",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/krb5",
			"zoi:@core/libdrm",
			"zoi:@core/libxkbcommon",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/systemd:libs",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcomposite",
			"zoi:@core/xorg/libxdamage",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxkbfile",
			"zoi:@core/xorg/libxrandr",
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/cups:libs",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/mesa",
			"zoi:@main/pango",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/git: version control",
			"zoi:@core/libsecret: keep secrets in the Secret Service (GNOME Keyring, KeePassXC)",
			"zoi:@main/kde/kwallet: keep secrets in KWallet on Plasma",
			"zoi:@main/libnotify: notifications",
		},
	},
})

local env = { ICON = "vscodium-" .. version .. ".svg" }

function package()
	sh.run(
		[[
		L="$ROOT/usr/lib/vscodium"
		install -dm755 "$L"
		cp -a --no-preserve=ownership vscodium/. "$L"/
		chmod 4755 "$L/chrome-sandbox"
		python3 -I - "$L/resources/app/product.json" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    product = json.load(f)
# Zoi updates it. (Some of the releases have no such address already.)
product.pop("updateUrl", None)
with open(sys.argv[1], "w") as f:
    json.dump(product, f, indent="\t", ensure_ascii=False)
PY
		install -Dm755 "$PKGLUADIR/files/codium.sh" "$ROOT/usr/bin/codium"
		install -Dm644 "$PKGLUADIR"/files/*.desktop -t "$ROOT/usr/share/applications"
		install -Dm644 "$L/resources/app/resources/linux/code.png" "$ROOT/usr/share/pixmaps/vscodium.png"
		install -Dm644 "$ICON" "$ROOT/usr/share/icons/hicolor/scalable/apps/vscodium.svg"
	]],
		env
	)
	zshell("vscodium/resources/completions/bash/codium", "bash")
	zshell("vscodium/resources/completions/zsh/_codium", "zsh")
	zlicense("${pkgluadir}/files/LICENSE", "LICENSE")
	zlicense("vscodium/LICENSES.chromium.html")
end

function test()
	-- Electron needs a display, so only the staged files are checked.
	sh.run(
		[[
		L="$ROOT/usr/lib/vscodium"
		test -x "$L/codium"
		test -x "$L/bin/codium"
		test -u "$L/chrome-sandbox"
		test -f "$L/resources/app/out/main.js"
		python3 -I - "$L/resources/app/product.json" <<'PY'
import json, sys
product = json.load(open(sys.argv[1]))
assert product["nameShort"] == "VSCodium"
assert product["applicationName"] == "codium"
assert "open-vsx.org" in product["extensionsGallery"]["serviceUrl"]
assert "updateUrl" not in product
PY
		test -s "$ROOT/usr/share/icons/hicolor/scalable/apps/vscodium.svg"
		test -x "$ROOT/usr/bin/codium"
	]],
		env
	)
	return true
end
