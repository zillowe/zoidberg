local version = ZOI.VERSION or "0.34"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; matches
-- Arch's b2sums. Upstream publishes no signature. The same source (and
-- hash) as @core/cloud-guest-utils.
local sha512 =
	"7c655327b36349880ea3cf502da12b48e69d9275bf95209b2d8341b834cd03e0436469c26530d2ec3bd689698907fed1c47cb92e17f10d7e02f4e5f64ef96bc8"

-- The image side of Canonical's cloud-utils, as Arch Linux's
-- cloud-image-utils (split from the same cloud-utils source as
-- cloud-guest-utils): cloud-localds (makes a NoCloud seed disk for
-- cloud-init from user data and metadata), mount-image-callback (mounts a
-- disk image through qemu-nbd and runs a command in it),
-- resize-part-image and write-mime-multipart (combines user-data parts).

metadata({
	name = "cloud-image-utils",
	repo = "core",
	version = version,
	revision = "1",
	description = "Cloud image utilities: cloud-localds, mount-image-callback, resize-part-image and write-mime-multipart",
	website = "https://github.com/canonical/cloud-utils",
	git = "https://github.com/canonical/cloud-utils",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Canonical and the cloud-utils contributors",
		website = "https://github.com/canonical/cloud-utils",
	},
	bins = { "cloud-localds", "mount-image-callback", "resize-part-image", "write-mime-multipart" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "cloud-localds" },
		hints = { dnf = "cloud-utils", pacman = "cloud-image-utils", apt = "cloud-image-utils" },
	},
	tags = { "shell", "cli", "cloud", "virtualization" },
	sources = {
		{
			url = "https://github.com/canonical/cloud-utils/archive/" .. version .. "/cloud-utils-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	runtime = {
		-- As Arch Linux's depends: genisoimage (cdrtools) for cloud-localds'
		-- ISO 9660 seed, qemu-img and qemu-nbd (qemu:img) for the other disk
		-- formats and mount-image-callback, wget for the URLs the tools
		-- accept.
		required = {
			"zoi:@core/bash",
			"zoi:@core/ca-certificates",
			"zoi:@core/cdrtools",
			"zoi:@core/python",
			"zoi:@core/qemu:img",
			"zoi:@core/wget",
		},
		-- Beyond Arch Linux: the tools that the scripts look for only for
		-- some of their options.
		optional = {
			"zoi:@core/dosfstools: cloud-localds --filesystem=vfat (mkfs.vfat)",
			"zoi:@core/e2fsprogs: resize-part-image (e2fsck and resize2fs)",
			"zoi:@core/mtools: cloud-localds --filesystem=vfat (mcopy)",
		},
	},
	-- test() makes seeds with the staged scripts.
	test = {
		required = {
			"zoi:@core/cdrtools",
			"zoi:@core/python",
		},
	},
})

local src = "cloud-utils-" .. version

function package()
	sh.run(
		[[
		cd "$SRC"
		for bin in cloud-localds mount-image-callback resize-part-image write-mime-multipart; do
			install -Dm755 "bin/$bin" -t "$ROOT/usr/bin"
		done
		for man in cloud-localds resize-part-image write-mime-multipart; do
			install -Dm644 "man/$man.1" -t "$ROOT/usr/share/man/man1"
		done
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- cloud-localds makes a NoCloud seed (an ISO 9660 image labelled
	-- cidata; and the same as qcow2 where qemu-img is installed: @core/qemu
	-- is built after this), from user data that write-mime-multipart combines.
	sh.run([[
		dir="$(mktemp -d)"
		printf '#cloud-config\nhostname: parlex-test\n' > "$dir/config"
		printf '#!/bin/sh\necho hello\n' > "$dir/script"
		"$ROOT/usr/bin/write-mime-multipart" -o "$dir/user-data" \
			"$dir/config:text/cloud-config" "$dir/script:text/x-shellscript"
		grep -q 'multipart/mixed' "$dir/user-data"
		grep -q 'hostname: parlex-test' "$dir/user-data"
		printf 'instance-id: test\n' > "$dir/meta-data"
		"$ROOT/usr/bin/cloud-localds" "$dir/seed.img" "$dir/user-data" "$dir/meta-data"
		isoinfo -d -i "$dir/seed.img" | grep -q 'Volume id: cidata'
		if command -v qemu-img >/dev/null; then
			"$ROOT/usr/bin/cloud-localds" --disk-format=qcow2 "$dir/seed.qcow2" \
				"$dir/user-data" "$dir/meta-data"
			qemu-img info "$dir/seed.qcow2" | grep -q 'file format: qcow2'
		fi
		test -f "$ROOT/usr/share/man/man1/cloud-localds.1"
		rm -rf "$dir"
	]])
	return true
end
