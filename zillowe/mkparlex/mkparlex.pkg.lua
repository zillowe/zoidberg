-- mkparlex is versioned with the Parlex images it builds: each release is
-- the vYYYY.MM.DD tag of the images repository, so the package carries the
-- profiles that built that release's images.
local version = ZOI.VERSION or "2026.12.18"
local sha512 = "af5f94dd606a2f4e9e2e0e7b07b5337d3b4004620bc361ae387921c991f19db9b684c78e20c886b060a524e96187dd260f95a7ebb7af5044f340497849e4e444"
local archive = "https://gitlab.com/zillowe/zillowex/parlex/linux/images/-/archive/v"
	.. version
	.. "/images-v"
	.. version
	.. ".tar.gz"

metadata({
	name = "mkparlex",
	repo = "zillowe",
	version = version,
	revision = "2",
	description = "Builds, tests and serves Parlex Linux images (the live ISO, VM, cloud, WSL and container images) from Zoidberg packages",
	website = "https://gitlab.com/zillowe/zillowex/parlex/linux/images",
	git = "https://gitlab.com/zillowe/zillowex/parlex/linux/images.git",
	license = "Apache-2.0",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	bins = { "mkparlex" },
	types = { "source" },
	scope = "system",
	scopes = { "system" },
	-- A shell script: it runs on any Linux with its tools (on another
	-- distribution, the host's own), so it is not ZoiOS-only.
	platforms = { "linux-amd64" },
	tags = { "zillowe", "parlex", "iso", "live", "linux" },
	sources = {
		{ url = archive, sha512 = sha512 },
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/sed",
				},
			},
		},
	},
	runtime = {
		-- The image's own tools (dracut, mksquashfs, grub-mkrescue) come
		-- from Zoidberg packages installed into the image, not from here.
		required = {
			"zoi:@core/bash",
			"zoi:@core/bubblewrap",
			"zoi:@core/coreutils",
			"zoi:@core/findutils",
			"zoi:@core/grep",
			-- the images' package lists
			"zoi:@core/python",
			"zoi:@core/sed",
			"zoi:@core/util-linux:main",
			"zoi:@core/zoi:main",
		},
		optional = {
			"zoi:@core/tar:main: for mkparlex rootfs and wsl",
			"zoi:@core/zstd: for mkparlex rootfs",
			"zoi:@core/gzip: for mkparlex wsl",
			"zoi:@core/mtools: for mkparlex vm",
			"zoi:@core/dosfstools: for mkparlex vm",
			"zoi:@extra/libisoburn: xorriso, for mkparlex remaster",
			"zoi:@core/dnsmasq: for mkparlex serve",
			"zoi:@core/darkhttpd: for mkparlex serve",
			"zoi:@core/ipxe: for mkparlex serve",
			"zoi:@core/qemu: for mkparlex vm, test and run",
			"zoi:@core/edk2-ovmf: UEFI firmware for mkparlex vm, test and run",
		},
	},
})

local opts = { check = true, env = { VER = version } }

function build()
	-- Only the VERSION line: @VERSION@ is also grub.cfg's placeholder,
	-- which mkparlex fills in itself.
	cmd(
		[[
		sed -i "s/^readonly VERSION=\"@VERSION@\"\$/readonly VERSION=\"$VER\"/" "images-v$VER/mkparlex"
		grep -qx "readonly VERSION=\"$VER\"" "images-v$VER/mkparlex"
	]],
		opts
	)
end

function package()
	local src = "images-v" .. version .. "/"
	zcp(src .. "mkparlex", "${usrroot}/usr/bin/mkparlex")
	zchmod("${usrroot}/usr/bin/mkparlex", "0755")
	zcp(src .. "profiles", "${usrroot}/usr/share/mkparlex/profiles")
	zdoc(src .. "README.md")
	zlicense(src .. "LICENSE")
end

function test()
	cmd(
		[[
		test "$("$ROOT/usr/bin/mkparlex" --version)" = "mkparlex $VER"
		test -f "$ROOT/usr/share/mkparlex/profiles/live/system.lua"
		test -f "$ROOT/usr/share/mkparlex/profiles/live/grub.cfg"
		test -f "$ROOT/usr/share/mkparlex/profiles/container/system.lua"
	]],
		opts
	)
	return true
end
