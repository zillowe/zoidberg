export VER='3.3.0'
#BLOCK
		site="$(find "$ROOT/usr/lib" -maxdepth 3 -type d -name site-packages)"
		# It finds the library in ldconfig's cache, which a build does not have.
		export PYENCHANT_LIBRARY_PATH=/usr/lib/libenchant-2.so.2
		PYTHONPATH="$site" python3 - "$VER" <<'PY'
import sys
from importlib.metadata import version
assert version('pyenchant') == sys.argv[1], version('pyenchant')
import enchant
assert enchant.dict_exists('en_US'), enchant.list_languages()
d = enchant.Dict('en_US')
assert d.check('hello') and not d.check('helo')
assert 'hello' in d.suggest('helo')
PY
	
