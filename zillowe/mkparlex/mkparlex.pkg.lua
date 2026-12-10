-- mkparlex is versioned with the Parlex images it builds: each release is
-- the vYYYY.MM.DD tag of the images repository, so the package carries the
-- profiles that built that release's images.
local version = ZOI.VERSION or "2026.12.10.1"
local sha512 = "036b10bf6389a2487bd3be5db68303e5cf5326ecaf1f2e58cb8fc51d8ac222ca873dd517319587ebd3b827f3e1fc5e30ecb00c4f430198773e901ba72abf201d"
local archive = "https://gitlab.com/zillowe/zillowex/parlex/linux/images/-/archive/v"
	.. version
	.. "/images-v"
	.. version
	.. ".tar.gz"

metadata({
	name = "mkparlex",
	repo = "zillowe",
	version = version,
	revision = "1",
	description = "Builds Parlex Linux images (the live ISO, BIOS and UEFI, and container root filesystems) from Zoidberg packages",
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
	zoios = true,
	platforms = { "linux-amd64" },
	tags = { "zillowe", "parlex", "iso", "live", "linux" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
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
			"zoi:@core/sed",
			"zoi:@core/util-linux:main",
			"zoi:@core/zoi:main",
		},
		optional = {
			"zoi:@core/tar:main: for mkparlex rootfs",
			"zoi:@core/zstd: for mkparlex rootfs",
		},
	},
})

local opts = { check = true, env = { VER = version, SHA512 = sha512, ARCHIVE = archive } }

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "$ARCHIVE" -o "images-v$VER.tar.gz"
		echo "$SHA512  images-v$VER.tar.gz" | sha512sum -c -
		tar -xf "images-v$VER.tar.gz"
	]],
		opts
	)
end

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
