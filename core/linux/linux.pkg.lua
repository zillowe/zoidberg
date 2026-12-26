-- Versioning: <upstream>.parlex.<N>. N counts Parlex patchset releases for
-- one upstream kernel (the patch's EXTRAVERSION, -parlex.<N>, so `uname -r`
-- is 7.3.10-parlex.2) and starts again at 1 for a new upstream version.
-- `revision` goes up with every change to this recipe or the patchset.
local version = ZOI.VERSION or "7.3.10.parlex.2"
local upstream_ver = string.match(version, "^(%d+%.%d+%.%d+)") or "7.3.10"
local base_ver = string.match(upstream_ver, "^(%d+%.%d+)") or "7.3"
local once = REQUIRE("once")
local sh = REQUIRE("sh")
local base_sha512 =
	"14b99ea7cc2adc0798a183ac5f3e184587f2496c3b2d1d53b625574389891c69e8be375b5d03875fe859b09ac9314aa15da604087274ba815671135bd6a0e590"
-- The stable patch has no signature of its own; kernel.org's checksum
-- autosigner (B8868C80BA62A1FFFAF5FDA9632D3A06589DA6B1) signs
-- v7.x/sha256sums.asc, which lists this sha256, checked when it was pinned.
local patch_sha256 = "433a91c26996e24831ce8524a755ead152493adc8e3c50398b709775dd53d444"
local patch_sha512 =
	"974bf965d853cae8a898cd21f3c2f2bf682551a09c201189d1f12f3ea59b5ef4cbdf82ff1d8c491c4cfe53ae9d116e611aedf940cfe82255d54baab0e7563ec8"
-- Greg Kroah-Hartman signs the kernel.org tarballs
local signing_key = "647F28654894E3BD457199BE38DBBDC86092693E"
-- The Parlex patchset (Arch's linux-v<upstream>-arch1 patch with Parlex's
-- EXTRAVERSION), downloaded from the release of the Parlex kernel repository
-- (https://gitlab.com/zillowe/zillowex/parlex/linux/kernel) and checked
-- against this hash. The release tag is the version with a "-" before
-- "parlex": 7.3.10.parlex.2 -> v7.3.10-parlex.2. The patch is the kernel
-- project's seven patches: Arch's v7.3.10-arch1 patch in full, as three, with
-- Parlex's EXTRAVERSION, two 32-bit UEFI fixes, and two of Fedora's for
-- Secure Boot.
local parlex_tag = "v" .. string.gsub(version, "%.parlex%.", "-parlex.")
local parlex_patch_sha512 =
	"e0b2e46d41de40c62448c46086f18974d0630a2222716b26c07d70f94eebde2cdd565a2c4029d3f2eab6c3f2f9b43243987be7094c2e7d3a6d3a2eac72288935"
local parlex_release = "https://gitlab.com/api/v4/projects/84792945/packages/generic/kernel-patches/" .. parlex_tag
-- NVIDIA's open GPU kernel modules (open-gpu-kernel-modules, MIT and GPL),
-- built in this recipe against this kernel as the nvidia-open sub-package,
-- so they are signed with the build's module key like every other module
-- (Secure Boot lockdown and anti-cheat software accept no others). Their
-- version MUST be the same as @extra/nvidia-utils' (NVIDIA's proprietary
-- userspace driver, which refuses modules of another version): update
-- nvidia_version here and the version there together. NVIDIA's source
-- tarball, pinned by the sha512 in Arch Linux's nvidia-utils PKGBUILD for
-- this version; NVIDIA signs nothing.
local nvidia_version = "620.85.02"
local nvidia_sha512 =
	"1c0a449adc61acd6596cca4b0e743f9e4bdc2215ad5a36c007e62a9a5d43d1c3bb818fd62402ecaea15b3a4715a9eae7c89b122a076e77cab0ea7c0711f61cf8"
local nvidia_src = "NVIDIA-kernel-module-source-" .. nvidia_version
-- VirtualBox's host modules (vboxdrv, vboxnetflt, vboxnetadp; GPL-3.0 or
-- CDDL-1.0), built in this recipe against this kernel as the
-- virtualbox-host sub-package, signed with the build's module key like
-- nvidia-open. Their version MUST be the same as @extra/virtualbox's (the
-- programs check the support driver's interface version): update
-- vbox_version here and the version there together. Upstream's release
-- tarball, pinned by the sha512 in Gentoo's Manifest and the sha256 in
-- upstream's SHA256SUMS for this version; Oracle signs nothing. Only the
-- module sources are taken from it (export_modules.sh, see prepare());
-- the prebuilt kBuild tools it also ships are never extracted.
local vbox_version = "7.2.24"
local vbox_sha512 =
	"d37fbbff0444e4a2abe01aa840628ef6b09266548be861599fd22a30df3281f05fef57c05195efc2f159064dfe7499e93df16b47c982fc68a74c07b9bf7f82c2"
local vbox_sha256 = "5edaf2571f419052470d2884ec38896867300b6314b2acf752591854c07c82d8"
local vbox_src = "VirtualBox-" .. vbox_version
-- OpenZFS's kernel modules (spl and zfs; CDDL-1.0, spl GPL-2.0-or-later),
-- built in this recipe against this kernel as the zfs sub-package, signed
-- with the build's module key like nvidia-open. Their version MUST be the
-- same as @extra/zfs's: update zfs_version here and the version there
-- together. A release supports kernels up to the Linux-Maximum in its META
-- file (prepare() checks it), so a new kernel series waits for the release
-- that supports it. The sha512 is Gentoo's and Alpine Linux's, the sha256
-- the one upstream signs (its key is refused by Zoi's policy, see
-- @extra/zfs).
local zfs_version = "2.4.5"
local zfs_sha512 =
	"d21eb5e33d9cdba18a2d26d4e0ee885faa95ac2f55a6d550ee9ca9050a64ef841e1e6c2b0cdd42beccb629e4fb2dfbdfe4322261741c8837a2e77cde2569ad1b"
local zfs_sha256 = "d67b9492c4457e0825fe9265e5a5fd4d7563b0d0a75ca91e5bcf9674f1d3dfec"
local zfs_src = "zfs-" .. zfs_version

-- kernel.org's mirrors of the v<major>.x directory.
local kernel_dir = "/pub/linux/kernel/v" .. string.match(base_ver, "^%d+") .. ".x/"
local function kernel_org(file)
	return {
		"https://cdn.kernel.org" .. kernel_dir .. file,
		"https://mirrors.edge.kernel.org" .. kernel_dir .. file,
		"https://www.kernel.org" .. kernel_dir .. file,
	}
end
local kernel_sources = {
	{
		url = kernel_org("linux-" .. base_ver .. ".tar.xz"),
		sha512 = base_sha512,
		-- kernel.org signs the uncompressed tar.
		sig = kernel_org("linux-" .. base_ver .. ".tar.sign"),
		sig_decompressed = true,
		keys = { signing_key },
	},
}
-- The stable patch from <base> to <upstream>, unless they are the same.
if upstream_ver ~= base_ver then
	table.insert(kernel_sources, {
		url = kernel_org("patch-" .. upstream_ver .. ".xz"),
		sha512 = patch_sha512,
		sha256 = patch_sha256,
	})
end
table.insert(kernel_sources, {
	url = parlex_release .. "/linux-" .. parlex_tag .. ".patch",
	sha512 = parlex_patch_sha512,
})
table.insert(kernel_sources, {
	url = "https://download.nvidia.com/XFree86/NVIDIA-kernel-module-source/" .. nvidia_src .. ".tar.xz",
	sha512 = nvidia_sha512,
})
-- Kept packed: prepare() extracts only what the module sources need.
table.insert(kernel_sources, {
	url = "https://download.virtualbox.org/virtualbox/" .. vbox_version .. "/" .. vbox_src .. ".tar.bz2",
	sha512 = vbox_sha512,
	sha256 = vbox_sha256,
	extract = false,
})
table.insert(kernel_sources, {
	url = "https://github.com/openzfs/zfs/releases/download/" .. zfs_src .. "/" .. zfs_src .. ".tar.gz",
	sha512 = zfs_sha512,
	sha256 = zfs_sha256,
})

metadata({
	name = "linux",
	repo = "core",
	version = version,
	revision = "1",
	description = "The Linux kernel and modules (Parlex Linux)",
	website = "https://kernel.org",
	-- The kernel is GPL-2.0-only; NVIDIA's open modules (nvidia-open) are
	-- MIT, with their Linux glue dual MIT/GPL-2.0, as Arch Linux labels
	-- them; VirtualBox's host modules (virtualbox-host) are GPL-3.0-only
	-- or CDDL-1.0, as upstream's SPDX headers say; OpenZFS's (zfs) are
	-- CDDL-1.0, with the GPL-2.0-or-later spl.
	license = "GPL-2.0-only AND MIT AND (GPL-3.0-only OR CDDL-1.0) AND CDDL-1.0 AND GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Linus Torvalds and Linux Kernel Contributors",
		website = "https://kernel.org",
	},
	-- As Arch Linux: linux, linux-headers and linux-docs (here main,
	-- headers and docs; kmod and systemd build against headers, the parlex
	-- metapackage pulls in main), and Arch Linux's nvidia-open (here
	-- nvidia-open, built with the kernel instead of separately) and
	-- virtualbox-host-dkms (here virtualbox-host, the modules built with
	-- the kernel instead of by DKMS); zfs is the AUR's zfs-dkms, built with
	-- the kernel too.
	sub_packages = { "main", "headers", "docs", "nvidia-open", "virtualbox-host", "zfs" },
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	ci = {
		tags = {
			["linux-amd64"] = "saas-linux-xlarge-amd64",
			linux = "saas-linux-xlarge-amd64",
		},
	},
	types = { "source" },
	zoios = true,
	zsa = false,
	-- As Arch Linux (options=(!strip)): nothing is stripped by Zoi. The
	-- modules are stripped by modules_install before they are signed and
	-- compressed (stripping after would break the signatures), the headers'
	-- build tools are stripped in package(), vmlinux keeps its symbols
	-- (only its debug information goes), and the vDSO stays unstripped.
	debug = { strip = "none" },
	-- The full build prints tens of thousands of lines and overflows CI's
	-- 4 MB job log before any error; a failing step still reports its
	-- stderr.
	quiet = { "build", "package" },
	sources = kernel_sources,
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/bc",
					"zoi:@core/binutils",
					"zoi:@core/bison",
					-- VirtualBox's tarball (virtualbox-host)
					"zoi:@core/bzip2",
					"zoi:@core/cpio",
					"zoi:@core/diffutils",
					"zoi:@core/file",
					"zoi:@core/flex",
					"zoi:@core/gcc",
					"zoi:@core/gettext",
					"zoi:@core/kmod",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pahole",
					"zoi:@core/patch",
					"zoi:@core/perl",
					"zoi:@core/python",
					-- CONFIG_RUST (Rust drivers and the DRM panic QR code)
					-- is silently dropped by olddefconfig without these.
					"zoi:@core/rust",
					"zoi:@core/rust-bindgen",
					"zoi:@core/rust:src",
					"zoi:@core/tar",
					"zoi:@core/xxhash",
					"zoi:@core/xz",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
	runtime = {
		required = {
			"zoi:@core/coreutils",
			"zoi:@core/kmod",
		},
		sub_packages = {
			main = {
				required = {
					"zoi:@core/coreutils",
					"zoi:@core/kmod",
				},
				optional = {
					"zoi:@core/linux/firmware:firmware images needed for some devices",
					"zoi:@core/dracut:to build an initramfs",
				},
			},
			["nvidia-open"] = {
				-- The kernel they were built for (the same build).
				required = {
					"zoi:@core/linux:main",
				},
				optional = {
					-- Same version as nvidia_version (see the top).
					"zoi:@extra/nvidia-utils: NVIDIA's userspace driver (same driver version)",
				},
			},
			["virtualbox-host"] = {
				-- The kernel they were built for (the same build).
				required = {
					"zoi:@core/linux:main",
				},
				optional = {
					-- Same version as vbox_version (see the top).
					"zoi:@extra/virtualbox: the VirtualBox programs (same version)",
				},
			},
			zfs = {
				-- The kernel they were built for (the same build).
				required = {
					"zoi:@core/linux:main",
				},
				optional = {
					-- Same version as zfs_version (see the top).
					"zoi:@extra/zfs: the ZFS programs (same version)",
				},
			},
			headers = {
				-- What external modules need to build (Arch's list).
				required = {
					"zoi:@core/binutils",
					"zoi:@core/elfutils:libelf",
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@core/openssl",
					"zoi:@core/pahole",
					"zoi:@core/xxhash",
					"zoi:@core/zlib",
					"zoi:@core/zstd",
				},
			},
		},
	},
})

local src = "linux-" .. upstream_ver

-- Build identity, as Arch sets it (timestamp reproducible when
-- SOURCE_DATE_EPOCH is set).
local kbuild_env = [[
	export KBUILD_BUILD_HOST=parlex
	export KBUILD_BUILD_USER=linux
	export KBUILD_BUILD_TIMESTAMP="$(date -Ru${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH})"
	cd "$SRC"
]]
local env = {
	SRC = src,
	UPSTREAM = upstream_ver,
	BASE = base_ver,
	PARLEX_TAG = parlex_tag,
	NVSRC = nvidia_src,
	VBSRC = vbox_src,
	ZFSSRC = zfs_src,
	ZFSVER = zfs_version,
}

-- NVIDIA's open modules, built and installed with the kernel's build tree
-- (SYSSRC), as Arch Linux's DKMS build does (all five modules: nvidia,
-- nvidia-modeset, nvidia-drm, nvidia-uvm and nvidia-peermem). Its makefiles
-- would take the distribution's flags for programs from the environment:
-- ld refuses -Wl, options, and kernel code cannot use the hardening ones.
local nvidia_make = [[
	unset CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
	export KBUILD_BUILD_HOST=parlex
	export KBUILD_BUILD_USER=linux
	export KBUILD_BUILD_TIMESTAMP="$(date -Ru${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH})"
	make -C "$NVSRC" SYSSRC="$PWD/$SRC" IGNORE_PREEMPT_RT_PRESENCE=1 \
]]

-- VirtualBox's host modules, exported from its tarball into vboxhost/
-- (prepare()) and built as external modules of the kernel's build tree,
-- as DKMS builds Arch Linux's virtualbox-host-dkms (one M= build, so
-- vboxnetflt and vboxnetadp resolve vboxdrv's symbols).
local vbox_make = [[
	export KBUILD_BUILD_HOST=parlex
	export KBUILD_BUILD_USER=linux
	export KBUILD_BUILD_TIMESTAMP="$(date -Ru${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH})"
	make -C "$SRC" M="$PWD/vboxhost" \
]]

-- OpenZFS's modules (spl and zfs), as upstream's module/Makefile builds and
-- installs them: configured for this kernel's tree (build()), then an
-- external module of it.
local zfs_make = [[
	export KBUILD_BUILD_HOST=parlex
	export KBUILD_BUILD_USER=linux
	export KBUILD_BUILD_TIMESTAMP="$(date -Ru${SOURCE_DATE_EPOCH:+d @$SOURCE_DATE_EPOCH})"
	make -C "$SRC" M="$PWD/$ZFSSRC/module" CONFIG_ZFS=m \
]]

function prepare()
	once.run("prepared", function()
		sh.run(
			[[
			if [ "$UPSTREAM" != "$BASE" ]; then
				mv "linux-$BASE" "$SRC"
				xz -dc "patch-$UPSTREAM.xz" | patch -d "$SRC" -Np1 -s
			fi
			cd "$SRC"
			# The Parlex patchset: Arch's linux-v<upstream>-arch1 patch (i915
			# eDP wake, the unprivileged_userns_clone sysctl) with Parlex's
			# EXTRAVERSION, fixes for 32-bit UEFI with memory above 4 GiB,
			# and from Fedora: lockdown under Secure Boot, and modules signed
			# with a key of the firmware or of shim.
			patch -Np1 -i "../linux-$PARLEX_TAG.patch"

			# Arch's config.x86_64 with these differences only:
			# - Parlex's hostname and panic QR-code URL;
			# - AppArmor in CONFIG_LSM (Parlex's MAC, enforced by default;
			#   Arch builds it but leaves it off unless lsm= asks);
			# - CONFIG_SECURITY_LOCKDOWN_LSM_EARLY, so lockdown starts
			#   before the other LSMs; it stays off (FORCE_NONE) unless
			#   the command line asks or Secure Boot is on;
			# - As Fedora, with the patchset's options: under UEFI Secure
			#   Boot the kernel locks itself down, whatever the command
			#   line says (CONFIG_LOCK_DOWN_IN_EFI_SECURE_BOOT), and it
			#   accepts modules signed with a key of the firmware or of
			#   shim (CONFIG_MODULE_SIG_PLATFORM_KEYRING), as the machine's
			#   own key that Zoi signs DKMS modules with. Without Secure
			#   Boot nothing is locked and any module loads.
			# - As Fedora: SBAT data in the kernel image (kernel.sbat,
			#   made below), so that shim can refuse kernels with a known
			#   hole; I3C (CONFIG_I3C, the successor of I2C that newer
			#   laptops connect sensors with) with its controllers and
			#   sensors; and no injected errors
			#   (CONFIG_BPF_KPROBE_OVERRIDE,
			#   CONFIG_FUNCTION_ERROR_INJECTION,
			#   CONFIG_BLK_ERROR_INJECTION), which only test the kernel and
			#   let root make its functions fail.
			# - CONFIG_SYSTEM_EXTRA_CERTIFICATE (8192 bytes, enough for an
			#   ML-DSA-87 one): space in vmlinux for a machine's module
			#   certificate, inserted later with scripts/insert-sys-cert
			#   (empty until then).
			# - No efifb or vesafb (CONFIG_FB_EFI, CONFIG_FB_VESA), as
			#   Fedora: simpledrm drives the firmware's framebuffer
			#   (CONFIG_SYSFB_SIMPLEFB), so the boot splash and console
			#   hand over to the GPU driver without a second fbdev.
			# - Hardening Arch leaves off, the first four as Fedora: random
			#   and unmerged slab caches (CONFIG_KMALLOC_PARTITION_RANDOM, no
			#   CONFIG_SLAB_MERGE_DEFAULT), a halt on corrupted kernel lists
			#   (CONFIG_BUG_ON_DATA_CORRUPTION), array bounds checks that
			#   report (CONFIG_UBSAN_BOUNDS), no vsyscall page (needed only
			#   by static programs from before 2012; vsyscall=xonly brings it
			#   back), and device memory unmapped at once rather than in
			#   batches (CONFIG_IOMMU_DEFAULT_DMA_STRICT; iommu.strict=0
			#   undoes it). Intel's IOMMU stays off unless the firmware or
			#   intel_iommu=on asks, as in Arch and Fedora: it breaks the
			#   graphics of some older laptops.
			# - As Fedora: IMA and EVM (file integrity; without a policy
			#   from the command line, as ima_policy=tcb, or from
			#   /etc/ima, they only follow the architecture's policy under
			#   Secure Boot), live patching (CONFIG_LIVEPATCH, with
			#   its certificate in CONFIG_SYSTEM_TRUSTED_KEYS) and
			#   module signatures with a post-quantum key (ML-DSA-87).
			# - As Fedora: no x32 programs (CONFIG_X86_X32_ABI), a third set
			#   of system calls that nothing in Zoidberg is built for and
			#   that had security holes of its own (32-bit programs are not
			#   affected), and transparent huge pages only for programs that
			#   ask with madvise (CONFIG_TRANSPARENT_HUGEPAGE_MADVISE):
			#   "always" makes others use more memory, and wait while the
			#   kernel looks for a free huge page.
			#   transparent_hugepage=always brings that back.
			# LOCALVERSION stays empty as in Arch; the version suffix comes
			# from the patch's EXTRAVERSION alone. Modules are signed at
			# build time with a key generated for this build
			# (CONFIG_MODULE_SIG_ALL, certs/signing_key.pem) and compressed
			# with zstd, as Arch's are.
			cp "$PKGLUADIR/files/config.x86_64" .config
			# Trusted for live patches (@core/linux/livepatch), which are
			# signed after the kernel is published: this build's own module
			# key is gone by then. Its private key is only in Zoidberg's CI.
			cp "$PKGLUADIR/files/livepatch.pem" certs/livepatch.pem
			make olddefconfig
			diff -u "$PKGLUADIR/files/config.x86_64" .config || :
			make -s kernelrelease > version
			# Built into the kernel image (CONFIG_EFI_SBAT_FILE): shim refuses
			# a kernel.parlex generation below the one it was told to accept.
			# Raise the 1 when a hole that breaks Secure Boot is fixed. A
			# unified kernel image gets this line next to its stub's own.
			printf '%s\n' \
				'sbat,1,SBAT Version,sbat,1,https://github.com/rhboot/shim/blob/main/SBAT.md' \
				"kernel.parlex,1,Parlex Linux,linux,$(cat version),mailto:contact@zillowe.qzz.io" \
				> kernel.sbat
			echo "Prepared linux version $(cat version)"
			cd ..
			# As Arch Linux: the build date from the tree, for reproducible
			# builds.
			sed -i "s/^DATE.*/DATE = date -r version.mk/" "$NVSRC/utils.mk"

			# VirtualBox's host module sources, as its build exports them
			# for Arch Linux's virtualbox-host-dkms: upstream's
			# export_modules.sh copies them (with the IPRT runtime parts
			# and headers they use) into vboxhost/, hardened as
			# @extra/virtualbox is built. Only the parts it reads, and the
			# licence, are extracted.
			tar -xf "$VBSRC.tar.bz2" "$VBSRC/COPYING" "$VBSRC/COPYING.CDDL" \
				"$VBSRC/Config.kmk" "$VBSRC/Version.kmk" "$VBSRC/include" \
				"$VBSRC/src/VBox/HostDrivers" "$VBSRC/src/VBox/Installer/linux" \
				"$VBSRC/src/VBox/Runtime"
			patch -d "$VBSRC" -Np1 -i "$PKGLUADIR/patches/0001-vboxhost-build-with-kbuild.patch"
			sh "$VBSRC/src/VBox/HostDrivers/linux/export_modules.sh" --folder "$PWD/vboxhost"
			test -f vboxhost/vboxdrv/Makefile
			test -f vboxhost/vboxnetflt/Makefile
			test -f vboxhost/vboxnetadp/Makefile

			# Later kernels than the release supports may build and still
			# lose data.
			max="$(sed -n 's/^Linux-Maximum: *//p' "$ZFSSRC/META")"
			if [ "$(printf '%s\n' "$BASE" "$max" | sort -V | tail -n 1)" != "$max" ]; then
				echo "OpenZFS $ZFSVER supports Linux up to $max, not $BASE" >&2
				exit 1
			fi
		]],
			env
		)
	end)
end

function build()
	-- As Arch Linux, without its HTML documentation (Sphinx, LaTeX and
	-- ImageMagick); docs ships the reStructuredText sources.
	once.run("built", function()
		sh.run(kbuild_env .. [[
			make -j"$(nproc)" all
			make -C tools/bpf/bpftool vmlinux.h feature-clang-bpf-co-re=1
		]], env)
	end)
	once.run("nvidia-built", function()
		sh.run(nvidia_make .. [[
			-j"$(nproc)" modules
		]], env)
	end)
	once.run("vboxhost-built", function()
		sh.run(vbox_make .. [[
			-j"$(nproc)" modules
		]], env)
	end)
	once.run("zfs-built", function()
		-- Its configure script compiles small modules to find out what this
		-- kernel offers; the directories are upstream's makefile's.
		sh.run([[
			top="$PWD"
			cd "$ZFSSRC"
			./configure --prefix=/usr --with-config=kernel \
				--with-linux="$top/$SRC" --with-linux-obj="$top/$SRC"
			make -C module -j"$(nproc)" modules
		]], env)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Every sub-package carries the kernel's license: COPYING plus the
	-- SPDX license texts it refers to (LICENSES/).
	zlicense(src .. "/COPYING")
	zlicense(src .. "/LICENSES")

	if sub == "nvidia-open" then
		-- Through kbuild's modules_install, as the kernel's own modules:
		-- stripped, then signed with the build's key, then compressed
		-- with zstd, into /usr/lib/modules/<version>/kernel/drivers/video
		-- (NVIDIA's default). depmod runs when the package is installed.
		sh.run(nvidia_make .. [[
			INSTALL_MOD_PATH="$ROOT/usr" INSTALL_MOD_STRIP=1 DEPMOD=/doesnt/exist \
			ZSTD_CLEVEL=19 modules_install
		]], env)
		zlicense(nvidia_src .. "/COPYING")
		return
	end

	if sub == "virtualbox-host" then
		-- Through kbuild's modules_install, as nvidia-open: stripped,
		-- signed with the build's key and compressed, into
		-- /usr/lib/modules/<version>/kernel/misc (DKMS's place for them in
		-- Arch Linux's dkms.conf). @extra/virtualbox loads them at boot
		-- (modules-load.d) and ships their udev rules.
		sh.run(vbox_make .. [[
			INSTALL_MOD_PATH="$ROOT/usr" INSTALL_MOD_DIR=kernel/misc INSTALL_MOD_STRIP=1 \
			DEPMOD=/doesnt/exist ZSTD_CLEVEL=19 modules_install
		]], env)
		zlicense(vbox_src .. "/COPYING")
		zlicense(vbox_src .. "/COPYING.CDDL")
		return
	end

	if sub == "zfs" then
		-- Through kbuild's modules_install, as nvidia-open: stripped,
		-- signed with the build's key and compressed, into
		-- /usr/lib/modules/<version>/extra (upstream's place for them).
		sh.run(zfs_make .. [[
			INSTALL_MOD_PATH="$ROOT/usr" INSTALL_MOD_DIR=extra INSTALL_MOD_STRIP=1 \
			DEPMOD=/doesnt/exist ZSTD_CLEVEL=19 modules_install
		]], env)
		zlicense(zfs_src .. "/LICENSE", "LICENSE.zfs")
		zlicense(zfs_src .. "/COPYRIGHT", "COPYRIGHT.zfs")
		zlicense(zfs_src .. "/NOTICE", "NOTICE.zfs")
		for _, part in ipairs({
			"icp/algs/skein/THIRDPARTYLICENSE",
			"icp/asm-x86_64/aes/THIRDPARTYLICENSE.gladman",
			"icp/asm-x86_64/aes/THIRDPARTYLICENSE.openssl",
			"icp/asm-x86_64/modes/THIRDPARTYLICENSE.cryptogams",
			"icp/asm-x86_64/modes/THIRDPARTYLICENSE.openssl",
			"os/linux/spl/THIRDPARTYLICENSE.gplv2",
			"zfs/THIRDPARTYLICENSE.cityhash",
		}) do
			zlicense(zfs_src .. "/module/" .. part, (part:gsub("/", "-")))
		end
		return
	end

	if sub == "docs" then
		sh.run([[
			mkdir -p "$ROOT/usr/share/doc/linux"
			cp -a "$SRC/Documentation"/. "$ROOT/usr/share/doc/linux/"
		]], env)
	elseif sub == "headers" then
		-- Arch's _package-headers: what out-of-tree modules (DKMS) need.
		sh.run(kbuild_env .. [[
			BUILD_DIR="$ROOT/usr/lib/modules/$(cat version)/build"
			KARCH=x86

			install -Dt "$BUILD_DIR" -m644 .config Makefile Module.symvers \
				System.map version vmlinux tools/bpf/bpftool/vmlinux.h
			install -Dt "$BUILD_DIR/kernel" -m644 kernel/Makefile
			install -Dt "$BUILD_DIR/arch/$KARCH" -m644 "arch/$KARCH/Makefile"
			cp -t "$BUILD_DIR" -a scripts
			ln -srt "$BUILD_DIR" "$BUILD_DIR/scripts/gdb/vmlinux-gdb.py"

			if [ "$(scripts/config -s CONFIG_HAVE_STACK_VALIDATION)" = y ]; then
				install -Dt "$BUILD_DIR/tools/objtool" tools/objtool/objtool
			fi
			if [ "$(scripts/config -s CONFIG_DEBUG_INFO_BTF_MODULES)" = y ]; then
				install -Dt "$BUILD_DIR/tools/bpf/resolve_btfids" \
					tools/bpf/resolve_btfids/resolve_btfids
			fi

			cp -t "$BUILD_DIR" -a include
			cp -t "$BUILD_DIR/arch/$KARCH" -a "arch/$KARCH/include"
			install -Dt "$BUILD_DIR/arch/$KARCH/kernel" -m644 \
				"arch/$KARCH/kernel/asm-offsets.s"
			install -Dt "$BUILD_DIR/drivers/md" -m644 drivers/md/*.h
			install -Dt "$BUILD_DIR/net/mac80211" -m644 net/mac80211/*.h
			install -Dt "$BUILD_DIR/drivers/media/i2c" -m644 \
				drivers/media/i2c/msp3400-driver.h
			install -Dt "$BUILD_DIR/drivers/media/usb/dvb-usb" -m644 \
				drivers/media/usb/dvb-usb/*.h
			install -Dt "$BUILD_DIR/drivers/media/dvb-frontends" -m644 \
				drivers/media/dvb-frontends/*.h
			install -Dt "$BUILD_DIR/drivers/media/tuners" -m644 \
				drivers/media/tuners/*.h
			install -Dt "$BUILD_DIR/drivers/iio/common/hid-sensors" -m644 \
				drivers/iio/common/hid-sensors/*.h

			find . -name 'Kconfig*' -exec install -Dm644 {} "$BUILD_DIR/{}" \;

			if [ "$(scripts/config -s CONFIG_RUST)" = y ]; then
				install -Dt "$BUILD_DIR/rust" -m644 rust/*.rmeta
				install -Dt "$BUILD_DIR/rust" rust/*.so
			fi

			# Unstripped vDSO, without build-id symlinks.
			make INSTALL_MOD_PATH="$ROOT/usr" vdso_install link=

			for arch in "$BUILD_DIR"/arch/*/; do
				[ "$arch" = "$BUILD_DIR/arch/$KARCH/" ] && continue
				rm -r "$arch"
			done
			rm -r "$BUILD_DIR/Documentation"
			find -L "$BUILD_DIR" -type l -delete
			find "$BUILD_DIR" -type f -name '*.o' -delete

			# Strip the build tools like makepkg's defaults would.
			find "$BUILD_DIR" -type f -perm -u+x ! -name vmlinux -print0 |
				while IFS= read -r -d '' file; do
					case "$(file -Sib "$file")" in
					application/x-sharedlib\;*) strip --strip-unneeded "$file" ;;
					application/x-archive\;*) strip --strip-debug "$file" ;;
					application/x-executable\;*) strip --strip-all "$file" ;;
					application/x-pie-executable\;*) strip --strip-unneeded "$file" ;;
					esac
				done
			strip --strip-debug "$BUILD_DIR/vmlinux"

			mkdir -p "$ROOT/usr/src"
			ln -sr "$BUILD_DIR" "$ROOT/usr/src/linux"
		]], env)
	else
		sh.run(kbuild_env .. [[
			MODULES_DIR="$ROOT/usr/lib/modules/$(cat version)"

			# systemd expects the kernel here (hibernation, kernel-install);
			# Zoi's kernel hooks install it and build the initramfs from
			# here, in place of Arch's mkinitcpio hooks.
			install -Dm644 "$(make -s image_name)" "$MODULES_DIR/vmlinuz"
			# Names the kernel for initramfs generators.
			echo linux | install -Dm644 /dev/stdin "$MODULES_DIR/pkgbase"
			# Its configuration, where dracut looks for it and Zoi sees
			# whether the kernel locks itself down under Secure Boot.
			install -Dm644 .config "$MODULES_DIR/config"

			# -j: the modules are compressed (zstd -19) in parallel. depmod
			# runs when the package is installed.
			ZSTD_CLEVEL=19 make -j"$(nproc)" INSTALL_MOD_PATH="$ROOT/usr" \
				INSTALL_MOD_STRIP=1 DEPMOD=/doesnt/exist modules_install
			rm "$MODULES_DIR/build"
		]], env)
	end
end

-- Options test() expects in the built kernel's embedded configuration:
-- what Parlex depends on (module signing and zstd modules, TPM2, EROFS,
-- compressed firmware, the hardening Arch enables), Parlex's differences
-- from Arch (AppArmor active, early lockdown, lockdown and the machine's
-- keys under Secure Boot, SBAT, I3C, no error injection, the reserved
-- certificate space; the UEFI, platform and machine keyrings Secure Boot
-- relies on are Arch's)
-- and the branding.
local expected_config = {
	"CONFIG_IKCONFIG_PROC=y",
	"CONFIG_MODULE_SIG=y",
	"CONFIG_MODULE_SIG_ALL=y",
	'CONFIG_MODULE_SIG_HASH="sha512"',
	"CONFIG_MODULE_SIG_KEY_TYPE_MLDSA_87=y",
	"CONFIG_IMA=y",
	"CONFIG_IMA_APPRAISE=y",
	"CONFIG_IMA_ARCH_POLICY=y",
	"CONFIG_EVM=y",
	"CONFIG_LIVEPATCH=y",
	'CONFIG_SYSTEM_TRUSTED_KEYS="certs/livepatch.pem"',
	"CONFIG_MODULE_COMPRESS_ZSTD=y",
	"CONFIG_TCG_TPM=y",
	"CONFIG_TCG_TPM2_HMAC=y",
	"CONFIG_EROFS_FS=m",
	"CONFIG_FW_LOADER_COMPRESS_ZSTD=y",
	"CONFIG_EFI_STUB=y",
	"CONFIG_SECURITY_LOCKDOWN_LSM=y",
	"CONFIG_SECURITY_LOCKDOWN_LSM_EARLY=y",
	"CONFIG_LOCK_DOWN_KERNEL_FORCE_NONE=y",
	-- Locked down under Secure Boot only, and the machine's own keys
	-- accepted for modules (the patchset's options).
	"CONFIG_LOCK_DOWN_IN_EFI_SECURE_BOOT=y",
	"CONFIG_INTEGRITY_PLATFORM_KEYRING=y",
	"CONFIG_MODULE_SIG_PLATFORM_KEYRING=y",
	'CONFIG_EFI_SBAT_FILE="kernel.sbat"',
	"# CONFIG_FUNCTION_ERROR_INJECTION is not set",
	"# CONFIG_BLK_ERROR_INJECTION is not set",
	"CONFIG_I3C=m",
	"CONFIG_DW_I3C_MASTER=m",
	"CONFIG_MIPI_I3C_HCI_PCI=m",
	"CONFIG_REGMAP_I3C=m",
	"CONFIG_SECURITY_APPARMOR=y",
	'CONFIG_LSM="landlock,lockdown,yama,integrity,apparmor,bpf"',
	"CONFIG_SYSTEM_EXTRA_CERTIFICATE=y",
	"CONFIG_SYSTEM_EXTRA_CERTIFICATE_SIZE=8192",
	"CONFIG_LOAD_UEFI_KEYS=y",
	"CONFIG_INTEGRITY_MACHINE_KEYRING=y",
	"CONFIG_INIT_ON_ALLOC_DEFAULT_ON=y",
	"CONFIG_RANDOMIZE_KSTACK_OFFSET_DEFAULT=y",
	"CONFIG_KMALLOC_PARTITION_RANDOM=y",
	"# CONFIG_SLAB_MERGE_DEFAULT is not set",
	"CONFIG_BUG_ON_DATA_CORRUPTION=y",
	"CONFIG_UBSAN_BOUNDS=y",
	"CONFIG_LEGACY_VSYSCALL_NONE=y",
	"CONFIG_IOMMU_DEFAULT_DMA_STRICT=y",
	"# CONFIG_X86_X32_ABI is not set",
	"CONFIG_TRANSPARENT_HUGEPAGE_MADVISE=y",
	"CONFIG_RUST=y",
	'CONFIG_DEFAULT_HOSTNAME="parlex"',
	-- simpledrm in place of efifb and vesafb.
	"CONFIG_SYSFB_SIMPLEFB=y",
	"CONFIG_DRM_SIMPLEDRM=y",
	"# CONFIG_FB_EFI is not set",
	"# CONFIG_FB_VESA is not set",
}

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "nvidia-open" then
		-- All five modules, for this kernel (version magic), of
		-- nvidia_version, signed with the build's key and compressed.
		sh.run(
			[[
			ver="$(cat "$SRC/version")"
			D="$ROOT/usr/lib/modules/$ver/kernel/drivers/video"
			for m in nvidia nvidia-modeset nvidia-drm nvidia-uvm nvidia-peermem; do
				f="$D/$m.ko.zst"
				test -f "$f" || { echo "missing $m" >&2; exit 1; }
				modinfo -F vermagic "$f" | grep -q "^$ver "
				modinfo -F signer "$f" | grep -q 'Build time autogenerated kernel key'
			done
			test "$(modinfo -F version "$D/nvidia.ko.zst")" = "$NVVER"
			test -z "$(find "$ROOT" -name '*.ko' | head -1)"
		]],
			{ SRC = src, NVVER = nvidia_version }
		)
		return true
	end
	if sub == "virtualbox-host" then
		-- The three modules, for this kernel (version magic), of
		-- vbox_version, signed with the build's key and compressed;
		-- vboxnetflt and vboxnetadp depend on vboxdrv.
		sh.run(
			[[
			ver="$(cat "$SRC/version")"
			D="$ROOT/usr/lib/modules/$ver/kernel/misc"
			for m in vboxdrv vboxnetflt vboxnetadp; do
				f="$(find "$D" -name "$m.ko.zst" | head -1)"
				test -n "$f" || { echo "missing $m" >&2; exit 1; }
				modinfo -F vermagic "$f" | grep -q "^$ver "
				modinfo -F signer "$f" | grep -q 'Build time autogenerated kernel key'
			done
			drv="$(find "$D" -name vboxdrv.ko.zst)"
			modinfo -F version "$drv" | grep -q "^$VBVER "
			for m in vboxnetflt vboxnetadp; do
				modinfo -F depends "$(find "$D" -name "$m.ko.zst")" | tr , '\n' | grep -qx vboxdrv
			done
			test -z "$(find "$ROOT" -name '*.ko' | head -1)"
		]],
			{ SRC = src, VBVER = vbox_version }
		)
		return true
	end
	if sub == "zfs" then
		-- Both modules, for this kernel (version magic), of zfs_version,
		-- signed with the build's key and compressed; zfs depends on spl.
		sh.run(
			[[
			ver="$(cat "$SRC/version")"
			D="$ROOT/usr/lib/modules/$ver/extra"
			for m in spl zfs; do
				f="$(find "$D" -name "$m.ko.zst" | head -1)"
				test -n "$f" || { echo "missing $m" >&2; exit 1; }
				modinfo -F vermagic "$f" | grep -q "^$ver "
				modinfo -F signer "$f" | grep -q 'Build time autogenerated kernel key'
				modinfo -F version "$f" | grep -q "^$ZFSVER-"
			done
			modinfo -F depends "$(find "$D" -name zfs.ko.zst)" | tr , '\n' | grep -qx spl
			test -z "$(find "$ROOT" -name '*.ko' | head -1)"
		]],
			{ SRC = src, ZFSVER = zfs_version }
		)
		return true
	end
	if sub == "docs" then
		sh.run([[test -f "$ROOT/usr/share/doc/linux/index.rst"]])
		return true
	end
	if sub == "headers" then
		-- The staged headers build a trivial out-of-tree module, as DKMS
		-- would, whose version magic matches the kernel's.
		sh.run(
			[[
			ver="$(cat "$SRC/version")"
			B="$ROOT/usr/lib/modules/$ver/build"
			test -f "$B/Module.symvers"
			test -L "$ROOT/usr/src/linux"
			w="$(mktemp -d "$PWD/kmod-hello.XXXXXX")"
			cat > "$w/hello.c" <<'C'
#include <linux/module.h>
#include <linux/init.h>
static int __init hello_init(void) { return 0; }
static void __exit hello_exit(void) { }
module_init(hello_init);
module_exit(hello_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("Zoi headers test");
C
			echo 'obj-m := hello.o' > "$w/Kbuild"
			make -C "$B" M="$w" modules
			modinfo -F vermagic "$w/hello.ko" | grep -q "^$ver "
			rm -rf "$w"
		]],
			{ SRC = src }
		)
		return true
	end
	-- The staged kernel image: its embedded version, and its embedded
	-- configuration (extract-ikconfig) equal to the build's and holding
	-- the options above. The modules: all there, signed and zstd
	-- compressed, and their symbol dependencies resolving against the
	-- kernel (depmod -e with System.map, as the install-time depmod will
	-- compute them).
	sh.run(
		[[
		ver="$(cat "$SRC/version")"
		case "$ver" in "$UPSTREAM"-parlex.*) ;; *) echo "unexpected version $ver" >&2; exit 1 ;; esac
		M="$ROOT/usr/lib/modules/$ver"
		file -b "$M/vmlinuz" | grep -q "bzImage, version $ver "
		test "$(cat "$M/pkgbase")" = linux
		"$SRC/scripts/extract-ikconfig" "$M/vmlinuz" > ikconfig
		diff ikconfig "$SRC/.config"
		cmp "$M/config" "$SRC/.config"
		# A line each: one that is not set has spaces.
		printf '%s\n' "$EXPECTED" | while IFS= read -r opt; do
			grep -qxF -e "$opt" ikconfig || { echo "missing $opt" >&2; exit 1; }
		done
		rm ikconfig
		# The image's SBAT section, which holds the file as it is.
		grep -aqxF "$(tail -n 1 "$SRC/kernel.sbat")" "$M/vmlinuz"
		# The live patch certificate is built in.
		grep -aqF 'Parlex Linux live patch signing key' "$SRC/vmlinux"
		# The space reserved for a machine certificate, where
		# scripts/insert-sys-cert looks for it.
		grep -q ' system_extra_cert$' "$SRC/System.map"
		grep -q ' system_extra_cert_used$' "$SRC/System.map"
		n="$(find "$M/kernel" -name '*.ko.zst' | wc -l)"
		test "$n" -gt 3000
		test -z "$(find "$M/kernel" -name '*.ko' | head -1)"
		m="$(find "$M/kernel" -name 'erofs.ko.zst' | head -1)"
		test "$(modinfo -F sig_hashalgo "$m")" = sha512
		modinfo -F signer "$m" | grep -q 'Build time autogenerated kernel key'
		depmod -b "$ROOT/usr" -e -F "$SRC/System.map" -n "$ver" > /dev/null 2> depmod.err
		if [ -s depmod.err ]; then
			cat depmod.err >&2
			exit 1
		fi
		rm depmod.err
	]],
		{ SRC = src, UPSTREAM = upstream_ver, EXPECTED = table.concat(expected_config, "\n") }
	)
	return true
end
