local version = ZOI.VERSION or "20261110"
local sha512 = "767bf2f4f4b19d9d132908f06b8965d80fe058e18c3684e2ef948f661f9cbe7e14f041c9f98464bcbbd54671b75f43e2eaec9a62391137d05f4a615702b273a8"
-- Intel does not sign its releases. The GitHub archive of the release tag
-- is pinned by hash, which matches Gentoo's Manifest (sha512).

-- Arch Linux's intel-ucode also builds /boot/intel-ucode.img (an early-load
-- cpio for boot loaders) with iucode-tool. Parlex boots with a dracut
-- initramfs, whose early-microcode support picks up the files in
-- /usr/lib/firmware/intel-ucode itself, so only those are installed (like
-- the AMD microcode files in @core/linux-firmware's amd_ucode).
metadata({
	name = "intel-ucode",
	repo = "core",
	version = version,
	revision = "1",
	-- Microcode blobs must reach the CPU byte-for-byte.
	debug = { strip = "none" },
	description = "Microcode update files for Intel CPUs",
	website = "https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files",
	license = "LicenseRef-Intel-Microcode",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Intel Corporation",
		website = "https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	zsa = false,
	tags = { "firmware", "microcode", "intel", "cpu" },
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/curl",
					"zoi:@core/gzip",
					"zoi:@core/tar",
				},
			},
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
local opts = {
	check = true,
	env = {
		VER = version,
		SHA512 = sha512,
		SRC = "Intel-Linux-Processor-Microcode-Data-Files-microcode-" .. version,
	},
}

function prepare()
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors \
			"https://github.com/intel/Intel-Linux-Processor-Microcode-Data-Files/archive/microcode-$VER.tar.gz" \
			-o "microcode-$VER.tar.gz"
		echo "$SHA512  microcode-$VER.tar.gz" | sha512sum -c -
		tar -xf "microcode-$VER.tar.gz"
	]],
		opts
	)
end

function package()
	-- As Arch Linux: the files of intel-ucode/ (not its `list`, nor
	-- intel-ucode-with-caveats/, which Arch Linux only puts in its
	-- early-load image) under the kernel's firmware path.
	cmd(
		[[
		rm -f "$SRC/intel-ucode/list"
		install -Dm644 "$SRC"/intel-ucode/* -t "$ROOT/usr/lib/firmware/intel-ucode"
	]],
		opts
	)
	zlicense("Intel-Linux-Processor-Microcode-Data-Files-microcode-" .. version .. "/license")
end

function test()
	-- Files are named family-model-stepping in hex (e.g. 06-8c-01).
	cmd(
		[[
		ls "$ROOT"/usr/lib/firmware/intel-ucode/06-* >/dev/null
		test "$(ls "$ROOT/usr/lib/firmware/intel-ucode" | wc -l)" -gt 50
		for f in "$ROOT"/usr/lib/firmware/intel-ucode/*; do
			test -s "$f"
		done
	]],
		opts
	)
	return true
end
