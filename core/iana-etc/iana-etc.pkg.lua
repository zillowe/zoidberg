local version = ZOI.VERSION or "2026.12.06"
local sh = REQUIRE("sh")
local ports_xml = "service-names-port-numbers-2026.12.01.xml"
local protocols_xml = "protocol-numbers-2026.10.13.xml"
local ports_sha512 =
	"c90e4343a1daa1e2a7d8e19c91839d6033e378052f22b1468ba5a4a4466ec3aebe202f1fd12209b7f61167d6326ea016ce3af31f30d18df562dab15afb5c90df"
local protocols_sha512 =
	"e8fcdbe8eda9ea338d5ca558f97d6b739e18b9e47e38805126adbbfab7609e02bc5f5371f3888fbd425a3d189cc34f139be80ab85934ed6d70c10a98a8fbde3e"

metadata({
	name = "iana-etc",
	repo = "core",
	version = version,
	revision = "2",
	description = "/etc/protocols and /etc/services provided by IANA",
	website = "https://www.iana.org/protocols",
	git = "https://gitlab.com/zillowe/zillowex/parlex/linux/iana-etc.git",
	-- As Arch Linux (custom:none): IANA states the data is ineligible for
	-- copyright (files/license-from-upstream).
	license = "LicenseRef-none",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	backup = {
		"${usrroot}/etc/protocols",
		"${usrroot}/etc/services",
	},
	tags = { "data", "networking" },
	sources = {
		{
			url = "https://gitlab.com/zillowe/zillowex/parlex/linux/iana-etc/-/releases/v"
				.. version
				.. "/downloads/"
				.. ports_xml,
			sha512 = ports_sha512,
		},
		{
			url = "https://gitlab.com/zillowe/zillowex/parlex/linux/iana-etc/-/releases/v"
				.. version
				.. "/downloads/"
				.. protocols_xml,
			sha512 = protocols_sha512,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = { "zoi:@core/gawk" },
			},
		},
	},
})

local opts = {
	check = true,
	env = {
		VER = version,
		PORTS = ports_xml,
		PROTOCOLS = protocols_xml,
	},
}

function build()
	cmd(
		[[
		gawk -F"[<>]" '
			BEGIN { print "# Full data: /usr/share/iana-etc/protocol-numbers.iana\n" }
			(/<record/) { v=n="" }
			(/<value/) { v=$3 }
			(/<name/ && $3!~/ /) { n=$3 }
			(/<\/record/ && n && v!="") { printf "%-12s %3i %s\n", tolower(n),v,n }
		' "$PROTOCOLS" > protocols
		gawk -F"[<>]" '
			BEGIN { print "# Full data: /usr/share/iana-etc/port-numbers.iana\n" }
			(/<record/) { n=u=p=c="" }
			(/<name/ && !/\(/) { n=$3 }
			(/<number/) { u=$3 }
			(/<protocol/) { p=$3 }
			(/Unassigned/ || /Reserved/ || /historic/) { c=1 }
			(/<\/record/ && n && u && p && !c) { printf "%-15s %5i/%s\n", n,u,p }
		' "$PORTS" > services
		test -s protocols
		test -s services
	]],
		opts
	)
end

function package()
	zcp(ports_xml, "${usrroot}/usr/share/iana-etc/port-numbers.iana")
	zcp(protocols_xml, "${usrroot}/usr/share/iana-etc/protocol-numbers.iana")
	zcp("protocols", "${usrroot}/etc/protocols")
	zcp("services", "${usrroot}/etc/services")

	zlicense("${pkgluadir}/files/license-from-upstream")
end

function test()
	-- The staged files: well-known entries in both, as glibc's getent
	-- reads them (name, number[/protocol]), and the full IANA data.
	sh.run([[
		p="$ROOT/etc/protocols"
		s="$ROOT/etc/services"
		grep -Eq '^tcp +6 TCP$' "$p"
		grep -Eq '^udp +17 UDP$' "$p"
		grep -Eq '^ssh +22/tcp$' "$s"
		grep -Eq '^https +443/udp$' "$s"
		test "$(grep -c '/tcp$' "$s")" -gt 5000
		if awk '!/^#/ && NF && $2 !~ /^[0-9]+\/(tcp|udp|sctp|dccp)$/ { bad = 1 } END { exit !bad }' "$s"; then
			echo "malformed line in services" >&2
			exit 1
		fi
		grep -q '<registry' "$ROOT/usr/share/iana-etc/port-numbers.iana"
	]])
	return true
end
