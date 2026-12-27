-- Versioning: the day the live patches were last changed. Every release
-- carries the live patches of all kernels in `kernels` below.
local version = ZOI.VERSION or "2026.12.24"
local once = REQUIRE("once")
local sh = REQUIRE("sh")

-- Greg Kroah-Hartman signs the kernel.org tarballs.
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"

-- Live patches for the Parlex kernels people still run: they fix the
-- running kernel until its user reboots into the newer one. Zoi loads the
-- one for the running kernel after an update and at every boot
-- (`zoi system livepatch`).
--
-- How to write, test and publish one is explained in the kernel repository
-- (https://gitlab.com/zillowe/zillowex/parlex/linux/kernel,
-- LIVEPATCHING.md). In short, a live patch fits one kernel build only, so
-- there is an entry per published build, normally the last two of
-- @core/linux and of @core/linux/hardened:
--
--	{
--		-- `uname -r` of the kernel.
--		release = "7.3.10-parlex.1",
--		-- Its package, the published full version, and the sha512 of that
--		-- version's headers archive (its .config, symbols and vmlinux).
--		package = "linux",
--		full_version = "7.3.10.parlex.1-1",
--		headers_sha512 = "...",
--		-- Its sources, as the kernel's recipe had them: the kernel.org
--		-- tarball, then the patches in the order they are applied.
--		base = "7.3",
--		base_sha512 = "...",
--		patches = {
--			{ url = "https://.../patch-7.3.10.xz", sha512 = "..." },
--			{ url = "https://.../linux-v7.3.10-parlex.1.patch", sha512 = "..." },
--		},
--		-- Goes up with every change to this kernel's fixes.
--		level = 1,
--		-- Every fix for this kernel so far, each a patch in
--		-- patches/<release>/: a live patch replaces the previous one.
--		fixes = {
--			{ id = "CVE-2026-0001", summary = "...", patch = "0001-....patch" },
--		},
--		-- What cannot be live patched.
--		needs_reboot = { { id = "CVE-2026-0002", summary = "..." } },
--		-- Only when `fixes` is empty, as nothing is unpacked then: the
--		-- build ID (`readelf -n` on the headers' vmlinux).
--		build_id = "...",
--	}
local kernels = {}

-- The kernel's own names for its packages in the registry's URLs.
local packages = {
	linux = { id = "core.linux", name = "linux" },
	["linux/hardened"] = { id = "core.linux.hardened", name = "hardened" },
}

-- The module's name: letters, digits and underscores, at most 55.
local function module_of(kernel)
	return "livepatch_" .. string.gsub(kernel.release, "[^%w]", "_") .. "_" .. kernel.level
end

-- The file name a source is saved under.
local function file_of(url)
	return string.match(url, "[^/]+$")
end

local function headers_of(kernel)
	local package = packages[kernel.package]
	return package.name .. "-" .. kernel.full_version .. "-linux-amd64.headers.zpa"
end

-- Kernels with fixes to build; the others only recommend a reboot.
local patched = {}
local sources = {}
local fetched = {}
local function fetch(source)
	local file = file_of(type(source.url) == "table" and source.url[1] or source.url)
	if not fetched[file] then
		fetched[file] = true
		table.insert(sources, source)
	end
end
for _, kernel in ipairs(kernels) do
	if #kernel.fixes > 0 then
		table.insert(patched, kernel)
		local dir = "/pub/linux/kernel/v" .. string.match(kernel.base, "^%d+") .. ".x/"
		local function kernel_org(file)
			return {
				"https://cdn.kernel.org" .. dir .. file,
				"https://mirrors.edge.kernel.org" .. dir .. file,
				"https://www.kernel.org" .. dir .. file,
			}
		end
		fetch({
			url = kernel_org("linux-" .. kernel.base .. ".tar.xz"),
			sha512 = kernel.base_sha512,
			-- kernel.org signs the uncompressed tar.
			sig = kernel_org("linux-" .. kernel.base .. ".tar.sign"),
			sig_decompressed = true,
			keys = { signing_key },
			extract = false,
		})
		for _, patch in ipairs(kernel.patches) do
			fetch({ url = patch.url, sha512 = patch.sha512, extract = false })
		end
		fetch({
			url = "https://gitlab.com/api/v4/projects/71125308/packages/generic/"
				.. packages[kernel.package].id
				.. "/"
				.. kernel.full_version
				.. "/"
				.. headers_of(kernel),
			sha512 = kernel.headers_sha512,
			extract = false,
		})
	end
end

metadata({
	name = "livepatch",
	repo = "core/linux",
	version = version,
	revision = "1",
	description = "Live patches for the Parlex Linux kernels",
	website = "https://gitlab.com/zillowe/zillowex/parlex/linux/kernel",
	license = "GPL-2.0-only",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Linus Torvalds and Linux Kernel Contributors",
		website = "https://kernel.org",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	-- Two whole kernel builds for each patched kernel.
	ci = {
		timeout = "5h",
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	zsa = false,
	-- Stripping after signing would break the signatures; build() strips
	-- the modules before it signs them.
	debug = { strip = "none" },
	quiet = { "build" },
	tags = { "kernel", "security" },
	sources = sources,
})

-- klp-build makes the same kernel again, so it needs what @core/linux does.
-- Without a kernel to patch there is nothing to build.
local build_deps = { "zoi:@core/coreutils" }
if #patched > 0 then
	build_deps = {
		"zoi:@core/bc",
		"zoi:@core/binutils",
		"zoi:@core/bison",
		"zoi:@core/cpio",
		"zoi:@core/diffutils",
		"zoi:@core/elfutils:libelf",
		"zoi:@core/file",
		"zoi:@core/flex",
		"zoi:@core/gawk",
		"zoi:@core/gcc",
		"zoi:@core/gettext",
		"zoi:@core/kmod",
		"zoi:@core/make",
		"zoi:@core/openssl",
		"zoi:@core/pahole",
		"zoi:@core/patch",
		"zoi:@core/patchutils",
		"zoi:@core/perl",
		"zoi:@core/python",
		-- The test boots the kernel in a virtual machine.
		"zoi:@core/qemu:system-x86",
		"zoi:@core/rust",
		"zoi:@core/rust-bindgen",
		"zoi:@core/rust:src",
		"zoi:@core/tar",
		"zoi:@core/xxhash",
		"zoi:@core/xz",
		"zoi:@core/zlib",
		"zoi:@core/zstd",
	}
end

dependencies({
	build = { types = { source = { required = build_deps } } },
	runtime = {
		required = {
			-- insmod and rmmod
			"zoi:@core/kmod",
			"zoi:@core/zoi",
		},
	},
})

-- What each step below works with. The build runs in the directory named
-- after the kernel's release.
local function env_of(kernel)
	local patches, fixes = {}, {}
	for _, patch in ipairs(kernel.patches) do
		table.insert(patches, file_of(patch.url))
	end
	for _, fix in ipairs(kernel.fixes) do
		table.insert(fixes, fix.patch)
	end
	return {
		RELEASE = kernel.release,
		BASE = kernel.base,
		HEADERS = headers_of(kernel),
		MODULE = module_of(kernel),
		PATCHES = table.concat(patches, "\n"),
		FIXES = table.concat(fixes, "\n"),
		-- As @core/linux sets them.
		KBUILD_BUILD_HOST = "parlex",
		KBUILD_BUILD_USER = "linux",
	}
end

function prepare()
	for _, kernel in ipairs(patched) do
		once.run("prepared-" .. kernel.release, function()
			sh.run(
				[[
				mkdir -p "$RELEASE"
				python3 "$PKGLUADIR/files/unpack-headers.py" "$HEADERS" "$RELEASE/published"
				test "$(cat "$RELEASE/published/version")" = "$RELEASE"
				tar -xf "linux-$BASE.tar.xz" -C "$RELEASE"
				mv "$RELEASE/linux-$BASE" "$RELEASE/src"
				printf '%s\n' "$PATCHES" | while IFS= read -r p; do
					case "$p" in
						*.xz) xz -dc "$p" ;;
						*) cat "$p" ;;
					esac | patch -d "$RELEASE/src" -Np1 -s
				done
				cd "$RELEASE/src"
				cp "$PKGLUADIR/files/livepatch.pem" certs/livepatch.pem
				cp ../published/.config .config
				make olddefconfig
				# The configuration names the compiler: another one may lay
				# functions out differently, and the live patch would not fit.
				if ! diff -u ../published/.config .config; then
					echo "This is not the toolchain $RELEASE was built with: list its fixes in needs_reboot instead" >&2
					exit 1
				fi
			]],
				env_of(kernel)
			)
		end)
	end
end

function build()
	for _, kernel in ipairs(patched) do
		once.run("built-" .. kernel.release, function()
			sh.run(
				[[
				cd "$RELEASE/src"
				set --
				while IFS= read -r p; do
					set -- "$@" "$PKGLUADIR/patches/$RELEASE/$p"
				done <<-EOF
				$FIXES
				EOF
				scripts/livepatch/klp-build --keep-tmp -j "$(nproc)" -o "../$MODULE.ko" "$@"

				# The kernel klp-build compared with must be the published
				# one: the same functions, by name.
				functions() { awk '$2 ~ /^[tT]$/ { print $3 }' | LC_ALL=C sort; }
				functions < ../published/System.map > ../published/functions
				nm klp-tmp/1-orig/vmlinux | functions > ../functions
				diff ../published/functions ../functions
				rm -rf klp-tmp

				cd ..
				test "$(modinfo -F vermagic "$MODULE.ko" | cut -d ' ' -f 1)" = "$RELEASE"
				strip --strip-debug "$MODULE.ko"
				# CI hands the key over (zoi package build --secret); a build
				# without it can only be tried without Secure Boot.
				key=/run/zoi-secrets/livepatch.key
				if [ -r "$key" ]; then
					src/scripts/sign-file sha512 "$key" "$PKGLUADIR/files/livepatch.pem" "$MODULE.ko"
				else
					echo "No signing key: $MODULE is not signed" >&2
				fi
				zstd -19 -q -f "$MODULE.ko"
			]],
				env_of(kernel)
			)
		end)
	end
end

-- The description Zoi reads (livepatch.json).
local function describe(kernel)
	local function quote(text)
		return '"' .. string.gsub(text, '[\\"]', "\\%0") .. '"'
	end
	local function fixes(list)
		local out = {}
		for _, fix in ipairs(list or {}) do
			table.insert(out, '{"id": ' .. quote(fix.id) .. ', "summary": ' .. quote(fix.summary) .. "}")
		end
		return "[" .. table.concat(out, ", ") .. "]"
	end
	return "{"
		.. ('"kernel": ' .. quote(kernel.release))
		.. (#kernel.fixes > 0 and (', "module": ' .. quote(module_of(kernel))) or "")
		.. (', "fixes": ' .. fixes(kernel.fixes))
		.. (', "needs_reboot": ' .. fixes(kernel.needs_reboot))
		.. "}"
end

function package()
	for _, kernel in ipairs(kernels) do
		local env = env_of(kernel)
		env.DESCRIPTION = describe(kernel)
		env.BUILD_ID = kernel.build_id or ""
		sh.run(
			[[
			id="$BUILD_ID"
			if [ -z "$id" ]; then
				id="$(readelf -n "$RELEASE/published/vmlinux" | sed -n 's/^ *Build ID: //p')"
			fi
			test -n "$id"
			d="$ROOT/usr/lib/livepatch/$id"
			mkdir -p "$d"
			printf '%s\n' "$DESCRIPTION" > "$d/livepatch.json"
			if [ -f "$RELEASE/$MODULE.ko.zst" ]; then
				install -m644 -t "$d" "$RELEASE/$MODULE.ko.zst"
			fi
		]],
			env
		)
	end
	-- Loads the running kernel's live patch at every boot.
	sh.run([[
		install -Dm644 "$PKGLUADIR/files/zoi-livepatch.service" \
			"$ROOT/usr/lib/systemd/system/zoi-livepatch.service"
		mkdir -p "$ROOT/usr/lib/systemd/system/multi-user.target.wants"
		ln -s ../zoi-livepatch.service \
			"$ROOT/usr/lib/systemd/system/multi-user.target.wants/zoi-livepatch.service"
	]])
	zlicense("${pkgluadir}/files/LICENSE.GPL-2.0-only", "COPYING")
end

function test()
	-- Boots each published kernel in a virtual machine, which loads the live
	-- patch, waits until it is in use, turns it off and removes it. With
	-- lockdown on, as under Secure Boot, the kernel only accepts it with a
	-- signature it trusts.
	for _, kernel in ipairs(patched) do
		sh.run(
			[[
			w="$(mktemp -d "$PWD/livepatch-test.XXXXXX")"
			mkdir "$w/root"
			cp "$ROOT"/usr/lib/livepatch/*/"$MODULE.ko.zst" "$w/root/livepatch.ko.zst"
			gcc -Os -static -nostdlib -fno-stack-protector -fno-lto \
				-fno-asynchronous-unwind-tables \
				-include "$RELEASE/src/tools/include/nolibc/nolibc.h" \
				-o "$w/root/init" "$PKGLUADIR/files/test-init.c" -lgcc
			(cd "$w/root" && find . | cpio -o -H newc --quiet) > "$w/initrd"
			lockdown=
			if [ -r /run/zoi-secrets/livepatch.key ]; then lockdown=lockdown=integrity; fi
			timeout 900 qemu-system-x86_64 -accel kvm -accel tcg -cpu max -m 1024 \
				-nographic -no-reboot -kernel "$RELEASE/published/vmlinux" \
				-initrd "$w/initrd" \
				-append "console=ttyS0 panic=-1 quiet $lockdown rdinit=/init livepatch=$MODULE" \
				< /dev/null 2>&1 | tr -d '\r' | tee "$w/log"
			grep -q "^LIVEPATCH-LOADED $MODULE" "$w/log"
			grep -q "^LIVEPATCH-REMOVED $MODULE" "$w/log"
			rm -rf "$w"
		]],
			env_of(kernel)
		)
	end
	sh.run([[
		test -L "$ROOT/usr/lib/systemd/system/multi-user.target.wants/zoi-livepatch.service"
		test -f "$ROOT/usr/lib/systemd/system/zoi-livepatch.service"
	]])
	return true
end
