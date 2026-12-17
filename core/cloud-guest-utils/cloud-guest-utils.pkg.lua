local version = ZOI.VERSION or "0.34"
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag, as Arch Linux builds it; matches
-- Arch's b2sums. Upstream publishes no signature.
local sha512 =
	"7c655327b36349880ea3cf502da12b48e69d9275bf95209b2d8341b834cd03e0436469c26530d2ec3bd689698907fed1c47cb92e17f10d7e02f4e5f64ef96bc8"

-- The guest side of Canonical's cloud-utils, as Arch Linux's
-- cloud-guest-utils: growpart (grows a partition to fill its disk;
-- cloud-init's growpart module runs it on a cloud image's first boot, as
-- Rocky Linux's cloud-utils-growpart), ec2metadata and vcs-run. Arch's
-- cloud-image-utils (cloud-localds and the image tools) needs qemu-img,
-- cdrtools and wget, which Zoidberg does not package yet.

metadata({
	name = "cloud-guest-utils",
	repo = "core",
	version = version,
	revision = "1",
	description = "Cloud guest utilities: growpart, ec2metadata and vcs-run",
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
	bins = { "ec2metadata", "growpart", "vcs-run" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "growpart" },
		hints = { dnf = "cloud-utils-growpart", pacman = "cloud-guest-utils", apt = "cloud-guest-utils" },
	},
	tags = { "shell", "cli", "cloud", "storage" },
	sources = {
		{
			url = "https://github.com/canonical/cloud-utils/archive/" .. version .. "/cloud-utils-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	runtime = {
		required = {
			"zoi:@core/bash",
			-- growpart's partitioning and the partition table's reread
			"zoi:@core/gptfdisk",
			"zoi:@core/python",
			"zoi:@core/util-linux",
		},
	},
})

local src = "cloud-utils-" .. version

function package()
	sh.run(
		[[
		cd "$SRC"
		for bin in ec2metadata growpart vcs-run; do
			install -Dm755 "bin/$bin" -t "$ROOT/usr/bin"
		done
		install -Dm644 man/growpart.1 -t "$ROOT/usr/share/man/man1"
	]],
		{ SRC = src }
	)
	zlicense(src .. "/LICENSE")
end

function test()
	-- growpart grows the last partition of a disk image to its end.
	sh.run([[
		dir="$(mktemp -d)"
		truncate -s 64M "$dir/disk.img"
		printf 'label: gpt\nstart=2048, size=40960, type=linux\n' | sfdisk -q "$dir/disk.img"
		"$ROOT/usr/bin/growpart" "$dir/disk.img" 1
		size="$(sfdisk --dump "$dir/disk.img" | sed -n 's/.*size= *\([0-9]*\).*/\1/p')"
		test "$size" -gt 100000
		rm -rf "$dir"
	]])
	return true
end
