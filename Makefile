GD = godot --headless
PROJ = .
DIST = dist

PROJPATH = --path "$(PROJ)"

MACPATH = $(DIST)/mac
WEBPATH = $(DIST)/html
WINPATH = $(DIST)/win

WEBZIP = infinite-express-web.zip


all: clean mac web windows

# Import resources
.PHONY: import
import:
	$(GD) $(PROJPATH) --import

# Export for macOS universal DMG
.PHONY: mac
mac: import
	mkdir -p $(MACPATH)
	$(GD) $(PROJPATH) --export-release "macOS" $(MACPATH)/infinite-express-mac.dmg

# Export for web
.PHONY: web
web: import
	mkdir -p $(WEBPATH)
	$(GD) $(PROJPATH) --export-release "Web" $(WEBPATH)/index.html
	rm -rf $(WEBPATH)/$(WEBZIP)
	zip -r $(WEBPATH)/$(WEBZIP) . -i \
		$(WEBPATH)/*.html \
		$(WEBPATH)/*.import \
		$(WEBPATH)/*.js \
		$(WEBPATH)/*.pck \
		$(WEBPATH)/*.png \
		$(WEBPATH)/*.wasm
	cd ../..

# Export for windows x86_64
.PHONY: windows
windows: import
	mkdir -p $(WINPATH)
	$(GD) $(PROJPATH) --export-release "Windows Desktop" $(WINPATH)/infinite-express-win.zip

# Clean up dist/
.PHONY: clean
clean:
	rm -rf $(DIST)
