CC      = gcc
LD      = ld
OBJCOPY = objcopy
ARCH    = x86_64

EFIINC  = /usr/include/efi
GNUEFI  = /usr/lib

CFLAGS  = -I$(EFIINC) -I$(EFIINC)/$(ARCH) -I$(EFIINC)/protocol \
          -fno-stack-protector -fpic -fshort-wchar -mno-red-zone \
          -DEFI_FUNCTION_WRAPPER -ffreestanding -O2

LDFLAGS = -nostdlib -znocombreloc \
          -T $(GNUEFI)/elf_x86_64_efi.lds \
          -shared -Bsymbolic \
          -L$(GNUEFI) $(GNUEFI)/crt0-efi-$(ARCH).o

main.efi: main.so
	$(OBJCOPY) -j .text -j .sdata -j .data -j .dynamic \
	           -j .dynsym -j .rel -j .rela -j .reloc \
	           --target=efi-app-$(ARCH) $< $@

main.so: main.o
	$(LD) $(LDFLAGS) $< -o $@ -lgnuefi -lefi

main.o: main.c
	$(CC) $(CFLAGS) -c $< -o $@

disk.img: main.efi
	dd if=/dev/zero of=$@ bs=1M count=33
	mkfs.vfat -F 32 $@
	mmd -i $@ ::/EFI
	mmd -i $@ ::/EFI/BOOT
	mcopy -i $@ $< ::/EFI/BOOT/BOOTX64.EFI
	printf 'FS0:\\EFI\\BOOT\\BOOTX64.EFI\r\n' > startup.nsh
	mcopy -i $@ startup.nsh ::startup.nsh
	rm startup.nsh

OVMF_CODE = /usr/share/OVMF/OVMF_CODE_4M.fd
OVMF_VARS_SRC = /usr/share/OVMF/OVMF_VARS_4M.fd
OVMF_VARS = ovmf_vars.fd

ovmf_vars.fd:
	cp $(OVMF_VARS_SRC) $@

run: disk.img ovmf_vars.fd
	qemu-system-x86_64 \
	    -drive if=pflash,format=raw,readonly=on,file=$(OVMF_CODE) \
	    -drive if=pflash,format=raw,file=$(OVMF_VARS) \
	    -drive if=virtio,format=raw,file=disk.img \
	    -net none

clean:
	rm -f main.o main.so main.efi disk.img ovmf_vars.fd
