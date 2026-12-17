# 2844: install perl in the Windows ffmpeg MSYS2 environment

Decision: add the MSYS2 `perl` package to the workflow and require `perl` in the build.sh
preflight on every platform (it ships with macOS and Debian/Ubuntu), so a missing perl fails early
with a clear message rather than inside libvpx's configure.
