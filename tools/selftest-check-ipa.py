#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""check-ipa.py 的自测 —— 在 Windows 上不用 Xcode 也能跑。

做法：手工拼几个 Mach-O 头（真机 arm64 / 模拟器 x86_64 / macOS），
再拼一个假的 .app 目录，跑 check-ipa 里的解析函数，验证它分得清。

用法：
    python tools/selftest-check-ipa.py
"""

import os
import plistlib
import struct
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import check_ipa  # noqa: E402

CPU_TYPE_X86_64 = check_ipa.CPU_TYPE_X86_64
CPU_TYPE_ARM64 = check_ipa.CPU_TYPE_ARM64
PLATFORM_IOS = check_ipa.PLATFORM_IOS
PLATFORM_MACOS = check_ipa.PLATFORM_MACOS
MH_MAGIC_64 = check_ipa.MH_MAGIC_64


def build_macho(cputype, platform, minos=0x000E0000, sdk=0x000E0000):
    """拼一个最小可解析的 64 位 Mach-O（含 LC_BUILD_VERSION）。"""
    # LC_BUILD_VERSION 的 payload: platform(4) minos(4) sdk(4) ntools(4)
    build_version_payload = struct.pack("<IIII", platform, minos, sdk, 0)
    cmd_size = 8 + len(build_version_payload)
    cmds = struct.pack("<II", 0x32, cmd_size) + build_version_payload

    header = struct.pack(
        "<8I",
        MH_MAGIC_64,
        cputype,
        0,          # cpusubtype
        2,          # filetype = MH_EXECUTE
        1,          # ncmds
        cmd_size,   # sizeofcmds
        0,          # flags
        0,          # reserved
    )
    return header + cmds


def main():
    failures = []

    def check(name, condition, detail=""):
        if condition:
            print("  [OK] %s" % name)
        else:
            print("  [FAIL] %s %s" % (name, detail))
            failures.append(name)

    print("Mach-O 解析：")
    archs, plats = check_ipa.read_macho(build_macho(CPU_TYPE_ARM64, PLATFORM_IOS))
    check("arm64 真机包认得出来", CPU_TYPE_ARM64 in archs, str(archs))
    check("平台是 iOS", plats and plats[0][0] == PLATFORM_IOS, str(plats))

    archs, plats = check_ipa.read_macho(build_macho(CPU_TYPE_X86_64, PLATFORM_IOS))
    check("x86_64 模拟器包认得出来", CPU_TYPE_X86_64 in archs, str(archs))
    check("模拟器包不含 arm64", CPU_TYPE_ARM64 not in archs, str(archs))

    archs, plats = check_ipa.read_macho(build_macho(CPU_TYPE_ARM64, PLATFORM_MACOS))
    check("macOS 平台认得出来", plats and plats[0][0] == PLATFORM_MACOS, str(plats))

    try:
        check_ipa.read_macho(b"not a macho at all")
        check("非 Mach-O 会报错", False)
    except check_ipa.Fail:
        check("非 Mach-O 会报错", True)

    print("假 .app 目录：")
    with tempfile.TemporaryDirectory() as tmp:
        app = os.path.join(tmp, "Fake.app")
        os.makedirs(os.path.join(app, "Frameworks", "onnxruntime.framework"))
        os.makedirs(os.path.join(app, "Frameworks", "SherpaOnnxC.framework"))

        with open(os.path.join(app, "Fake"), "wb") as f:
            f.write(build_macho(CPU_TYPE_ARM64, PLATFORM_IOS))
        for fw in ("onnxruntime", "SherpaOnnxC"):
            d = os.path.join(app, "Frameworks", fw + ".framework")
            with open(os.path.join(d, fw), "wb") as f:
                f.write(build_macho(CPU_TYPE_ARM64, PLATFORM_IOS))

        info = {
            "CFBundleIdentifier": "com.worktools.ios",
            "CFBundleExecutable": "Fake",
            "CFBundleShortVersionString": "1.0.0",
            "CFBundleVersion": "1",
        }
        with open(os.path.join(app, "Info.plist"), "wb") as f:
            plistlib.dump(info, f)

        problems, notes = [], []
        check_ipa.check_app(app, problems, notes)
        check("真机假包没问题", not problems, str(problems))
        check("报告了最低系统版本", any("iOS" in n for n in notes), str(notes))

        # 换成模拟器架构，应该报「不是真机包」
        with open(os.path.join(app, "Fake"), "wb") as f:
            f.write(build_macho(CPU_TYPE_X86_64, PLATFORM_IOS))
        problems, notes = [], []
        check_ipa.check_app(app, problems, notes)
        check("模拟器包被拦下", any("真机" in p for p in problems), str(problems))

        # 去掉框架，应该报「缺框架」
        import shutil
        shutil.rmtree(os.path.join(app, "Frameworks", "onnxruntime.framework"))
        problems, notes = [], []
        check_ipa.check_app(app, problems, notes)
        check("缺框架被拦下", any("onnxruntime" in p for p in problems), str(problems))

    print()
    if failures:
        print("失败 %d 项：%s" % (len(failures), ", ".join(failures)))
        return 1
    print("全部通过。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
