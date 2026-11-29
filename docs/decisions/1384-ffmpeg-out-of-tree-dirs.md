# Decision 1384: pre-create FFmpeg build-tree directories

FFmpeg 9's HOSTCC rule for `libswscale/x86/uops_macros.gen.asm` does not create its output
directory, so the out-of-tree build failed under MSYS2 `make -jN`. `ffmpeg_prepare_build_dirs`
(v3/ffmpeg/lib/deps.sh) mirrors the source `lib*/` directories into the build tree after configure.
It is harmless on every target.
