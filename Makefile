# Faro · Linux x86-64. El cliente predeterminado no necesita GTK.
NASM ?= nasm
CC ?= cc
PKG_CONFIG ?= pkg-config
NASMFLAGS ?= -f elf64 -g -F dwarf -Werror
PREFIX ?= $(HOME)/.local
APP_ID := io.github.faroasm.Faro
HARDEN := -pie -Wl,-z,relro,-z,now,-z,noexecstack
LIGHT_PKGS := sqlite3 sdl3 x11 wayland-client pangocairo gio-2.0 gdk-pixbuf-2.0
LIGHT := main wayland paint views model editor menu actions inspector preview sidebar visits shortcuts favorites \
         appearance transfer undo clipboard drag_x drag_wl i18n
DISK_OBJECTS := build/light/disks.o build/light/disk_dialog.o build/light/disk_ops.o
LIGHT_OBJECTS := $(addprefix build/light/,$(addsuffix .o,$(LIGHT))) build/light/catalog.o build/fs.o $(DISK_OBJECTS)
# Traducciones de la interfaz. El español es el original de los textos.
I18N_PO := $(sort $(wildcard i18n/*.po))
ICONS := $(sort $(wildcard assets/icons/*.svg assets/ui/*.svg))
PNG := $(addprefix build/light/icons/,$(notdir $(ICONS:.svg=.png)))
CARGO ?= cargo
VISOR_BUILD := build/cargo/release/libfaro_visor.a
VISOR := build/light/libfaro_visor.a
VISOR_SOURCES := visor/Cargo.toml visor/Cargo.lock $(wildcard visor/src/*.rs)
# Bibliotecas del sistema que pide la biblioteca estándar de Rust.
RUST_LIBS := -lgcc_s -lutil -lrt -lpthread -lm -ldl
GTK_OBJECTS := $(addprefix build/,main.o views.o model.o actions.o fs.o inspector.o preview.o storage.o favorites.o)
ASSETS := assets/window.ui assets/faro.css $(sort $(wildcard assets/icons/*.svg))

.PHONY: all clean run check install uninstall infografias pot test-i18n test test-fs test-ui test-light-preview test-light-open test-preview test-open test-favorites gtk test-gtk bench
all: build/faro
build build/light build/light/icons:
	mkdir -p $@

# Los pictogramas se rasterizan una vez. No se carga un motor SVG en ejecución.
build/light/icons/%.png: assets/icons/%.svg | build/light/icons
	@rsvg-convert -w 96 -h 96 --keep-aspect-ratio -o $@ $<
build/light/icons/%.png: assets/ui/%.svg | build/light/icons
	@rsvg-convert -w 48 -h 48 --keep-aspect-ratio -o $@ $<
build/light/icons.inc: $(PNG) Makefile | build/light
	@for name in $(basename $(notdir $(PNG))); do printf 'PIC "%s"\n' "$$name"; done > $@
build/light/paint.o: build/light/icons.inc $(PNG)
build/light/%.o: src/light/%.asm src/abi.inc $(wildcard src/light/*.inc) | build/light
	$(NASM) $(NASMFLAGS) -I src/light/ -I src/ -I build/light/ -o $@ $<
$(DISK_OBJECTS): build/light/%.o: src/light/%.c src/light/disk_dialog.h src/light/disk_ops.h | build/light
	$(CC) -std=gnu11 -O2 -fPIE -Wall -Wextra $(CPPFLAGS) $(CFLAGS) $(shell $(PKG_CONFIG) --cflags gio-2.0 sdl3 cairo) -c $< -o $@
# Los archivos PO se convierten en tablas dentro del ejecutable.
build/light/catalog.asm: tools/i18n/catalogo.py tools/i18n/po.py $(I18N_PO) | build/light
	python3 -I tools/i18n/catalogo.py $@ $(I18N_PO)
build/light/catalog.o: build/light/catalog.asm
	$(NASM) $(NASMFLAGS) -o $@ $<
# El visor de imágenes se compila con Cargo y se enlaza estáticamente.
# La información de depuración de la biblioteca estándar no se instala.
$(VISOR_BUILD): $(VISOR_SOURCES)
	$(CARGO) build --release --locked --lib --manifest-path visor/Cargo.toml --target-dir build/cargo
	@touch $@
$(VISOR): $(VISOR_BUILD) | build/light
	objcopy --strip-debug $< $@
build/faro: $(LIGHT_OBJECTS) $(VISOR) Makefile
	$(PKG_CONFIG) --atleast-version=3.2 sdl3
	$(PKG_CONFIG) --atleast-version=1.24 wayland-client
	$(CC) $(LDFLAGS) $(HARDEN) -Wl,--gc-sections -o $@ $(LIGHT_OBJECTS) $(VISOR) $(shell $(PKG_CONFIG) --libs $(LIGHT_PKGS)) $(RUST_LIBS)

# Variante anterior aislada para compatibilidad, accesibilidad y comparaciones.
gtk: build/faro-gtk
build/resources.xml: $(ASSETS) Makefile | build
	@{ echo '<gresources><gresource prefix="/faro">'; \
	  for file in $(ASSETS:assets/%=%); do printf '  <file>%s</file>\n' "$$file"; done; \
	  echo '</gresource></gresources>'; } > $@
build/faro.gresource: build/resources.xml $(ASSETS)
	glib-compile-resources --sourcedir=assets --target=$@ $<
build/main.o: build/faro.gresource $(wildcard src/*.inc)
build/%.o: src/%.asm | build
	$(NASM) $(NASMFLAGS) -I src/ -o $@ $<
build/faro-gtk: $(GTK_OBJECTS)
	$(PKG_CONFIG) --atleast-version=4.12 gtk4
	$(CC) $(LDFLAGS) $(HARDEN) -o $@ $^ $(shell $(PKG_CONFIG) --libs gtk4)
run: build/faro
	./build/faro
check: build/faro
	desktop-file-validate assets/$(APP_ID).desktop
	@readelf -h $< | grep -E 'ELF64|X86-64'
	@! ldd $< | grep -E 'libgtk-|libgdk-[34]|libQt[56]'
# Infografías de docs/rendimiento/comparativa.md a partir de tools/infografias/datos.json.
# Necesita rsvg-convert y ffmpeg.
INFOGRAFIAS := apertura miniaturas resumen
infografias: tools/infografias/generar.py tools/infografias/animar.py tools/infografias/datos.json assets/icons/logo.svg
	python3 -I tools/infografias/generar.py --salida build/infografias
	for s in $(INFOGRAFIAS); do \
		python3 -I tools/infografias/animar.py build/infografias/$$s.svg docs/infografias/$$s.gif --fps 24 --pausa 8.5 || exit 1; \
	done
# Plantilla con los textos visibles del ejecutable, para traducir.
pot: build/faro
	python3 -I tools/i18n/extraer.py build/faro i18n/faro.pot
test-i18n: build/faro
	python3 -B tests/i18n.py build/faro
test-fs: build/fs.o
	python3 -B tests/fs.py $<
test-ui: build/faro
	python3 -B tests/light_ui.py $<
	python3 -B tests/workspaces.py $<
	python3 -B tests/shortcuts.py $<
	python3 -B tests/context.py $<
	python3 -B tests/volumes.py $<
	python3 -B tests/activity.py $<
	python3 -B tests/typeahead.py $<
	python3 -B tests/marquee.py $<
	python3 -B tests/foreign_actions.py $<
	python3 -B tests/appearance.py $<
	python3 -B tests/language.py $<
test-clipboard: build/light/clipboard.o
	python3 -B tests/clipboard.py $<
test-undo: build/light/undo.o build/fs.o
	python3 -B tests/undo.py $^
test-light-preview: build/light/preview.o $(VISOR)
	python3 -B tests/light_preview.py $^
test-light-open: build/faro
	python3 -B tests/open.py $<
test-visor:
	$(CARGO) test --release --locked --manifest-path visor/Cargo.toml --target-dir build/cargo-test
test-viewer: build/faro
	python3 -B tests/viewer.py $<
test-gallery: build/faro
	python3 -B tests/gallery.py $<
.PHONY: test-visor test-viewer test-gallery
.PHONY: test-clipboard test-undo
.PHONY: test-visits
test-visits: build/light/visits.o
	python3 -B tests/visits.py $<
test: check test-i18n test-visor test-visits test-fs test-undo test-clipboard test-light-preview test-ui test-light-open test-viewer test-gallery
test-preview: build/preview.o
	python3 -B tests/preview.py $<
test-open: build/faro-gtk
	python3 -B tests/open.py $<
test-favorites: build/faro-gtk
	python3 -B tests/favorites.py $<
test-gtk: build/faro-gtk test-preview test-open test-favorites
	python3 -B tests/ui.py $<
bench: build/faro
	python3 -B tests/bench_light.py $<
install: build/faro
	install -Dm755 build/faro "$(DESTDIR)$(PREFIX)/bin/faro.new"
	mv -f "$(DESTDIR)$(PREFIX)/bin/faro.new" "$(DESTDIR)$(PREFIX)/bin/faro"
	install -Dm644 assets/icons/logo.svg "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(APP_ID).svg"
	install -d "$(DESTDIR)$(PREFIX)/share/applications"
	@case "$(PREFIX)" in *' '*) exe='"$(PREFIX)/bin/faro"' ;; *) exe='$(PREFIX)/bin/faro' ;; esac; \
	  sed "s|^Exec=faro |Exec=$$exe |" assets/$(APP_ID).desktop > "$(DESTDIR)$(PREFIX)/share/applications/$(APP_ID).desktop"
uninstall:
	rm -f "$(DESTDIR)$(PREFIX)/bin/faro" "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(APP_ID).svg" "$(DESTDIR)$(PREFIX)/share/applications/$(APP_ID).desktop"
clean:
	rm -rf build
