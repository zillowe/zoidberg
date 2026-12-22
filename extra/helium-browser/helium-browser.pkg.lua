local version = ZOI.VERSION or "0.23.4.1"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): Helium is a
-- Chromium-based browser (ungoogled-chromium's patches plus Helium's own).
-- Building it means building Chromium (hours on a large machine, with a
-- pinned Clang and Rust toolchain and Google's source checkout tooling),
-- which Zoidberg cannot do yet. Move it to a source build once Zoidberg
-- builds Chromium.
--
-- Upstream's portable Linux tarball for the release, signed by Helium's
-- release key (helium-<version>-<arch>_linux.tar.xz.asc). The key,
-- BE677C1989D35EAB2C5F26C9351601AD01D6378E ("Helium signing key
-- <helium@imput.net>"), is the pubkey.asc in upstream's repository, the
-- one the AUR's helium-browser-bin checks. The tarballs' sha256 are the
-- ones GitHub's release metadata lists, equal to the AUR's sha256sums;
-- upstream publishes no sha512. Only amd64 is enabled for now.
local sha256 = {
	x86_64 = "05ecfa04c5a3297046156afccb72c3962d2108fa46d9566399e03a763d3fd3fa",
	arm64 = "3a7c85705098e1cf9ec539686e954a7eab4ab1a639402d1f1bd9e52410bb410f",
}
local signing_key = "BE677C1989D35EAB2C5F26C9351601AD01D6378E"
-- The licences and the AppStream metadata, from the release's tag (the
-- tarball carries neither). The sha256 of LICENSE.ungoogled_chromium is
-- the AUR's; the sha512 below were taken from these files at the tag.
local tag_files = {
	["LICENSE"] = "b4b3461e9765028b05b4baeabd8b154fec10bd1f0e3404a762eb6c4eaece355bdd29a033264fbe06bcdc7b9b6b753da5ea7f73335fb8a8418a80da647dcbc379",
	["LICENSE.ungoogled_chromium"] = "0071588ed7aec30575652307c3c8609908e59d49d18362f3c7208897ea0ea1a61c0c8f61a2e4db9866745ab2bdfa76e244f4b2ac8f9442b1a877413185233fcb",
	["package/net.imput.helium.metainfo.xml"] = "38f905bbac4b5eeed3be14ef80c7b694d1e5634f3bac292d9ab0544265de39882d3b551e1ca6ce965ec7eacf44402c1cfe79200c350c7533b2ed95267c281351",
}
-- Helium's architecture names.
local harch = ({ amd64 = "x86_64", arm64 = "arm64" })[SYSTEM.ARCH] or "x86_64"
local dir = "helium-" .. version .. "-" .. harch .. "_linux"
--
-- Installed as upstream's own RPM and Debian packages install it: the
-- tarball in /opt/helium (the path upstream's AppArmor profile names),
-- /usr/bin/helium, helium.desktop, the AppStream metadata, the icon and
-- the AppArmor profile that lets it create user namespaces for its
-- sandbox. /usr/bin/helium is a launcher (files/helium.sh) that adds the
-- flags in helium-flags.conf and runs Helium as a Wayland client on
-- Wayland, then starts upstream's helium-wrapper.

local sources = {
	{
		url = "https://github.com/imputnet/helium-linux/releases/download/" .. version .. "/" .. dir .. ".tar.xz",
		sha256 = sha256[harch],
		sig = ".asc",
		keys = { signing_key },
	},
}
local tag_names = {}
for file in pairs(tag_files) do
	table.insert(tag_names, file)
end
table.sort(tag_names)
for _, file in ipairs(tag_names) do
	table.insert(sources, {
		url = "https://raw.githubusercontent.com/imputnet/helium-linux/" .. version .. "/" .. file,
		name = file:match("[^/]+$"),
		sha512 = tag_files[file],
	})
end

metadata({
	name = "helium-browser",
	repo = "extra",
	version = version,
	revision = "1",
	-- Upstream's binaries, byte for byte (already stripped upstream).
	debug = { strip = false },
	description = "Private, fast, and honest web browser based on Chromium",
	website = "https://helium.computer",
	git = "https://github.com/imputnet/helium-linux",
	-- Helium's changes are GPL-3.0; Chromium and ungoogled-chromium are
	-- BSD-3-Clause.
	license = "GPL-3.0-only AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "imput and the Helium contributors",
		website = "https://helium.computer",
	},
	bins = { "helium" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	-- The copies of ANGLE (libEGL, libGLESv2), SwiftShader and the Vulkan
	-- loader in /opt/helium are Helium's own: other packages must not
	-- resolve those libraries to it.
	provides_exclude = { "^so:.*$" },
	-- Loaded only when present: the Qt 5 and Qt 6 shims (Qt themes and
	-- dialogs).
	requires_exclude = { "libQt5*", "libQt6*" },
	-- Not ZoiOS-only: upstream's portable build, which runs on other
	-- systems too. There, the host provides its ZoiOS-only dependencies
	-- (their compat tables).
	tags = { "browser", "web", "chromium", "privacy", "gui" },
	sources = sources,
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/sed",
				},
			},
		},
	},
	-- As the AUR's helium-browser-bin, with the libraries the binaries
	-- link.
	runtime = {
		required = {
			"zoi:@core/alsa/lib",
			"zoi:@core/dbus",
			"zoi:@core/expat",
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glib2",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/libdrm",
			"zoi:@core/libva",
			"zoi:@core/libxkbcommon",
			"zoi:@core/nspr",
			"zoi:@core/nss",
			"zoi:@core/pulseaudio:libs",
			"zoi:@core/systemd:libs",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxcb",
			"zoi:@core/xorg/libxcomposite",
			"zoi:@core/xorg/libxdamage",
			"zoi:@core/xorg/libxext",
			"zoi:@core/xorg/libxfixes",
			"zoi:@core/xorg/libxrandr",
			"zoi:@core/xorg/libxss",
			"zoi:@main/at-spi2-core",
			"zoi:@main/cairo",
			"zoi:@main/cups:libs",
			"zoi:@main/fonts/ttf-liberation",
			"zoi:@main/gnome/gtk3",
			"zoi:@main/mesa",
			"zoi:@main/pango",
			"zoi:@main/xdg-utils",
		},
		optional = {
			"zoi:@core/libsecret: password storage in the Secret Service (GNOME Keyring, KeePassXC)",
			"zoi:@main/kde/kdialog: native file dialogs on Plasma",
			"zoi:@main/kde/kwallet: password storage in KWallet on Plasma",
			"zoi:@main/kde/qt6-base: Qt themes and dialogs (the Qt 6 shim)",
			"zoi:@main/pipewire: screen sharing on Wayland (WebRTC)",
			"zoi:@main/upower: the Battery Status API",
		},
	},
	test = {
		required = {
			"zoi:@core/grep",
		},
	},
})

-- Every shell step gets the version and the tarball's directory.
local env = { VER = version, DIR = dir }

function package()
	sh.run(
		[[
		H="$ROOT/opt/helium"
		install -dm755 "$H"
		cp -a --no-preserve=ownership "$DIR"/. "$H"/
		# As upstream's packages: say which packaging this build is.
		sed -Ei 's/^(export CHROME_VERSION_EXTRA=).*/\1"zoi"/' "$H/helium-wrapper"
		install -Dm755 "$PKGLUADIR/files/helium.sh" "$ROOT/usr/bin/helium"
		sed -E 's/^Exec=helium( |$)/Exec=\/usr\/bin\/helium\1/' "$DIR/helium.desktop" > helium.desktop
		install -Dm644 helium.desktop "$ROOT/usr/share/applications/helium.desktop"
		install -Dm644 "$DIR/product_logo_256.png" \
			"$ROOT/usr/share/icons/hicolor/256x256/apps/helium.png"
		install -Dm644 net.imput.helium.metainfo.xml \
			"$ROOT/usr/share/metainfo/net.imput.helium.metainfo.xml"
		install -Dm644 "$DIR/apparmor.cfg" "$ROOT/etc/apparmor.d/helium-bin"
	]],
		env
	)
	zlicense("LICENSE")
	zlicense("LICENSE.ungoogled_chromium")
end

function test()
	sh.run(
		[[
		H="$ROOT/opt/helium"
		test -x "$H/helium"
		test -x "$H/helium-wrapper"
		test -f "$H/resources.pak"
		test -f "$H/locales/en-US.pak"
		cmp "$DIR/helium" "$H/helium"
		grep -q 'CHROME_VERSION_EXTRA="zoi"' "$H/helium-wrapper"
		grep -qx 'Exec=/usr/bin/helium %U' "$ROOT/usr/share/applications/helium.desktop"
		grep -q '<id>net.imput.helium</id>' "$ROOT/usr/share/metainfo/net.imput.helium.metainfo.xml"
		grep -q '/opt/helium/helium' "$ROOT/etc/apparmor.d/helium-bin"
		grep -q "<release version=\"$VER\"" "$ROOT/usr/share/metainfo/net.imput.helium.metainfo.xml"
	]],
		env
	)
	return true
end
