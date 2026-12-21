local version = ZOI.VERSION or "1.3.5"
local sha512 =
	"c6aaf866ea66923057b595816d0cc69b691d241678a99d8663b0c9c765393e4d18d05f96eb479f9b5f34097a73cc6de73ac69e6fb96f276d6a58ae95e0a97073"
-- Upstream publishes no signature (Arch Linux builds the unsigned git tag);
-- this is GitHub's archive of the tag, pinned by hash. Hashed from a
-- download: Gentoo and Alpine Linux had not reached 1.3.5 yet.

metadata({
	name = "thin-provisioning-tools",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Suite of tools for manipulating the metadata of the dm-thin device-mapper target",
	website = "https://github.com/jthornber/thin-provisioning-tools",
	git = "https://github.com/jthornber/thin-provisioning-tools",
	license = "GPL-3.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Joe Thornber",
		website = "https://github.com/jthornber",
	},
	bins = {
		"pdata_tools",
		"cache_check",
		"cache_dump",
		"cache_metadata_size",
		"cache_repair",
		"cache_restore",
		"cache_writeback",
		"era_check",
		"era_dump",
		"era_invalidate",
		"era_restore",
		"thin_check",
		"thin_delta",
		"thin_dump",
		"thin_ls",
		"thin_metadata_pack",
		"thin_metadata_size",
		"thin_metadata_unpack",
		"thin_migrate",
		"thin_repair",
		"thin_restore",
		"thin_rmap",
		"thin_trim",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	compat = {
		commands = { "thin_ls" },
		hints = { dnf = "device-mapper-persistent-data", pacman = "thin-provisioning-tools" },
	},
	tags = { "rust" },
	sources = {
		{
			url = "https://github.com/jthornber/thin-provisioning-tools/archive/v" .. version .. ".tar.gz",
			name = "thin-provisioning-tools-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					-- bindgen (the devicemapper crate) needs libclang.
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/lvm2:device-mapper",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
					"zoi:@core/systemd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/gcc:libgcc",
			"zoi:@core/glibc",
			"zoi:@core/systemd:libs",
		},
	},
})

-- Every shell step runs checked (`set -e`, a failure stops the build) with
-- these variables. `$ROOT` (the staged system root) is always set by cmd().
-- As Arch Linux: LTO.
local opts = {
	check = true,
	env = {
		VER = version,
		CARGO_PROFILE_RELEASE_LTO = "true",
		CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "1",
	},
}

function prepare()
	-- Crates are fetched into the build directory, so the offline build
	-- below finds them.
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "thin-provisioning-tools-$VER"
		cargo fetch --locked --target "$(rustc -vV | sed -n 's/host: //p')"
	]],
		opts
	)
end

function build()
	cmd(
		[[
		export CARGO_HOME="$PWD/cargo-home"
		cd "thin-provisioning-tools-$VER"
		cargo build --frozen --release
	]],
		opts
	)
end

function package()
	-- As Arch Linux, but STRIP=true: upstream's install strips pdata_tools,
	-- which would leave the debug sub-package empty.
	cmd(
		[[
		cd "thin-provisioning-tools-$VER"
		make \
			DESTDIR="$ROOT/usr" \
			BINDIR="$ROOT/usr/bin" \
			DATADIR="$ROOT/usr/share" \
			STRIP=true \
			install
	]],
		opts
	)

	local src = "thin-provisioning-tools-" .. version
	zdoc(src .. "/README.md")
	zlicense(src .. "/COPYING")
end

function test()
	-- Upstream's tests, as Arch Linux's check() runs them; then the staged
	-- tools on a metadata image file (no device mapper needed): thin_restore
	-- writes metadata from an XML description, thin_check finds it
	-- consistent, and thin_dump reads it back.
	cmd(
		[[
		(
			export CARGO_HOME="$PWD/cargo-home"
			cd "thin-provisioning-tools-$VER"
			cargo test --frozen --all-features
		)
		B="$ROOT/usr/bin"
		"$B/thin_check" -V | grep -qF "$VER"
		w="$(mktemp -d "$PWD/thin-test.XXXXXX")"
		cat > "$w/meta.xml" <<'XML'
<superblock uuid="" time="0" transaction="1" data_block_size="128" nr_data_blocks="1024">
</superblock>
XML
		truncate -s 8M "$w/meta.bin"
		"$B/thin_restore" -i "$w/meta.xml" -o "$w/meta.bin"
		"$B/thin_check" "$w/meta.bin"
		"$B/thin_dump" "$w/meta.bin" | grep -q 'data_block_size="128"'
		rm -rf "$w"
	]],
		opts
	)
	return true
end
