local version = ZOI.VERSION or "1.33.0"
local sha512 = "3a2c25b6e8ba09cbda89ece57c4faceee2755f8050c8a709ad16d56dd2b98979d51e27210f528b7cbb2138a3e8cad1235577dd6186964a27ca81380256fd19df"
local release = "https://gitlab.com/zillowe/zillwen/zusty/zoi/-/releases/Prod-Release-" .. version .. "/downloads"
-- Zillowe release signing key, as published at
-- https://zillowe.pages.dev/keys/zillowe-main.asc.
local signing_key = "B2DF6A70FAEBAF2F43D9D68B79590A44041642E9"
-- Its post-quantum counterpart (zillowe-main-pq, ML-DSA-87+Ed448), as
-- published at https://zillowe.pages.dev/keys/zillowe-main-pq.asc. Releases
-- since 1.29.40 carry a .sig.pq next to every .asc.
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
	-- installer: zoios-installer, the guided installer the live image runs
	-- (from Zoi 1.34; 1.33 has no installer to package).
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
	local tarball = "zoi-" .. version .. ".tar.gz"
	cmd(
		[[
		curl -sSfL --retry 3 --retry-all-errors "$RELEASE/$TARBALL" -o "$TARBALL"
		curl -sSfL --retry 3 --retry-all-errors "$RELEASE/$TARBALL.asc" -o "$TARBALL.asc"
		curl -sSfL --retry 3 --retry-all-errors "$RELEASE/$TARBALL.sig.pq" -o "$TARBALL.sig.pq"
		echo "$SHA512  $TARBALL" | sha512sum -c -
	]],
		{ check = true, env = { RELEASE = release, TARBALL = tarball, SHA512 = sha512 } }
	)
	local key = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key .. ".asc"
	if not verifySignature(tarball, tarball .. ".asc", key) then
		error("bad release signature on " .. tarball)
	end
	local key_pq = LOCATION.PKGLUADIR .. "/keys/pgp/" .. signing_key_pq .. ".asc"
	if not verifySignature(tarball, tarball .. ".sig.pq", key_pq) then
		error("bad post-quantum release signature on " .. tarball)
	end
	cmd([[tar -xf "$TARBALL"]], { check = true, env = { TARBALL = tarball } })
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
