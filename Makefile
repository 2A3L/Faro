# Faro · Linux x86-64, NASM + GTK 4.12
NASM ?= nasm
CC ?= cc
PKG_CONFIG ?= pkg-config
NASMFLAGS ?= -f elf64 -g -F dwarf -Werror
LIBS := $(shell $(PKG_CONFIG) --libs gtk4)
OBJECTS := $(addprefix build/,main.o views.o model.o actions.o fs.o inspector.o preview.o storage.o favorites.o)
ASSETS := assets/window.ui assets/faro.css $(sort $(wildcard assets/icons/*.svg))
PREFIX ?= $(HOME)/.local
APP_ID := io.github.faroasm.Faro

.PHONY: all clean run check install uninstall test test-fs test-ui test-preview test-open test-favorites
all: build/faro
build:
	mkdir -p $@
build/resources.xml: $(ASSETS) Makefile | build
	@{ echo '<gresources><gresource prefix="/faro">'; \
	  for file in $(ASSETS:assets/%=%); do printf '  <file>%s</file>\n' "$$file"; done; \
	  echo '</gresource></gresources>'; } > $@
build/faro.gresource: build/resources.xml $(ASSETS)
	glib-compile-resources --sourcedir=assets --target=$@ $<
build/main.o: build/faro.gresource $(wildcard src/*.inc)
build/%.o: src/%.asm | build
	$(NASM) $(NASMFLAGS) -I src/ -o $@ $<
build/faro: $(OBJECTS)
	$(PKG_CONFIG) --atleast-version=4.12 gtk4
	$(CC) $(LDFLAGS) -pie -Wl,-z,relro,-z,now,-z,noexecstack -o $@ $^ $(LIBS)
run: build/faro
	./build/faro
check: build/faro
	desktop-file-validate assets/$(APP_ID).desktop
	@readelf -h $< | grep -E 'ELF64|X86-64'
test-fs: build/fs.o
	python3 tests/fs.py $<
test-ui: build/faro
	python3 tests/ui.py $<
test-preview: build/preview.o
	python3 tests/preview.py $<
test-open: build/faro
	python3 -B tests/open.py $<
test-favorites: build/faro
	python3 -B tests/favorites.py $<
test: check test-fs test-preview test-ui test-open test-favorites
install: build/faro
	install -Dm755 build/faro "$(DESTDIR)$(PREFIX)/bin/faro"
	install -Dm644 assets/icons/logo.svg "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(APP_ID).svg"
	install -d "$(DESTDIR)$(PREFIX)/share/applications"
	sed 's|^Exec=faro |Exec="$(PREFIX)/bin/faro" |' assets/$(APP_ID).desktop > "$(DESTDIR)$(PREFIX)/share/applications/$(APP_ID).desktop"
uninstall:
	rm -f "$(DESTDIR)$(PREFIX)/bin/faro" "$(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/$(APP_ID).svg" "$(DESTDIR)$(PREFIX)/share/applications/$(APP_ID).desktop"
clean:
	rm -rf build
