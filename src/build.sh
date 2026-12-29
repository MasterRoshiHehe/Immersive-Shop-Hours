# build.sh <xwin sdk folder> <VISE sdk/include> <out.asi>
S=$1; clang-cl-18 --target=x86_64-pc-windows-msvc /nologo /LD /O2 /MT /EHa /std:c++20 /W3 /D_ALLOW_COMPILER_AND_STL_VERSION_MISMATCH -I"$2" -imsvc $S/crt/include -imsvc $S/sdk/include/ucrt -imsvc $S/sdk/include/um -imsvc $S/sdk/include/shared \
 "$(dirname "$0")/immersive_shop_hours.cpp" /Fo/tmp/ish_helper.obj /Fe:"$3" -fuse-ld=lld-link-18 /link /Brepro /libpath:$S/crt/lib/x86_64 /libpath:$S/sdk/lib/um/x86_64 /libpath:$S/sdk/lib/ucrt/x86_64
