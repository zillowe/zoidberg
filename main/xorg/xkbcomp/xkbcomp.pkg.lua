local version = ZOI.VERSION or "1.5.0"
local autotools = REQUIRE("autotools")
local sh = REQUIRE("sh")
-- Matches Alpine Linux's sha512sums (Arch Linux builds the signed git tag).
local sha512 =
	"d8ef4906261251e2600b3650660fbe88ed99a44694f1e59b433e0811f1ab5234c4f2f0b3647fa5372fb0f46b56eac60c0219a762bf1af0ab06226b63e4a6b081"
-- Upstream signs the release with 3C2C43D9447D5938EF4551EBE23B7E70B467F0BF
-- (Peter Hutterer, listed by Arch Linux), but that key is bound with SHA-1
-- self-signatures, which Zoi's verifier (Sequoia's standard policy)
-- rejects; the pinned hash is the trust anchor.

-- As Arch Linux's xorg-xkbcomp: compiles XKB keymaps; Xwayland runs it
-- to load the keymap the compositor hands over. The tarball is built
-- instead of Arch's git checkout, so no autoreconf is needed.

metadata({
	name = "xkbcomp",
	repo = "main/xorg",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "X Keyboard description compiler",
	website = "https://gitlab.freedesktop.org/xorg/app/xkbcomp",
	git = "https://gitlab.freedesktop.org/xorg/app/xkbcomp",
	-- As Fedora's xkbcomp (Arch Linux has LicenseRef-xkbcomp for the same
	-- notices in COPYING).
	license = "MIT-open-group AND HPND-DEC",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "The X.Org Foundation",
		website = "https://www.x.org/",
	},
	bins = { "xkbcomp" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "xkbcomp" },
		hints = { dnf = "xkbcomp", pacman = "xorg-xkbcomp" },
	},
	tags = { "x11", "xorg", "keyboard", "xkb" },
	sources = {
		{
			url = "https://xorg.freedesktop.org/releases/individual/app/xkbcomp-" .. version .. ".tar.xz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/xorg/libx11:dev",
					"zoi:@core/xorg/libxkbfile:dev",
					"zoi:@core/xorg/util-macros",
					"zoi:@core/xorg/xorgproto",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/xkeyboard-config",
		},
	},
	runtime = {
		required = {
			"zoi:@core/glibc",
			"zoi:@core/xorg/libx11",
			"zoi:@core/xorg/libxkbfile",
		},
	},
})

local src = "xkbcomp-" .. version

function build()
	autotools.configure(src, {})
	autotools.make(src)
end

function package()
	autotools.install(src)
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's check, then the staged program.
	sh.run(
		[[
		make -C "$SRC" check
		"$ROOT/usr/bin/xkbcomp" -version | grep -q "$VER"
		test -f "$ROOT/usr/lib/pkgconfig/xkbcomp.pc" || test -f "$ROOT/usr/share/pkgconfig/xkbcomp.pc"
		# A keymap from the XKB database compiles to a .xkm file.
		w="$(mktemp -d "$PWD/xkbcomp-test.XXXXXX")"
		printf 'xkb_keymap { xkb_keycodes { include "evdev" }; xkb_types { include "complete" }; xkb_compat { include "complete" }; xkb_symbols { include "pc+us" }; };\n' > "$w/us.xkb"
		"$ROOT/usr/bin/xkbcomp" -w 0 -I/usr/share/X11/xkb -xkm "$w/us.xkb" "$w/us.xkm"
		test -s "$w/us.xkm"
		rm -rf "$w"
	]],
		{ SRC = src, VER = version }
	)
	return true
end
