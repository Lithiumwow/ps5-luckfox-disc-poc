PS5_PAYLOAD_SDK ?=
VERSION         ?= 0.0.0

TARGET  := ps5-ddd-bypass.elf
SOURCES := src/main.c
ifeq ($(DISMISS_PROBE),1)
TARGET := ps5-dismiss-slot.elf
endif

CFLAGS := -Wall -Wextra -Werror -O2 -DVERSION=\"$(VERSION)\"
ifneq ($(findstring luckfox,$(VERSION)),)
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DLUCKFOX_DISMISS_WIDE
endif
# PC WiFi dev: make DISMISS_DEV=1 S1=2 S2=3 VERSION=dev-2-3
S1 ?= 2
S2 ?= 3
ifeq ($(DISMISS_DEV_SINGLE),1)
SLOT ?= 0
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DDISMISS_DEV_SINGLE_SLOT=$(SLOT)
endif
ifeq ($(DISMISS_PROBE),1)
SLOT ?= 0
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DDISMISS_PROBE_ONLY -DDISMISS_DEV_SINGLE_SLOT=$(SLOT)
endif
ifeq ($(DISMISS_PROBE_PAIR),1)
PA ?= 2
PB ?= 3
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DDISMISS_PROBE_ONLY
CFLAGS += -DDISMISS_PROBE_PAIR_A=$(PA) -DDISMISS_PROBE_PAIR_B=$(PB)
TARGET := ps5-dismiss-slot.elf
endif
ifeq ($(PROBE_ZERO),1)
CFLAGS += -DPROBE_WRITE_VAL=0
endif
ifeq ($(BYPASS_ONLY),1)
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DDISMISS_BYPASS_ONLY
endif
ifeq ($(DISMISS_DEV),1)
CFLAGS += -DLUCKFOX_NO_SUCCESS_TOAST -DDISMISS_DEV_SLOT1=$(S1) -DDISMISS_DEV_SLOT2=$(S2)
ifeq ($(DISMISS_DEV_WIDE),1)
CFLAGS += -DLUCKFOX_DISMISS_WIDE
endif
endif

.PHONY: all clean

ifneq ($(wildcard $(PS5_PAYLOAD_SDK)/toolchain/prospero.mk),)
include $(PS5_PAYLOAD_SDK)/toolchain/prospero.mk
else ifneq ($(wildcard $(PS5_PAYLOAD_SDK)/make/toolchain.mk),)
include $(PS5_PAYLOAD_SDK)/make/toolchain.mk
endif

all: $(TARGET)

$(TARGET): $(SOURCES)
ifndef CC
	$(error PS5_PAYLOAD_SDK is unset or toolchain not found — set PS5_PAYLOAD_SDK=/path/to/ps5-payload-sdk)
endif
	$(CC) $(CFLAGS) -o $@ $^

clean:
	rm -f $(TARGET)
