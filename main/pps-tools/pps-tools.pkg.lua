local version = ZOI.VERSION or "1.0.3"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- GitHub's archive of the release tag; the hash matches Gentoo's Manifest,
-- Alpine Linux's APKBUILD and Fedora's sources file (SHA512), and Arch
-- Linux's PKGBUILD (BLAKE2b). Upstream signs nothing.
local sha512 =
	"0906180a95346f315e784c7e28e1b5efc2a70a76b7489337a5fc215d174eac37ba58bdc1bc96fe2a0f9083334ed96b9b09ade2a252652095bab7ced5504deeea"

-- The LinuxPPS user-space tools (pulse-per-second time sources) and the
-- RFC 2783 PPS API header, timepps.h, as Arch Linux builds them. gpsd
-- (@main/gpsd) builds its PPS support on the header. Split as Alpine
-- Linux:
--   main: ppstest, ppsctl, ppswatch, ppsldisc and ppsfind
--   dev:  sys/timepps.h

metadata({
	name = "pps-tools",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "LinuxPPS user-space tools",
	website = "https://github.com/redlab-i/pps-tools",
	git = "https://github.com/redlab-i/pps-tools",
	license = "GPL-2.0-or-later",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Rodolfo Giometti and the LinuxPPS project",
		website = "https://github.com/redlab-i/pps-tools",
	},
	sub_packages = { "main", "dev" },
	main_subs = { "main" },
	sub_bins = {
		main = { "ppstest", "ppsctl", "ppswatch", "ppsldisc", "ppsfind" },
		dev = {},
	},
	sub_provides = {
		main = {},
		dev = {},
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this
	-- one (scripts/gen-compat.py, from the published file lists).
	sub_compat = {
		main = {
			commands = { "ppstest" },
			hints = { dnf = "pps-tools", pacman = "pps-tools", apt = "pps-tools" },
		},
	},
	tags = { "c", "time", "pps", "tools" },
	sources = {
		{
			url = "https://github.com/redlab-i/pps-tools/archive/refs/tags/v" .. version .. ".tar.gz",
			name = "pps-tools-" .. version .. ".tar.gz",
			sha512 = sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/linux-api-headers",
					"zoi:@core/make",
				},
			},
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/bash",
					"zoi:@core/glibc",
				},
			},
			dev = {
				required = {
					"zoi:@core/linux-api-headers",
				},
			},
		},
	},
})

local src = "pps-tools-" .. version

function build()
	once.run("built", function()
		sh.run([[make -C "$SRC" LDLIBS=-lm]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"

	sh.run([[make -C "$SRC" LDLIBS=-lm DESTDIR="$ROOT/" install]], { SRC = src })
	if sub == "main" then
		files.remove({ "usr/include" })
	elseif sub == "dev" then
		files.keep({ "usr/include" })
	end

	zlicense(src .. "/COPYING")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local checks = {
		-- The staged tools run (no PPS device is needed for their usage
		-- output).
		main = [[
			test -x "$ROOT/usr/bin/ppsfind"
			"$ROOT/usr/bin/ppstest" 2>&1 | grep -qi 'usage'
			"$ROOT/usr/bin/ppsctl" 2>&1 | grep -qi 'usage'
			test ! -e "$ROOT/usr/include"
		]],
		-- The header compiles.
		dev = [[
			printf '#include <sys/timepps.h>\nint main(void) { pps_handle_t h; (void)h; return 0; }\n' > pps.c
			gcc -I"$ROOT/usr/include" -c pps.c -o pps.o
		]],
	}
	sh.run(checks[sub])
	return true
end
