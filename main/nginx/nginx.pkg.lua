local version = ZOI.VERSION or "1.30.9"
local files = REQUIRE("files")
local once = REQUIRE("once")
local sh = REQUIRE("sh")
-- Upstream's release tarball of the stable branch, checked against its
-- signature by Roman Arutyunyan (Sergey Kandaurov signs others; Arch Linux
-- lists both keys). The sha512 matches Fedora's sources, Gentoo's Manifest
-- and Alpine Linux's APKBUILD.
local sha512 =
	"f628b23c97bc1ded073721db7c9d544dfd76046cd732a4b33386e378c62bbe9cc4b658be8af5f791324605663c61698ca924d683dcd13cb93e52aa6cb694973f"
local signing_keys = {
	"43387825DDB1BB97EC36BA5D007C8D7C15D87369",
	"D6786CE303D9A9022998DC6CC8464D549AF75C0A",
}

-- nginx, a web server, reverse proxy and load balancer, as Arch Linux builds
-- it: HTTP/2, HTTP/3 and TLS (OpenSSL), files in /etc/nginx and
-- /usr/share/nginx, and workers that run as the user http, as those of
-- @main/apache. Modules with uses or libraries of their own are apart, each
-- loaded by a file in /etc/nginx/modules.d:
--   main:         the server
--   stream:       forwarding TCP and UDP
--   mail:         IMAP, POP3 and SMTP proxy
--   image-filter: scaling and cropping images (gd)
--   xslt:         transforming XML
-- Left off: the GeoIP module (its library and data ended in 2022) and the
-- Perl module. nginx.service, off until enabled, is sandboxed (files/).

metadata({
	name = "nginx",
	repo = "main",
	version = version,
	revision = "1",
	debug = { sub_package = true },
	description = "Lightweight HTTP server and reverse proxy",
	website = "https://nginx.org/",
	git = "https://github.com/nginx/nginx",
	license = "BSD-2-Clause",
	maintainer = {
		name = "Zillowe Foundation",
		website = "https://zillowe.qzz.io",
		email = "contact@zillowe.qzz.io",
	},
	author = {
		name = "Igor Sysoev, Nginx, Inc. and the nginx contributors",
		website = "https://nginx.org/",
	},
	sub_packages = { "main", "stream", "mail", "image-filter", "xslt" },
	main_subs = { "main" },
	sub_bins = {
		main = { "nginx" },
		stream = {},
		mail = {},
		["image-filter"] = {},
		xslt = {},
	},
	sub_backup = {
		main = {
			"${usrroot}/etc/logrotate.d/nginx",
			"${usrroot}/etc/nginx/fastcgi.conf",
			"${usrroot}/etc/nginx/fastcgi_params",
			"${usrroot}/etc/nginx/koi-utf",
			"${usrroot}/etc/nginx/koi-win",
			"${usrroot}/etc/nginx/nginx.conf",
			"${usrroot}/etc/nginx/scgi_params",
			"${usrroot}/etc/nginx/uwsgi_params",
			"${usrroot}/etc/nginx/win-utf",
		},
		stream = { "${usrroot}/etc/nginx/modules.d/10-stream.conf" },
		mail = { "${usrroot}/etc/nginx/modules.d/20-mail.conf" },
		["image-filter"] = { "${usrroot}/etc/nginx/modules.d/20-image-filter.conf" },
		xslt = { "${usrroot}/etc/nginx/modules.d/20-xslt.conf" },
	},
	scope = "system",
	scopes = { "system" },
	platforms = { "linux-amd64" },
	types = { "source" },
	zoios = true,
	-- On other systems the host's own package stands in for this one.
	sub_compat = {
		main = {
			commands = { "nginx" },
			hints = { dnf = "nginx", pacman = "nginx", apt = "nginx" },
		},
	},
	tags = { "c", "http", "server", "daemon", "proxy" },
	sources = {
		{
			url = "https://nginx.org/download/nginx-" .. version .. ".tar.gz",
			sha512 = sha512,
			sig = ".asc",
			keys = signing_keys,
		},
	},
})

dependencies({
	build = {
		types = {
			source = {
				required = {
					"zoi:@core/gcc",
					"zoi:@core/gd",
					"zoi:@core/libxcrypt",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@core/make",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/pkgconf",
					"zoi:@core/zlib",
				},
			},
		},
	},
	test = {
		required = {
			"zoi:@core/curl",
		},
	},
	runtime = {
		sub_packages = {
			main = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxcrypt",
					"zoi:@core/openssl",
					"zoi:@core/pcre2",
					"zoi:@core/zlib",
					-- /etc/nginx/mime.types, as Arch Linux
					"zoi:@main/mailcap",
				},
				optional = {
					"zoi:@core/logrotate: keeps the logs small",
					"zoi:@main/nginx:image-filter: scaling images",
					"zoi:@main/nginx:mail: IMAP, POP3 and SMTP proxy",
					"zoi:@main/nginx:stream: forwarding TCP and UDP",
					"zoi:@main/nginx:xslt: transforming XML",
				},
			},
			stream = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/nginx",
				},
			},
			mail = {
				required = {
					"zoi:@core/glibc",
					"zoi:@main/nginx",
				},
			},
			["image-filter"] = {
				required = {
					"zoi:@core/gd",
					"zoi:@core/glibc",
					"zoi:@main/nginx",
				},
			},
			xslt = {
				required = {
					"zoi:@core/glibc",
					"zoi:@core/libxml2",
					"zoi:@core/libxslt",
					"zoi:@main/nginx",
				},
			},
		},
	},
})

service({
	units = {
		systemd = { "nginx.service" },
	},
})

local src = "nginx-" .. version
local module_dir = "usr/lib/nginx/modules/"
-- The dynamic modules, by sub-package, and when they are loaded: modules
-- that build on another one come after it.
local modules = {
	stream = { file = "ngx_stream_module.so", conf = "10-stream.conf" },
	mail = { file = "ngx_mail_module.so", conf = "20-mail.conf" },
	["image-filter"] = { file = "ngx_http_image_filter_module.so", conf = "20-image-filter.conf" },
	xslt = { file = "ngx_http_xslt_filter_module.so", conf = "20-xslt.conf" },
}

function build()
	once.run("built", function()
		sh.run([[
			cd "$SRC"
			./configure \
				--prefix=/etc/nginx \
				--conf-path=/etc/nginx/nginx.conf \
				--sbin-path=/usr/bin/nginx \
				--modules-path=/usr/lib/nginx/modules \
				--pid-path=/run/nginx.pid \
				--lock-path=/run/lock/nginx.lock \
				--user=http \
				--group=http \
				--http-log-path=/var/log/nginx/access.log \
				--error-log-path=stderr \
				--http-client-body-temp-path=/var/lib/nginx/client-body \
				--http-proxy-temp-path=/var/lib/nginx/proxy \
				--http-fastcgi-temp-path=/var/lib/nginx/fastcgi \
				--http-scgi-temp-path=/var/lib/nginx/scgi \
				--http-uwsgi-temp-path=/var/lib/nginx/uwsgi \
				--with-cc-opt="${CFLAGS:-} ${CPPFLAGS:-}" \
				--with-ld-opt="${LDFLAGS:-}" \
				--with-compat \
				--with-debug \
				--with-file-aio \
				--with-http_addition_module \
				--with-http_auth_request_module \
				--with-http_dav_module \
				--with-http_degradation_module \
				--with-http_flv_module \
				--with-http_gunzip_module \
				--with-http_gzip_static_module \
				--with-http_image_filter_module=dynamic \
				--with-http_mp4_module \
				--with-http_random_index_module \
				--with-http_realip_module \
				--with-http_secure_link_module \
				--with-http_slice_module \
				--with-http_ssl_module \
				--with-http_stub_status_module \
				--with-http_sub_module \
				--with-http_v2_module \
				--with-http_v3_module \
				--with-http_xslt_module=dynamic \
				--with-mail=dynamic \
				--with-mail_ssl_module \
				--with-pcre-jit \
				--with-stream=dynamic \
				--with-stream_realip_module \
				--with-stream_ssl_module \
				--with-stream_ssl_preread_module \
				--with-threads
			make -j"$(nproc)"
		]], { SRC = src })
	end)
end

function package(args)
	local sub = (args and args.sub) or "main"
	sh.run([[make -C "$SRC" DESTDIR="$ROOT" install]], { SRC = src })
	local module = modules[sub]
	if module then
		files.keep({ module_dir .. module.file })
		sh.run([[
			install -Dm644 /dev/stdin "$ROOT/etc/nginx/modules.d/$CONF" <<EOT
load_module "/usr/lib/nginx/modules/$FILE";
EOT
		]], { CONF = module.conf, FILE = module.file })
	else
		-- As Arch Linux: pages in /usr/share/nginx, modules.d, and
		-- mime.types from mailcap.
		sh.run([[
			f="$PKGLUADIR/files"
			rm -r "$ROOT/usr/lib/nginx" "$ROOT/run" "$ROOT/var"
			rm "$ROOT"/etc/nginx/*.default "$ROOT/etc/nginx/mime.types"
			install -d "$ROOT/usr/share/nginx" "$ROOT/etc/nginx/modules.d"
			mv "$ROOT/etc/nginx/html" "$ROOT/usr/share/nginx/html"
			sed -i \
				-e 's|^#user .*|user http;|' \
				-e '/^\s\+root/s|html|/usr/share/nginx/html|' \
				-e '/^events {/i # Load all installed modules\ninclude modules.d/*.conf;\n' \
				"$ROOT/etc/nginx/nginx.conf"
			grep -q '^user http;' "$ROOT/etc/nginx/nginx.conf"
			install -Dm644 "$f/nginx.service" "$ROOT/usr/lib/systemd/system/nginx.service"
			install -Dm644 "$f/nginx.logrotate" "$ROOT/etc/logrotate.d/nginx"
			install -Dm644 "$f/nginx.sysusers" "$ROOT/usr/lib/sysusers.d/nginx.conf"
			install -Dm644 "$f/nginx.tmpfiles" "$ROOT/usr/lib/tmpfiles.d/nginx.conf"
			install -Dm644 "$SRC/objs/nginx.8" "$ROOT/usr/share/man/man8/nginx.8"
			for i in ftdetect ftplugin indent syntax; do
				install -Dm644 "$SRC/contrib/vim/$i/nginx.vim" "$ROOT/usr/share/vim/vimfiles/$i/nginx.vim"
			done
		]], { SRC = src })
	end
	zlicense(src .. "/LICENSE")
end

function test(args)
	local sub = (args and args.sub) or "main"
	local module = modules[sub]
	if module then
		-- nginx loads the staged module. Its own user does not exist here.
		sh.run([[
			d="$(mktemp -d "$PWD/nginx-test.XXXXXX")"
			printf 'load_module "%s";\nuser %s %s;\npid %s;\nevents {}\n' "$ROOT/$MODULE" "$(id -un)" "$(id -gn)" "$d/pid" > "$d/nginx.conf"
			"$SRC/objs/nginx" -t -p "$d" -c "$d/nginx.conf"
			grep -qF "/$MODULE" "$ROOT"/etc/nginx/modules.d/*.conf
		]], { SRC = src, MODULE = module_dir .. module.file })
		return true
	end
	-- Upstream's tests are another repository. The staged server, with its
	-- own configuration moved to a directory and port of the test, serves
	-- its page.
	sh.run([[
		n="$ROOT/usr/bin/nginx"
		"$n" -V 2>&1 | grep -qF "nginx/$VER"
		d="$(mktemp -d /tmp/nginx-test.XXXXXX)"
		chmod 755 "$d"
		cp -r "$ROOT/etc/nginx/." "$d/"
		cp "$SRC/conf/mime.types" "$d/"
		cp -r "$ROOT/usr/share/nginx/html" "$d/html"
		sed -i \
			-e "s|^user http;|user $(id -un) $(id -gn);\npid $d/pid;|" \
			-e "s|/usr/share/nginx/html|$d/html|" \
			-e 's|listen  *80;|listen 127.0.0.1:18080;|' \
			-e "s|^http {|http {\naccess_log $d/access.log;\nclient_body_temp_path $d/t1;\nproxy_temp_path $d/t2;\nfastcgi_temp_path $d/t3;\nuwsgi_temp_path $d/t4;\nscgi_temp_path $d/t5;|" \
			"$d/nginx.conf"
		"$n" -t -p "$d" -c "$d/nginx.conf"
		"$n" -p "$d" -c "$d/nginx.conf"
		rc=0
		curl -sS --retry 5 --retry-connrefused http://127.0.0.1:18080/ | grep -q 'Welcome to nginx' || rc=1
		"$n" -p "$d" -c "$d/nginx.conf" -s quit
		test "$rc" = 0
		rm -rf "$d"
	]], { SRC = src, VER = version })
	return true
end
