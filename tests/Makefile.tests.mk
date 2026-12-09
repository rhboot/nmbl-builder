DEBUG ?=

NMBL_BUILD_DIR ?= $(or $(TMPDIR),/tmp)/nmbl-builder-test
TARGET_INITRAMFS ?= $(NMBL_BUILD_DIR)/target-initramfs.img

ifeq ($(DEBUG),-v)
	Q :=
else
	Q := @
endif

nmbl-builder-build:
	$(Q)bash tests/build_dracut_initramfs.sh "$(NMBL_BUILD_DIR)"

target-initramfs-build:
	$(Q)bash tests/fixtures/build_target_initramfs.sh "$(TARGET_INITRAMFS)"

check: nmbl-builder-build target-initramfs-build
	$(Q)bash tests/run_all.sh "$(NMBL_BUILD_DIR)" "$(TARGET_INITRAMFS)" $(DEBUG)

test: check

.PHONY: nmbl-builder-build target-initramfs-build check test
