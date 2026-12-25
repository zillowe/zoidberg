-- Version: an NVIDIA driver release. It MUST be the same as the version of
-- the kernel modules, @core/linux:nvidia-open (built from NVIDIA's
-- open-gpu-kernel-modules source of this release inside the kernel build,
-- so they are signed with the kernel's key): the driver's libraries refuse
-- to talk to modules of another version. Update this recipe and
-- nvidia_version in @core/linux together.
local version = ZOI.VERSION or "620.85.02"
local sh = REQUIRE("sh")
-- Repackaged upstream binary (Zoidberg guidelines, 3.4): NVIDIA's userspace
-- driver (OpenGL, EGL, Vulkan, VDPAU, CUDA, NVENC/NVDEC, OpenCL, nvidia-smi
-- and the rest) is proprietary and published only as binaries. The kernel
-- modules are free software and built from source in @core/linux instead.
--
-- NVIDIA's installer for the release (NVIDIA-Linux-<arch>-<version>.run),
-- pinned by the sha512 in Arch Linux's nvidia-utils PKGBUILD for this
-- version (one per architecture; only amd64 is enabled for now). NVIDIA
-- signs nothing.
local run_sha512 = {
	x86_64 = "0148ef73ba6a8acb5da61270df610477fa529b875e096dcca291b2a98bb2faeb6bd6eb919ef12a3fb0cbf03af7aaf1de462086c1525bb7d0884900e5c1431072",
	aarch64 = "141ce82c8ff7ea7dd89a74d9c7d17779fbbfad592e7415095daec6bc1b5b39b5868ff2f97b6ed5c00ecfb303ba196b258471443e4b3d001c10241094076da1dd",
}
-- NVIDIA's architecture names.
local carch = ({ amd64 = "x86_64", arm64 = "aarch64" })[SYSTEM.ARCH] or "x86_64"
local pkg = "NVIDIA-Linux-" .. carch .. "-" .. version
--
-- Redistributable: the NVIDIA Software License's Linux/FreeBSD exception
-- (section 2.1.2) lets the driver be "copied and redistributed, provided
-- that the binary files thereof are not modified in any way"; Arch Linux,
-- Debian (non-free) and others ship it. Nothing is stripped (debug.strip is
-- off) and Zoi relocates only files in the package store, never /usr, so
-- the binaries are staged byte for byte.
--
-- Installed as Arch Linux installs nvidia-utils and opencl-nvidia (the
-- files listed in NVIDIA's installedcomponents.html, in their FHS places),
-- with Arch Linux's support files in files/ (checked against the sha512
-- values in its PKGBUILD): the X OutputClass, the nvidia-persistenced user,
-- the udev rule that creates the device nodes, the modprobe.d file
-- (nouveau and nova blacklisted, the modules' load order, NVreg options)
-- and the systemd sleep overrides. Arch Linux's install script only
-- migrates upgrades from drivers before 595, which Zoi never had. The X
-- driver and GLX module are installed as in Arch Linux; Parlex has no Xorg
-- server, so they serve only a server installed from elsewhere. Split as
-- Arch Linux splits it (its package names in brackets):
--   main:   the driver's libraries, tools, firmware and services
--           [nvidia-utils]
--   opencl: the OpenCL ICD [opencl-nvidia]
-- The modules' source (Arch Linux's nvidia-open-dkms) is not packaged: the
-- modules come prebuilt and signed from @core/linux:nvidia-open.

metadata({
	name = "nvidia-utils",
	repo = "extra",
	version = version,
	revision = "1",
	-- NVIDIA's binaries, byte for byte (the licence forbids modifying
	-- them).
	debug = { strip = false },
	description = "NVIDIA driver userspace: OpenGL, EGL, Vulkan, VDPAU, CUDA, NVENC/NVDEC, OpenCL and tools",
	website = "https://www.nvidia.com/",
	license = "LicenseRef-NVIDIA-Driver-License-Agreement",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "NVIDIA Corporation",
		website = "https://www.nvidia.com/",
	},
	sub_packages = { "main", "opencl" },
	main_subs = { "main" },
	sub_bins = {
		main = {
			"nvidia-smi",
			"nvidia-xconfig",
			"nvidia-debugdump",
			"nvidia-bug-report.sh",
			"nvidia-cuda-mps-control",
			"nvidia-cuda-mps-server",
			"nvidia-modprobe",
			"nvidia-persistenced",
			"nvidia-powerd",
			"nvidia-ngx-updater",
			"nvidia-pcc",
			"nvidia-sleep.sh",
		},
		opencl = {},
	},
	sub_provides = {
		main = {
			"vulkan-driver",
			"opengl-driver",
			"libcuda.so",
			"libnvidia-ml.so",
			"libnvidia-encode.so",
			"libnvcuvid.so",
			"libGLX_nvidia.so",
			"libEGL_nvidia.so",
		},
		opencl = { "opencl-driver", "libnvidia-opencl.so" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "pre-compiled" },
	zoios = true,
	sub_compat = {
		main = {
			commands = { "nvidia-smi" },
			hints = { dnf = "xorg-x11-drv-nvidia", pacman = "nvidia-utils", apt = "nvidia-driver" },
		},
	},
	tags = { "driver", "gpu", "nvidia", "opengl", "vulkan", "cuda", "proprietary" },
	sources = {
		{
			url = "https://download.nvidia.com/XFree86/Linux-" .. carch .. "/" .. version .. "/" .. pkg .. ".run",
			sha512 = run_sha512[carch],
			extract = false,
		},
	},
})

dependencies({
	build = {
		types = {
			["pre-compiled"] = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/binutils",
					"zoi:@core/bzip2",
					"zoi:@core/coreutils",
					"zoi:@core/findutils",
					"zoi:@core/grep",
					"zoi:@core/sed",
					"zoi:@core/tar",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				-- As Arch Linux: GLVND dispatches to the vendor libraries,
				-- and the EGL external platforms NVIDIA's EGL loads for
				-- Wayland (both generations), GBM and X11.
				required = {
					"zoi:@core/gcc:libgcc",
					"zoi:@core/glibc",
					"zoi:@main/egl-gbm",
					"zoi:@main/egl-wayland",
					"zoi:@main/egl-wayland2",
					"zoi:@main/egl-x11",
					"zoi:@main/libglvnd",
				},
				optional = {
					-- Same version as this package (see the top).
					"zoi:@core/linux:nvidia-open: the kernel modules (same driver version)",
					"zoi:@main/nvidia-settings: the configuration tool",
					"zoi:@extra/nvidia-utils:opencl: OpenCL support",
				},
			},
			opencl = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/ocl-icd",
					"zoi:@core/zlib",
					"zoi:@extra/nvidia-utils",
				},
				optional = {
					"zoi:@core/opencl-headers: headers for OpenCL development",
				},
			},
		},
	},
})

-- Every shell step gets the version, NVIDIA's architecture name and the
-- extracted installer's directory.
local env = { VER = version, CARCH = carch, PKG = pkg }

function prepare()
	sh.run(
		[[
		sh "$PKG.run" --extract-only
		cd "$PKG"
		tar -xjf nvidia-persistenced-init.tar.bz2
	]],
		env
	)
end

-- Arch Linux's create_links: for every library, links named after its
-- soname and its unversioned name (the X modules excepted).
local create_links = [==[
		find "$ROOT" -type f -name '*.so*' ! -path '*xorg/*' -print0 | while IFS= read -r -d '' lib; do
			soname="$(dirname "$lib")/$(readelf -d "$lib" | sed -n -E 's/.*\(SONAME\).*\[(.*)\]/\1/p')"
			base="$(echo "$soname" | sed -r 's/(.*)\.so.*/\1.so/')"
			[ -e "$soname" ] || ln -s "$(basename "$lib")" "$soname"
			[ -e "$base" ] || ln -s "$(basename "$soname")" "$base"
		done
]==]

function package(args)
	local sub = (args and args.sub) or "main"

	if sub == "opencl" then
		sh.run(
			[==[
		cd "$PKG"
		install -Dm644 nvidia.icd "$ROOT/etc/OpenCL/vendors/nvidia.icd"
		install -Dm755 "libnvidia-opencl.so.$VER" "$ROOT/usr/lib/libnvidia-opencl.so.$VER"
]==] .. create_links,
			env
		)
		zlicense(pkg .. "/LICENSE")
		return
	end

	sh.run(
		[==[
		cd "$PKG"
		# Arch Linux's package_nvidia-utils, file for file.
		# X driver
		install -Dm755 nvidia_drv.so "$ROOT/usr/lib/xorg/modules/drivers/nvidia_drv.so"

		# Wayland/GBM
		mkdir -p "$ROOT/usr/lib/gbm"
		ln -sr "$ROOT/usr/lib/libnvidia-allocator.so.$VER" "$ROOT/usr/lib/gbm/nvidia-drm_gbm.so"

		# firmware
		install -Dm644 -t "$ROOT/usr/lib/firmware/nvidia/$VER/" firmware/*.bin

		# GLX extension module for X
		install -Dm755 "libglxserver_nvidia.so.$VER" "$ROOT/usr/lib/nvidia/xorg/libglxserver_nvidia.so.$VER"
		# Ensure that X finds glx
		ln -s "libglxserver_nvidia.so.$VER" "$ROOT/usr/lib/nvidia/xorg/libglxserver_nvidia.so.1"
		ln -s "libglxserver_nvidia.so.$VER" "$ROOT/usr/lib/nvidia/xorg/libglxserver_nvidia.so"

		install -Dm755 "libGLX_nvidia.so.$VER" "$ROOT/usr/lib/libGLX_nvidia.so.$VER"

		# OpenGL libraries
		install -Dm755 "libEGL_nvidia.so.$VER" "$ROOT/usr/lib/libEGL_nvidia.so.$VER"
		install -Dm755 "libGLESv1_CM_nvidia.so.$VER" "$ROOT/usr/lib/libGLESv1_CM_nvidia.so.$VER"
		install -Dm755 "libGLESv2_nvidia.so.$VER" "$ROOT/usr/lib/libGLESv2_nvidia.so.$VER"
		install -Dm644 "10_nvidia.json" "$ROOT/usr/share/glvnd/egl_vendor.d/10_nvidia.json"

		# OpenGL core library
		install -Dm755 "libnvidia-glcore.so.$VER" "$ROOT/usr/lib/libnvidia-glcore.so.$VER"
		install -Dm755 "libnvidia-eglcore.so.$VER" "$ROOT/usr/lib/libnvidia-eglcore.so.$VER"
		install -Dm755 "libnvidia-glsi.so.$VER" "$ROOT/usr/lib/libnvidia-glsi.so.$VER"

		# misc
		install -Dm755 "libnvidia-api.so.1" "$ROOT/usr/lib/libnvidia-api.so.1"
		install -Dm755 "libnvidia-fbc.so.$VER" "$ROOT/usr/lib/libnvidia-fbc.so.$VER"
		install -Dm755 "libnvidia-encode.so.$VER" "$ROOT/usr/lib/libnvidia-encode.so.$VER"
		install -Dm755 "libnvidia-cfg.so.$VER" "$ROOT/usr/lib/libnvidia-cfg.so.$VER"
		install -Dm755 "libnvidia-ml.so.$VER" "$ROOT/usr/lib/libnvidia-ml.so.$VER"
		install -Dm755 "libnvidia-fmdrv.so.$VER" "$ROOT/usr/lib/libnvidia-fmdrv.so.$VER"
		install -Dm755 "libnvidia-imex.so.$VER" "$ROOT/usr/lib/libnvidia-imex.so.$VER"
		install -Dm755 "libnvidia-glvkspirv.so.$VER" "$ROOT/usr/lib/libnvidia-glvkspirv.so.$VER"
		install -Dm755 "libnvidia-allocator.so.$VER" "$ROOT/usr/lib/libnvidia-allocator.so.$VER"
		install -Dm755 "libnvidia-gpucomp.so.$VER" "$ROOT/usr/lib/libnvidia-gpucomp.so.$VER"

		# Vulkan ICD
		install -Dm644 "nvidia_icd.json" "$ROOT/usr/share/vulkan/icd.d/nvidia_icd.json"
		install -Dm644 "nvidia_layers.json" "$ROOT/usr/share/vulkan/implicit_layer.d/nvidia_layers.json"

		# VulkanSC
		install -D -m755 nvidia-pcc -t "$ROOT/usr/bin"
		install -D -m755 "libnvidia-vksc-core.so.$VER" -t "$ROOT/usr/lib"
		install -D -m644 nvidia_icd_vksc.json -t "$ROOT/usr/share/vulkansc/icd.d"

		# VDPAU
		install -Dm755 "libvdpau_nvidia.so.$VER" "$ROOT/usr/lib/vdpau/libvdpau_nvidia.so.$VER"

		# nvidia-tls library
		install -Dm755 "libnvidia-tls.so.$VER" "$ROOT/usr/lib/libnvidia-tls.so.$VER"

		# CUDA
		install -Dm755 "libcuda.so.$VER" "$ROOT/usr/lib/libcuda.so.$VER"
		install -Dm755 "libnvcuvid.so.$VER" "$ROOT/usr/lib/libnvcuvid.so.$VER"
		install -Dm755 "libcudadebugger.so.$VER" "$ROOT/usr/lib/libcudadebugger.so.$VER"

		# NVVM Compiler library loaded by the CUDA driver to do JIT link-time-optimization
		install -Dm644 "libnvidia-nvvm.so.$VER" "$ROOT/usr/lib/libnvidia-nvvm.so.$VER"
		install -Dm755 "libnvidia-nvvm70.so.4" "$ROOT/usr/lib/libnvidia-nvvm70.so.4"

		# PTX JIT Compiler (Parallel Thread Execution (PTX) is a pseudo-assembly language for CUDA)
		install -Dm755 "libnvidia-ptxjitcompiler.so.$VER" "$ROOT/usr/lib/libnvidia-ptxjitcompiler.so.$VER"

		# raytracing
		install -Dm755 "nvoptix.bin" "$ROOT/usr/share/nvidia/nvoptix.bin"
		install -Dm755 "libnvoptix.so.$VER" "$ROOT/usr/lib/libnvoptix.so.$VER"
		install -Dm755 "libnvidia-rtcore.so.$VER" "$ROOT/usr/lib/libnvidia-rtcore.so.$VER"

		# NGX
		install -Dm755 nvidia-ngx-updater "$ROOT/usr/bin/nvidia-ngx-updater"
		install -Dm755 "libnvidia-ngx.so.$VER" "$ROOT/usr/lib/libnvidia-ngx.so.$VER"
		install -Dm755 libnvidia-ngx-builtin-dlssd.so.* -t "$ROOT/usr/lib"
		if [ "$CARCH" = x86_64 ]; then
		  install -Dm755 _nvngx.dll "$ROOT/usr/lib/nvidia/wine/_nvngx.dll"
		  install -Dm755 nvngx.dll "$ROOT/usr/lib/nvidia/wine/nvngx.dll"
		  install -Dm755 nvngx_dlssg.dll "$ROOT/usr/lib/nvidia/wine/nvngx_dlssg.dll"
		  install -Dm755 nvngx_update.exe "$ROOT/usr/lib/nvidia/wine/nvngx_update.exe"
		  # nvidia-installer flattens this to wine/, while _nvngx.dll refers to ngx-builtins
		  install -Dm755 ngx-builtins/nvngx_dlssd.dll "$ROOT/usr/lib/nvidia/wine/nvngx_dlssd.dll"
		  install -d "$ROOT/usr/lib/nvidia/wine/ngx-builtins"
		  ln -s ../nvngx_dlssd.dll "$ROOT/usr/lib/nvidia/wine/ngx-builtins/nvngx_dlssd.dll"
		fi

		# Optical flow
		install -Dm755 "libnvidia-opticalflow.so.$VER" "$ROOT/usr/lib/libnvidia-opticalflow.so.$VER"

		if [ "$CARCH" = x86_64 ]; then
		  # Cryptography library wrapper
		  install -Dm755 "libnvidia-pkcs11.so.$VER" "$ROOT/usr/lib/libnvidia-pkcs11.so.$VER"
		  install -Dm755 "libnvidia-pkcs11-openssl3.so.$VER" "$ROOT/usr/lib/libnvidia-pkcs11-openssl3.so.$VER"
		fi

		# Sandboxhelper
		install -Dm755 "libnvidia-sandboxutils.so.$VER" "$ROOT/usr/lib/libnvidia-sandboxutils.so.$VER"

		# Present Helper
		install -Dm755 "libnvidia-present.so.$VER" "$ROOT/usr/lib/libnvidia-present.so.$VER"

		# https://github.com/microsoft/TileIR
		install -Dm755 "libnvidia-tileiras.so.$VER" "$ROOT/usr/lib/libnvidia-tileiras.so.$VER"

		# Debug
		install -Dm755 nvidia-debugdump "$ROOT/usr/bin/nvidia-debugdump"

		# nvidia-xconfig
		install -Dm755 nvidia-xconfig "$ROOT/usr/bin/nvidia-xconfig"
		install -Dm644 nvidia-xconfig.1.gz "$ROOT/usr/share/man/man1/nvidia-xconfig.1.gz"

		# nvidia-bug-report
		install -Dm755 nvidia-bug-report.sh "$ROOT/usr/bin/nvidia-bug-report.sh"

		# nvidia-smi
		install -Dm755 nvidia-smi "$ROOT/usr/bin/nvidia-smi"
		install -Dm644 nvidia-smi.1.gz "$ROOT/usr/share/man/man1/nvidia-smi.1.gz"

		# nvidia-cuda-mps
		install -Dm755 nvidia-cuda-mps-server "$ROOT/usr/bin/nvidia-cuda-mps-server"
		install -Dm755 nvidia-cuda-mps-control "$ROOT/usr/bin/nvidia-cuda-mps-control"
		install -Dm644 nvidia-cuda-mps-control.1.gz "$ROOT/usr/share/man/man1/nvidia-cuda-mps-control.1.gz"

		# nvidia-modprobe
		# This should be removed if nvidia fixed their uvm module!
		install -Dm4755 nvidia-modprobe "$ROOT/usr/bin/nvidia-modprobe"
		install -Dm644 nvidia-modprobe.1.gz "$ROOT/usr/share/man/man1/nvidia-modprobe.1.gz"

		# nvidia-persistenced
		install -Dm755 nvidia-persistenced "$ROOT/usr/bin/nvidia-persistenced"
		install -Dm644 nvidia-persistenced.1.gz "$ROOT/usr/share/man/man1/nvidia-persistenced.1.gz"
		install -Dm644 nvidia-persistenced-init/systemd/nvidia-persistenced.service.template "$ROOT/usr/lib/systemd/system/nvidia-persistenced.service"
		sed -i 's/__USER__/nvidia-persistenced/' "$ROOT/usr/lib/systemd/system/nvidia-persistenced.service"

		# application profiles
		install -Dm644 "nvidia-application-profiles-$VER-rc" "$ROOT/usr/share/nvidia/nvidia-application-profiles-$VER-rc"
		install -Dm644 "nvidia-application-profiles-$VER-key-documentation" "$ROOT/usr/share/nvidia/nvidia-application-profiles-$VER-key-documentation"

		install -Dm644 README.txt "$ROOT/usr/share/doc/nvidia/README"
		install -Dm644 NVIDIA_Changelog "$ROOT/usr/share/doc/nvidia/NVIDIA_Changelog"
		cp -r html "$ROOT/usr/share/doc/nvidia/"
		ln -s nvidia "$ROOT/usr/share/doc/nvidia-utils"

		# new power management support
		install -Dm644 systemd/system/*.service -t "$ROOT/usr/lib/systemd/system"
		install -Dm755 systemd/system-sleep/nvidia "$ROOT/usr/lib/systemd/system-sleep/nvidia"
		install -Dm755 systemd/nvidia-sleep.sh "$ROOT/usr/bin/nvidia-sleep.sh"
		install -Dm755 nvidia-powerd "$ROOT/usr/bin/nvidia-powerd"
		install -Dm644 dlsnetparams.csv "$ROOT/usr/share/nvidia/nvidia-powerd/dlsnetparams.csv"
		install -Dm644 nvidia-dbus.conf "$ROOT/usr/share/dbus-1/system.d/nvidia-dbus.conf"
		install -Dm644 "$PKGLUADIR/files/systemd-homed-override.conf" "$ROOT/usr/lib/systemd/system/systemd-homed.service.d/10-nvidia-no-freeze-session.conf"
		install -Dm644 "$PKGLUADIR/files/systemd-suspend-override.conf" "$ROOT/usr/lib/systemd/system/systemd-suspend.service.d/10-nvidia-no-freeze-session.conf"
		install -Dm644 "$PKGLUADIR/files/systemd-suspend-override.conf" "$ROOT/usr/lib/systemd/system/systemd-suspend-then-hibernate.service.d/10-nvidia-no-freeze-session.conf"
		install -Dm644 "$PKGLUADIR/files/systemd-suspend-override.conf" "$ROOT/usr/lib/systemd/system/systemd-hibernate.service.d/10-nvidia-no-freeze-session.conf"
		install -Dm644 "$PKGLUADIR/files/systemd-suspend-override.conf" "$ROOT/usr/lib/systemd/system/systemd-hybrid-sleep.service.d/10-nvidia-no-freeze-session.conf"

		# distro specific files must be installed in /usr/share/X11/xorg.conf.d
		install -Dm644 "$PKGLUADIR/files/nvidia-drm-outputclass.conf" "$ROOT/usr/share/X11/xorg.conf.d/10-nvidia-drm-outputclass.conf"

		install -Dm644 "$PKGLUADIR/files/nvidia-utils.sysusers" "$ROOT/usr/lib/sysusers.d/nvidia-utils.conf"

		install -Dm644 "$PKGLUADIR/files/nvidia.rules" "$ROOT"/usr/lib/udev/rules.d/60-nvidia.rules

		# Enable kernel suspend notifiers for open modules and override TemporaryFilePath
		# from default /tmp to /var/tmp
		install -Dm644 "$PKGLUADIR/files/nvidia-utils.conf" "$ROOT/usr/lib/modprobe.d/nvidia-utils.conf"

		# Lists NVIDIA driver files for container runtimes like nvidia-container-toolkit
		install -Dm644 sandboxutils-filelist.json "$ROOT/usr/share/nvidia/files.d/sandboxutils-filelist.json"
]==] .. create_links,
		env
	)
	zlicense(pkg .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The GLVND vendor libraries and their descriptions, the Vulkan
		-- ICD, CUDA, NVENC and NVML with their soname links, the GSP
		-- firmware for this version, nvidia-smi (which runs without a GPU
		-- and reports that it found none) and the support files; nothing
		-- was modified (the libraries still carry the version they were
		-- built as).
		main = [[
			L="$ROOT/usr/lib"
			for lib in libGLX_nvidia.so.0 libEGL_nvidia.so.0 libcuda.so.1 libnvidia-encode.so.1 \
				libnvidia-ml.so.1 libnvcuvid.so.1 vdpau/libvdpau_nvidia.so.1; do
				test -e "$L/$lib" || { echo "missing $lib" >&2; exit 1; }
			done
			nm -D --defined-only "$L/libcuda.so.$VER" | grep -q ' cuInit$'
			grep -q "libEGL_nvidia.so.0" "$ROOT/usr/share/glvnd/egl_vendor.d/10_nvidia.json"
			grep -q "libGLX_nvidia.so.0" "$ROOT/usr/share/vulkan/icd.d/nvidia_icd.json"
			ls "$L/firmware/nvidia/$VER"/gsp_*.bin > /dev/null
			test -L "$L/gbm/nvidia-drm_gbm.so"
			test -f "$L/modprobe.d/nvidia-utils.conf"
			test -f "$L/udev/rules.d/60-nvidia.rules"
			test -f "$L/sysusers.d/nvidia-utils.conf"
			test -u "$ROOT/usr/bin/nvidia-modprobe"
			grep -q -- '--user nvidia-persistenced' "$L/systemd/system/nvidia-persistenced.service"
			out="$(LD_LIBRARY_PATH="$L" "$ROOT/usr/bin/nvidia-smi" 2>&1 || true)"
			echo "$out"
			# Its own message that there is no driver or GPU, not the
			# loader's about a missing library.
			echo "$out" | grep -Eq 'NVIDIA-SMI has failed|NVML|No devices were found'
			cmp "$PKG/libcuda.so.$VER" "$L/libcuda.so.$VER"
		]],
		opencl = [[
			test -f "$ROOT/etc/OpenCL/vendors/nvidia.icd"
			test -e "$ROOT/usr/lib/libnvidia-opencl.so.1"
			nm -D --defined-only "$ROOT/usr/lib/libnvidia-opencl.so.$VER" | grep -q ' clGetPlatformInfo$\| clIcdGetPlatformIDsKHR$'
		]],
	}
	if checks[sub] then
		sh.run(checks[sub], env)
	end
	return true
end
