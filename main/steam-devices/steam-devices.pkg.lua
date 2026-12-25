local version = ZOI.VERSION or "1.0.0.61"
local sh = REQUIRE("sh")
-- Upstream publishes no tarball, checksum or signature: this is GitHub's
-- archive of the v1.0.0.61 tag, with the hash of the archive itself.
local sha512 =
	"2a4f0dd3d1083a0ab00f192884ad9ccca166bd0fbed19f9112aac0b7ea9ef9f19110bcf572ade1d1919d29ece63bbcec8ed0d81e55ec220e83df7c473fc25742"

-- steam-devices, Valve's udev rules for the controllers and VR headsets that
-- Steam and other games use directly: the user at the computer (and nobody
-- else: the uaccess tag) may open them, without which gyro, haptics,
-- remapping and headsets do not work. As Fedora, with the devices added
-- since the last tag (patches/). Ordinary gamepads work without it.
--
-- The rules also open /dev/uinput, which Steam Input makes its virtual
-- controllers with. Every program of that user can then act as a keyboard
-- or mouse, also towards windows it could not reach otherwise.

metadata({
	name = "steam-devices",
	repo = "main",
	version = version,
	revision = "1",
	description = "Access to game controllers and VR headsets for Steam and other games",
	website = "https://github.com/ValveSoftware/steam-devices",
	git = "https://github.com/ValveSoftware/steam-devices",
	license = "MIT",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Valve Corporation and the steam-devices contributors",
		website = "https://github.com/ValveSoftware/steam-devices",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	compat = {
		hints = { dnf = "steam-devices", apt = "steam-devices" },
	},
	tags = { "udev", "games", "controller", "vr", "hardware" },
	sources = {
		{
			url = "https://github.com/ValveSoftware/steam-devices/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "steam-devices-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/patch",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/systemd",
		},
	},
	runtime = {
		required = {
			"zoi:@core/systemd",
		},
	},
})

local src = "steam-devices-" .. version

function prepare()
	sh.run([[patch -d "$SRC" -Np1 -i "$PKGLUADIR/patches/0001-devices-since-1.0.0.61.patch"]], { SRC = src })
end

function package()
	sh.run([[
		install -Dm644 -t "$ROOT/usr/lib/udev/rules.d" \
			"$SRC/60-steam-input.rules" "$SRC/60-steam-vr.rules"
	]], { SRC = src })
	zlicense(src .. "/LICENSE")
end

function test()
	-- udev takes the rules, and they come before 73-seat-late.rules, which
	-- gives the devices with the uaccess tag to the user.
	sh.run([[
		cd "$ROOT/usr/lib/udev/rules.d"
		udevadm verify --no-style ./60-steam-input.rules ./60-steam-vr.rules
		grep -q 'KERNEL=="uinput", .*TAG+="uaccess"' 60-steam-input.rules
		! grep -Eq 'MODE="0?666"' ./*.rules
	]])
	return true
end
