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

`BoardConfig.mk` picks `prebuilt/Image` up automatically as
`TARGET_PREBUILT_KERNEL`. The file is git-ignored on purpose: it is a build
artifact, not something to commit.
