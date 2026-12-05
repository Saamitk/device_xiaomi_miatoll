# prebuilt/

Optional drop-in directory for a prebuilt kernel image.

CipherOS' `build/make` has no inline kernel build step, so `m bacon` needs a
kernel image. Build one with the SKYNET wrapper and place it here:

```bash
cd kernel/xiaomi/sm6250
./scripts/build.sh --clang-dir "$HOME/clang/bin" --jobs "$(nproc --all)" \
                   --no-polly --target Image
cp out/arch/arm64/boot/Image ../../../device/xiaomi/miatoll/prebuilt/Image
```

`scripts/build-all.sh kernel` does this for you and additionally stages the two
device tree blobs the ROM build needs, because CipherOS has no `dt_image.mk`:

```bash
TREE=~/cipher bash device/xiaomi/miatoll/scripts/build-all.sh kernel
# stages prebuilt/Image, prebuilt/dtb.img, prebuilt/dtbo.img
```

| file | consumer |
| --- | --- |
| `Image` | `Android.mk` -> `$(PRODUCT_OUT)/kernel`, used by boot.img |
| `dtb.img` | `Android.mk` -> `$(PRODUCT_OUT)/dtb.img` for `BOARD_INCLUDE_DTB_IN_BOOTIMG` |
| `dtbo.img` | `BOARD_PREBUILT_DTBOIMAGE` -> dtbo partition + recovery |

The kernel produces all three (`arch/arm64/boot/Makefile` lists `dtb.img` and
`dtbo.img` next to `Image`); `build.sh` only builds the one given to `--target`,
so the script re-runs it per artefact, which is incremental. The files here are
git-ignored on purpose: they are build artifacts, not something to commit.
