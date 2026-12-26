export VER='3.2.8'
#BLOCK
			meson test -C build --print-errorlogs
			export LD_LIBRARY_PATH="$ROOT/usr/lib"
			export GI_TYPELIB_PATH="$ROOT/usr/lib/girepository-1.0"
			export HOME="$(mktemp -d)" XDG_CONFIG_HOME="" XDG_CACHE_HOME=""
			export GIMP3_PLUGINDIR="$ROOT/usr/lib/gimp/3.0"
			export GIMP3_DATADIR="$ROOT/usr/share/gimp/3.0"
			export GIMP3_SYSCONFDIR="$ROOT/etc/gimp/3.0"
			p="$ROOT/usr/lib/gimp/3.0/plug-ins"
			for plug in file-heif file-jpegxl file-jp2 file-webp file-mng file-qoi file-wmf file-fits \
				file-ps file-pdf-load file-svg file-exr file-aa python-console; do
				test -d "$p/$plug"
			done
			cat > batch.py <<'PY'
from gi.repository import Gimp, Gio, GLib
image = Gimp.Image.new(64, 64, Gimp.ImageBaseType.RGB)
layer = Gimp.Layer.new(image, "zoi", 64, 64, Gimp.ImageType.RGB_IMAGE, 100, Gimp.LayerMode.NORMAL)
image.insert_layer(layer, None, 0)
layer.fill(Gimp.FillType.WHITE)
f = Gimp.DrawableFilter.new(layer, "gegl:gaussian-blur", "")
layer.merge_filter(f)
for name in ("zoi.png", "zoi.exr"):
    Gimp.file_save(Gimp.RunMode.NONINTERACTIVE, image, Gio.File.new_for_path(name), None)
image.delete()
PY
			"$ROOT/usr/bin/gimp-console-3.2" -i --no-data --no-fonts --quit \
				--batch-interpreter=python-fu-eval -b - < batch.py
			head -c 8 zoi.png | grep -q PNG
			test -s zoi.exr
		
