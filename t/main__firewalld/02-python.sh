#BLOCK
			site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
			PYTHONPATH="$site" python3 -c 'from firewall import config; assert config.FIREWALLD_CONF.endswith("firewalld.conf")'
		
