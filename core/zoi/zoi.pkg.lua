local version = ZOI.VERSION or "1.38.0"
local sha512 = "bc60e28d5233e7857f6ba083506be02ed513a05042c5fa679b96045b20316e465bf2705e26a26be80865d8b4e63e17c37c3339af385cd74ebe38283ece77b939"
-- The signed list of every release file's SHA-512: SHA512SUMS (signed
-- SHA512SUMS.asc and SHA512SUMS.sig.pq) since 1.35.7, checksums.txt before.
local function sums_file(v)
	local major, minor, patch = string.match(v, "^(%d+)%.(%d+)%.(%d+)")
	major, minor, patch = tonumber(major), tonumber(minor), tonumber(patch)
	if not major then
		return "SHA512SUMS"
	end
	if major ~= 1 then
		return major > 1 and "SHA512SUMS" or "checksums.txt"
	end
	if minor ~= 35 then
		return minor > 35 and "SHA512SUMS" or "checksums.txt"
	end
	return patch >= 7 and "SHA512SUMS" or "checksums.txt"
end
local sums = sums_file(version)
-- Its hash: it lists every asset's SHA-512 (the tarball's above among them)
-- and is the file releases sign (since 1.35.2; before, each asset had its
-- own signature).
local sums_sha512 = "11574e2ffec187e392a06a5d7e9089dba1437922b3ee4c986311c2bce6599f8b72134af81dca95a73f87bba3f4c0d06a5e7e60824c5ebfe2083034763bd8e153"
local release = "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-" .. version .. "/downloads"
-- Zillowe release signing key, as published at
-- https://zillowe.pages.dev/keys/zillowe-main.asc.
local signing_key = "B2DF6A70FAEBAF2F43D9D68B79590A44041642E9"
-- Its post-quantum counterpart (zillowe-main-pq, ML-DSA-87+Ed448), as
-- published at https://zillowe.pages.dev/keys/zillowe-main-pq.asc. Releases
-- sign their checksum list with both (.asc and .sig.pq).
local signing_key_pq = "5D76A82B994A5F0E10F60060849CE790105F6CD2B3BAF6CF38BACBBDB4ED0128"

-- env.toml sits next to the recipe while building. An installed archive
-- carries only this file, and its build values are no longer needed then.
local env_ok, env = pcall(IMPORT, "env.toml")
if not env_ok and not tostring(env):find("No such file", 1, true) then
	error(env)
end
local build_env = env_ok and env or {}

metadata({
	name = "zoi",
	repo = "core",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Advanced Package Manager & Environment Orchestrator",
	website = "https://zillowe.qzz.io/zds/zoi",
	git = "https://gitlab.com/zillowe/zillwen/zusty/zoi.git",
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
	bins = { "zoi" },
	-- Binaries of sub-packages other than the ones above.
	sub_bins = {
		zoid = { "zoid" },
		installer = { "zoios-installer", "parlex-installer", "zoiosinstall", "parlexinstall" },
	},
	types = { "source" },
	-- installer: zoios-installer, the guided installer the live image runs.
	sub_packages = { "main", "zoid", "installer" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "zoi" },
		},
		zoid = {
			commands = { "zoid" },
		},
	},
	platforms = { "linux-amd64" },
	ci = {
		-- A release Rust build: 28 minutes on the default 2-vCPU runner.
		tags = {
			["linux-amd64"] = "saas-linux-large-amd64",
			linux = "saas-linux-large-amd64",
		},
	},
	tags = { "zillowe", "package-manager", "cli" },
	sources = {
		{
			url = release .. "/zoi-" .. version .. ".tar.gz",
			sha512 = sha512,
			-- Kept, to check it against the signed checksums in prepare().
			keep = true,
		},
		{
			url = release .. "/" .. sums,
			sha512 = sums_sha512,
			sig = { ".asc", ".sig.pq" },
			keys = { signing_key, signing_key_pq },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/asciidoctor",
					"zoi:@core/llvm:clang",
					"zoi:@core/curl",
					"zoi:@core/just",
					"zoi:@core/perl",
					"zoi:@core/pkgconf",
					"zoi:@core/rust",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/gcc:libstdc++",
					"zoi:@core/git",
					"zoi:@core/glibc",
					-- liblzma (the xz2 crate) and libz (the built-in libgit2's
					-- zlib); libgit2, OpenSSL, SQLite and zstd are built
					-- into Zoi.
					"zoi:@core/xz",
					"zoi:@core/zlib",
				},
				optional = {
					"zoi:@core/bubblewrap:for building pure packages and running isolated apps",
				},
			},
			zoid = {
				required = {
					"zoi:@core/zoi:main",
				},
			},
			-- What the installer runs: zoi (and bubblewrap, for zoi system
			-- distro chroot), the partitioning, encryption and mkfs tools of
			-- the filesystems it offers, loadkeys and udevadm.
			installer = {
				required = {
					"zoi:@core/zoi:main",
					"zoi:@core/bubblewrap",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/util-linux",
					"zoi:@core/cryptsetup",
					"zoi:@core/dosfstools",
					"zoi:@core/e2fsprogs",
					"zoi:@core/btrfs-progs",
					"zoi:@core/xfsprogs",
					"zoi:@core/f2fs-tools",
					"zoi:@core/kbd",
					"zoi:@core/systemd",
					"zoi:@core/curl",
				},
			},
		},
	},
})

-- zoid may be running the very upgrade a restart would end: the
-- zoid-restart hook restarts it once that is done.
service({
	units = {
		systemd = { "zoid.service" },
	},
	restart = false,
})

-- zoid is the ZoiOS system daemon (`zoi system`, PackageKit), so it starts at
-- boot once installed. Hooks are shared by both sub-packages; the unit file
-- exists only when the zoid sub-package is installed.
hooks({
	post_install = {
		[[
		if [ -f /usr/lib/systemd/system/zoid.service ] && [ -x /usr/bin/systemctl ]; then
			systemctl enable zoid.service
		fi
		]],
	},
})

function prepare()
	-- The pinned tarball is also the one the signed checksums list.
	cmd(
		[[
		grep -E "^[0-9a-f]{128}  (\./)?zoi-$VER\.tar\.gz$" "$SUMS" \
			| sed "s|  \./|  |" | sha512sum --check -
		rm "zoi-$VER.tar.gz"
	]],
		{ check = true, env = { VER = version, SUMS = sums } }
	)
end

function build()
	local env = { VER = version }
	for name, value in pairs(build_env) do
		env[name] = value
	end
	cmd(
		[[
		cd "zoi-$VER"
		./configure --prefix=/usr --with-bin=all
		just build
		just man
		just completions
	]],
		{ check = true, env = env }
	)
end

function package(args)
	local src = "zoi-" .. version
	if args.sub == "zoid" then
		zcp(src .. "/target/release/zoid", "${usrroot}/usr/bin/zoid")
		zcp(src .. "/crates/daemon/zoid.service", "${usrroot}/usr/lib/systemd/system/zoid.service")
		-- Lets zoid own org.freedesktop.PackageKit on the system bus
		zcp(
			src .. "/crates/daemon/org.freedesktop.PackageKit.conf",
			"${usrroot}/usr/share/dbus-1/system.d/org.freedesktop.PackageKit.conf"
		)
		-- The polkit actions zoid checks for its PackageKit interface (since
		-- 1.38): without them every desktop request from a user is refused.
		local policy = src .. "/crates/daemon/org.freedesktop.packagekit.policy"
		if UTILS.FS.exists(policy) then
			zcp(policy, "${usrroot}/usr/share/polkit-1/actions/org.freedesktop.packagekit.policy")
		end
		-- PackageKit offline updates (since 1.38): installs a prepared
		-- update at the next boot, in system-update.target.
		local offline = src .. "/crates/daemon/zoi-offline-update.service"
		if UTILS.FS.exists(offline) then
			zcp(offline, "${usrroot}/usr/lib/systemd/system/zoi-offline-update.service")
			zln(
				"../zoi-offline-update.service",
				"${usrroot}/usr/lib/systemd/system/system-update.target.wants/zoi-offline-update.service"
			)
		end
		-- Restarts a running zoid after an update so the new daemon is loaded
		zcp("${pkgluadir}/hooks/zoid-restart.hook.yaml", "${pkgstore}/hooks/zoid-restart.hook.yaml")
		zman(src .. "/dist/man/zoid.8")
		zlicense(src .. "/LICENSE")
		return
	end

	if args.sub == "installer" then
		zcp(src .. "/target/release/zoios-installer", "${usrroot}/usr/bin/zoios-installer")
		-- The names people look for on Parlex, and archinstall-style ones.
		for _, name in ipairs({ "parlex-installer", "zoiosinstall", "parlexinstall" }) do
			zln("zoios-installer", "${usrroot}/usr/bin/" .. name)
		end
		zman(src .. "/dist/man/zoios-installer.8")
		zlicense(src .. "/LICENSE")
		return
	end

	local bin = src .. "/target/release/zoi"
	zcp(bin, "${usrroot}/usr/bin/zoi")

	local completions = src .. "/dist/completions/"
	zshell(completions .. "zoi.bash", "bash")
	zshell(completions .. "_zoi", "zsh")
	zshell(completions .. "zoi.fish", "fish")
	zshell(completions .. "zoi.elv", "elvish")

	-- The command-not-found hooks (since 1.35.9): Parlex's bash.bashrc and
	-- zsh's zshrc load them; fish loads its own.
	local hooks = src .. "/crates/cli/shell/"
	if UTILS.FS.exists(hooks .. "command-not-found.bash") then
		for _, shell in ipairs({ "bash", "zsh", "ps1" }) do
			zcp(hooks .. "command-not-found." .. shell, "${usrroot}/usr/share/zoi/command-not-found." .. shell)
		end
		zcp(
			hooks .. "command-not-found.fish",
			"${usrroot}/usr/share/fish/vendor_functions.d/fish_command_not_found.fish"
		)
		zcp(hooks .. "command-not-found.elv", "${usrroot}/usr/share/elvish/lib/zoi-command-not-found.elv")
	end

	zman(src .. "/dist/man/zoi.1")
	zman(src .. "/dist/man/zoi-rs.3")
	zman(src .. "/dist/man/zoi-lua.5")
	zlicense(src .. "/LICENSE")
end

function test(args)
	-- Each sub-package ships its own binary.
	local bin = ({ zoid = "zoid", installer = "zoios-installer" })[args.sub] or "zoi"
	cmd([["$ROOT/usr/bin/$BIN" --version]], { check = true, env = { BIN = bin } })
	if args.sub == "installer" then
		-- The symlinked names run it too.
		cmd([["$ROOT/usr/bin/parlexinstall" --help >/dev/null]], { check = true })
	end
	return true
end
