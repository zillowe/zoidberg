local version = ZOI.VERSION or "1.2.12"
local autotools = REQUIRE("autotools")
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Matches Arch Linux's sha512sums for the same tarball.
local sha512 =
	"b2064eb32662662f422f6e7c71f503d82c68d7a7059c8197bdd61ee08735b3ee104c6a5f9e3451e81124634514b91fc89d05d33041d9c2bb0f55b3c2ac3271b1"
-- ALSA Release Team (Package Signing Key v1), listed by Arch Linux.
local signing_key = "F04DF50737AC1A884C4B3D718380596DA6E59C91"

-- Every ALSA plugin, as Arch Linux builds them (with Arch's patches in
-- patches/: PulseAudio's default device falls back to the sound card, and
-- the A52 encoder builds with FFmpeg 9), split as Rocky Linux splits
-- alsa-plugins, one sub-package for each plugin with its own dependencies:
--   main:          the plugins needing only alsa-lib: oss (OSS devices as
--                  ALSA ones), upmix and vdownmix, usb_stream (US-122L) and
--                  arcam_av (Arcam amplifiers as a mixer)
--   pulse:         pcm, ctl and conf plugins for a PulseAudio server
--   pulse-default: makes the PulseAudio server ALSA's default device (Arch
--                  Linux's pulseaudio-alsa; not for PipeWire systems, whose
--                  pipewire-alsa does the same)
--   jack:          pcm plugin for a JACK server
--   samplerate:    rate converters from libsamplerate
--   speex:         Speex rate converters and pcm preprocessor (speexdsp)
--   maemo:         Maemo DSP plugins (D-Bus); not enabled by default, as Arch
--                  Linux leaves them
--   avtp:          AAF, audio over AVTP (IEEE 1722) networks
--   a52:           A52 (AC-3) encoder for S/PDIF outputs (FFmpeg)
--   lavrate:       FFmpeg's resampler as a rate converter
-- Each plugin's configuration is in /usr/share/alsa/alsa.conf.d, enabled by
-- its link in /etc/alsa/conf.d, as upstream installs them.

metadata({
	name = "plugins",
	repo = "core/alsa",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Additional ALSA plugins: PulseAudio, JACK, rate converters, upmix, A52 and more",
	website = "https://www.alsa-project.org/",
	git = "https://github.com/alsa-project/alsa-plugins",
	-- As Rocky Linux: LGPL, samplerate GPL, the Speex resampler BSD.
	license = "GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-3-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Jaroslav Kysela, Takashi Iwai and the ALSA project",
		website = "https://www.alsa-project.org/",
	},
	sub_packages = {
		"main",
		"pulse",
		"pulse-default",
		"jack",
		"samplerate",
		"speex",
		"maemo",
		"avtp",
		"a52",
		"lavrate",
	},
	main_subs = { "main" },
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	tags = { "c", "library", "audio", "alsa", "sound" },
	sources = {
		{
			url = "https://www.alsa-project.org/files/pub/plugins/alsa-plugins-" .. version .. ".tar.bz2",
			sha512 = sha512,
			sig = ".sig",
			keys = { signing_key },
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/alsa/lib:dev",
					"zoi:@core/dbus",
					"zoi:@core/ffmpeg:dev",
					"zoi:@core/gcc",
					"zoi:@core/jack2:dev",
					"zoi:@core/libavtp:dev",
					"zoi:@core/libsamplerate:dev",
					"zoi:@core/make",
					"zoi:@core/pkgconf",
					"zoi:@core/pulseaudio:dev",
					"zoi:@core/speexdsp:dev",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
				},
			},
			pulse = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/pulseaudio:libs",
				},
			},
			["pulse-default"] = {
				required = {
					"zoi:@core/alsa/plugins:pulse",
				},
			},
			jack = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/jack2",
				},
			},
			samplerate = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/libsamplerate",
				},
			},
			speex = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/speexdsp",
				},
			},
			maemo = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/dbus",
					"zoi:@core/glibc",
				},
			},
			avtp = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/glibc",
					"zoi:@core/libavtp",
				},
			},
			a52 = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/glibc",
				},
			},
			lavrate = {
				required = {
					"zoi:@core/alsa/lib",
					"zoi:@core/ffmpeg:libs",
					"zoi:@core/glibc",
				},
			},
		},
	},
})

local src = "alsa-plugins-" .. version
local plugindir = "usr/lib/alsa-lib/libasound_module_"

-- Each sub-package's plugin modules (shell patterns) and configurations.
local parts = {
	main = {
		modules = { "ctl_oss", "pcm_oss", "pcm_upmix", "pcm_vdownmix", "pcm_usb_stream", "ctl_arcam_av" },
		confs = { "50-oss", "60-upmix", "60-vdownmix", "98-usb-stream", "50-arcam-av-ctl" },
	},
	pulse = {
		modules = { "conf_pulse", "ctl_pulse", "pcm_pulse" },
		confs = { "50-pulseaudio" },
		-- Enabled by pulse-default.
		shared = { "99-pulseaudio-default" },
	},
	jack = { modules = { "pcm_jack" }, confs = { "50-jack" } },
	samplerate = { modules = { "rate_samplerate*" }, confs = { "10-samplerate" } },
	speex = { modules = { "rate_speexrate*", "pcm_speex" }, confs = { "10-speexrate", "60-speex" } },
	-- Not enabled (as Arch Linux).
	maemo = { modules = { "ctl_dsp_ctl", "pcm_alsa_dsp" }, confs = {}, shared = { "98-maemo" } },
	avtp = { modules = { "pcm_aaf" }, confs = {} },
	a52 = { modules = { "pcm_a52" }, confs = { "60-a52-encoder" } },
	lavrate = { modules = { "rate_lavrate*" }, confs = { "10-rate-lav" } },
}

function prepare()
	once.run("prepared", function()
		-- Arch Linux's patches.
		sh.run(
			[[
			for p in "$PKGLUADIR"/patches/*.patch; do
				patch -d "$SRC" -Np1 -i "$p"
			done
		]],
			{ SRC = src }
		)
	end)
end

function build()
	once.run("built", function()
		-- As Rocky Linux: the system's speexdsp instead of a built-in copy;
		-- as Arch Linux and Rocky: the Maemo plugins.
		autotools.configure(src, {
			"--sysconfdir=/etc",
			"--disable-static",
			"--with-speex=lib",
			"--enable-maemo-plugin",
			"--enable-maemo-resource-manager",
		})
		autotools.as_needed(src)
		autotools.make(src)
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	-- Installed whole, then each sub-package keeps its plugins (as Rocky
	-- Linux's %files lists them); no libtool archives.
	autotools.install(src)
	files.remove({ "usr/lib/alsa-lib/*.la" })
	-- As Arch Linux: PulseAudio's default device is a configuration to
	-- enable (pulse-default), and the Maemo plugins are not enabled.
	sh.run([[
		mv "$ROOT/etc/alsa/conf.d/99-pulseaudio-default.conf.example" \
			"$ROOT/usr/share/alsa/alsa.conf.d/99-pulseaudio-default.conf"
		rm "$ROOT/etc/alsa/conf.d/98-maemo.conf"
	]])

	if sub == "pulse-default" then
		files.keep({ "usr/share/alsa/alsa.conf.d/99-pulseaudio-default.conf" })
		sh.run([[
			rm -r "$ROOT/usr"
			install -d "$ROOT/etc/alsa/conf.d"
			ln -s /usr/share/alsa/alsa.conf.d/99-pulseaudio-default.conf "$ROOT/etc/alsa/conf.d/"
		]])
	else
		local part = parts[sub]
		local keep = {}
		for _, module in ipairs(part.modules) do
			table.insert(keep, plugindir .. module .. ".so")
		end
		for _, conf in ipairs(part.confs) do
			table.insert(keep, "usr/share/alsa/alsa.conf.d/" .. conf .. ".conf")
			table.insert(keep, "etc/alsa/conf.d/" .. conf .. ".conf")
		end
		for _, conf in ipairs(part.shared or {}) do
			table.insert(keep, "usr/share/alsa/alsa.conf.d/" .. conf .. ".conf")
		end
		if sub == "main" then
			table.insert(keep, "usr/share/doc")
			sh.run(
				[[install -Dm644 "$SRC"/doc/README* "$SRC"/doc/*.txt -t "$ROOT/usr/share/doc/alsa-plugins"]],
				{ SRC = src }
			)
		end
		files.keep(keep)
	end

	zlicense(src .. "/COPYING")
	zlicense(src .. "/COPYING.GPL")
end

function test(args)
	local sub = (args and args.sub) or "main"
	if sub == "pulse-default" then
		sh.run([[test -L "$ROOT/etc/alsa/conf.d/99-pulseaudio-default.conf"]])
		return true
	end
	-- Each plugin module links (its libraries resolve) and exports an entry
	-- point alsa-lib opens it by: a versioned one (SND_DLSYM_BUILD_VERSION),
	-- or a rate converter's _snd_pcm_rate_*_open.
	sh.run(
		[[
		for so in "$ROOT"/usr/lib/alsa-lib/libasound_module_*.so; do
			test -L "$so" && continue
			nm -D --defined-only "$so" | awk '{ print $3 }' |
				grep -Eq '_dlsym_[a-z_]+_[0-9]+$|^_snd_pcm_rate_[a-z0-9_]+_open$' ||
				{ echo "$so: no ALSA entry point" >&2; exit 1; }
			if ldd "$so" | grep -F "not found"; then
				echo "$so: missing libraries" >&2
				exit 1
			fi
		done
	]]
	)
	return true
end
