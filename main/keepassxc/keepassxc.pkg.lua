local version = ZOI.VERSION or "2.8.0"
local cmake = REQUIRE("cmake")
local sh = REQUIRE("sh")
-- Upstream's release tarball, checked against its signature.
local sha512 =
	"8aab62815bd30b72dc9da7c5fb9f69eb40de324eb137f6332ea3c1188869ba6a4a329ef6697fee30e22331da7973e2199619cb99c80578907e762f490e3c866d"
-- KeePassXC Release <release@keepassxc.org>, whom Arch Linux lists too.
local signing_key = "BF5A669F2272CF4324C1FDA8CFB4C2166397D0D2"

-- KeePassXC, a password manager that keeps passwords in an encrypted file
-- (KDBX), as Arch Linux builds it: with every feature, without the update
-- check (Zoi updates it), and with Arch's backport for Botan 3.14.

metadata({
	name = "keepassxc",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Password manager that stores passwords in an encrypted file",
	website = "https://keepassxc.org/",
	git = "https://github.com/keepassxreboot/keepassxc",
	license = "GPL-2.0-only OR GPL-3.0-only OR LGPL-2.1-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "KeePassXC Team",
		website = "https://keepassxc.org/",
	},
	bins = { "keepassxc", "keepassxc-cli", "keepassxc-proxy" },
	provides = { "org.freedesktop.secrets" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	compat = {
		commands = { "keepassxc" },
		hints = { dnf = "keepassxc", pacman = "keepassxc", apt = "keepassxc-full" },
	},
	tags = { "qt", "qt6", "password-manager", "security", "privacy", "gui" },
	sources = {
		{
			url = "https://github.com/keepassxreboot/keepassxc/releases/download/" .. version .. "/keepassxc-" .. version .. "-src.tar.xz",
			sha512 = sha512,
			sig = "https://github.com/keepassxreboot/keepassxc/releases/download/" .. version .. "/keepassxc-" .. version .. "-src.tar.xz.sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/cmake",
					"zoi:@core/gcc",
					"zoi:@core/keyutils",
					"zoi:@core/libusb",
					"zoi:@core/ninja",
					"zoi:@core/patch",
					"zoi:@core/pcsclite",
					"zoi:@core/pkgconf",
					"zoi:@core/qrencode",
					"zoi:@core/readline",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxi:dev",
					"zoi:@core/xorg/libxtst:dev",
					"zoi:@core/zlib",
					"zoi:@core/zlib:minizip",
					"zoi:@main/botan:dev",
					"zoi:@main/kde/qt6/base:dev",
					"zoi:@main/kde/qt6/svg:dev",
					"zoi:@main/kde/qt6/tools:dev",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/dbus",
			"zoi:@core/openssh",
			"zoi:@main/xorg/xvfb",
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/gcc:libstdc++",
			"zoi:@core/glibc",
			"zoi:@core/hicolor-icon-theme",
			"zoi:@core/keyutils",
			"zoi:@core/libusb",
			"zoi:@core/pcsclite",
			"zoi:@core/qrencode",
			"zoi:@core/readline",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxi",
			"zoi:@core/xorg/libxtst",
			"zoi:@core/zlib",
			"zoi:@core/zlib:minizip",
			"zoi:@main/botan",
			"zoi:@main/kde/qt6/base",
			"zoi:@main/kde/qt6/svg",
		},
		optional = {
			"zoi:@main/wl-clipboard: keepassxc-cli clip under Wayland",
		},
	},
})

local src = "keepassxc-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/botan-3.14.patch"]], { SRC = src })
end

function build()
	cmake.configure(src, "build", {
		"-DKEEPASSXC_BUILD_TYPE=Release",
		"-DKPXC_FEATURE_UPDATES=OFF",
		"-DWITH_GUI_TESTS=ON",
	})
	cmake.build("build")
end

function package()
	cmake.install("build")
	zlicense(src .. "/COPYING")
	for _, name in ipairs({ "GPL-2", "GPL-3", "LGPL-2.1" }) do
		zlicense(src .. "/LICENSE." .. name)
	end
end

function test()
	-- Upstream's tests, the GUI's too, one at a time as Arch Linux runs
	-- them (they share the clipboard and the D-Bus names). Two of testcli's
	-- fail here: testClip needs xclip, which is not packaged, and
	-- testInvalidDbFiles a file its user cannot read, which root always can.
	sh.run(
		[[
		w="$(mktemp -d "$PWD/kpxc-test.XXXXXX")"
		mkdir -m 700 "$w/run"
		export HOME="$w" XDG_RUNTIME_DIR="$w/run"
		unset WAYLAND_DISPLAY
		dbus-run-session -- xvfb-run -a ctest --test-dir build --output-on-failure -j1 -E '^testcli$'
		( cd build/tests; dbus-run-session -- xvfb-run -a sh -euc '
			some="$(./testcli -functions | sed -n "s/()\$//p" | grep -vxE "testClip|testInvalidDbFiles")"
			test "$(echo "$some" | wc -l)" -ge 20
			./testcli $some
		' )
		cli="$ROOT/usr/bin/keepassxc-cli"
		test "$("$cli" --version)" = "$VER"
		# A database made, written and read with the staged program.
		printf 'zoi-test\nzoi-test\n' | "$cli" db-create -q -p "$w/t.kdbx"
		printf 'zoi-test\nsecret\n' | "$cli" add -q -p "$w/t.kdbx" entry
		test "$(echo zoi-test | "$cli" show -q -s -a Password "$w/t.kdbx" entry)" = secret
		test -x "$ROOT/usr/bin/keepassxc-proxy"
		test -f "$ROOT/usr/share/applications/org.keepassxc.KeePassXC.desktop"
		test -f "$ROOT/usr/share/man/man1/keepassxc.1"
		rm -rf "$w"
	]],
		{ VER = version }
	)
	return true
end
