# Play Machine — PS5 Payload ELF Makefile (MIT)
# Uses ps5-payload-dev/sdk's toolchain/prospero.mk wrapper (prospero-clang).

PS5_PAYLOAD_SDK ?= /opt/ps5-payload-sdk
BUILD           := build
STAGE           := $(BUILD)/PPSA99100
TARGET          := $(BUILD)/play-machine.elf
CFLAGS          ?= -Wall -Wextra -O2

.PHONY: all stage ftp-bundle clean

all: $(TARGET)

$(BUILD):
	mkdir -p $(BUILD)

ifneq ($(wildcard $(PS5_PAYLOAD_SDK)/toolchain/prospero.mk),)
include $(PS5_PAYLOAD_SDK)/toolchain/prospero.mk
$(TARGET): src/main.c | $(BUILD)
	$(CC) $(CFLAGS) src/main.c -o $(TARGET)
else
$(TARGET):
	@echo "[info] PS5_PAYLOAD_SDK not found at $(PS5_PAYLOAD_SDK)."
	@echo "[info] Use 'make ftp-bundle' locally, or push to GitHub Actions to build $(TARGET)."
	@exit 1
endif

stage:
	mkdir -p $(STAGE)/sce_sys $(STAGE)/web-launcher $(STAGE)/assets
	cp -f sce_sys/param.json sce_sys/icon0.png sce_sys/pic0.png sce_sys/pic1.png $(STAGE)/sce_sys/
	cp -f ../web-launcher/index.html ../web-launcher/style.css ../web-launcher/app.js $(STAGE)/web-launcher/
	cp -f ../assets/icon.svg ../assets/icon-dark.svg $(STAGE)/assets/

ftp-bundle:
	./pack-ftp.sh

clean:
	rm -rf $(BUILD) ../dist
