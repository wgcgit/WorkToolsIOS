#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""在 Windows（没有 Xcode）上检查一个 ipa / .app 是不是「能装到 iPhone 上」的真机包。

为什么需要它：
    CI 在 macOS 上编出来的 ipa，光看「job 绿了」不够 —— 得确认
    里面装的是 **arm64 真机版**，不是 x86_64 模拟器版。搞错了装到手机上
    会直接闪退（模拟器二进制在真机上跑不起来），而且往往在几个小时后才发现。

用法：
    python tools/check-ipa.py build/WorkToolsIOS.ipa
    python tools/check-ipa.py path/to/WorkToolsIOS.app      # 已解开的 .app 也行

退出码：
    0 = 一切正常，可以拿去装
    1 = 有问题（把原因打出来）
"""

import os
import plistlib
import struct
import sys
import zipfile

# Mach-O 常量
MH_MAGIC_64 = 0xFEEDFACF
MH_MAGIC_32 = 0xFEEDFACE
FAT_MAGIC = 0xCAFEBABE

CPU_ARCH_ABI64 = 0x01000000
CPU_TYPE_X86 = 7
CPU_TYPE_ARM = 12
CPU_TYPE_X86_64 = CPU_TYPE_X86 | CPU_ARCH_ABI64
CPU_TYPE_ARM64 = CPU_TYPE_ARM | CPU_ARCH_ABI64

LC_BUILD_VERSION = 0x32
LC_VERSION_MIN_IPHONEOS = 0x25
LC_VERSION_MIN_MACOSX = 0x24

PLATFORM_IOS = 2
PLATFORM_MACOS = 1
PLATFORM_MACCATALYST = 6

CPU_NAMES = {
    CPU_TYPE_X86_64: "x86_64",
    CPU_TYPE_ARM64: "arm64",
}

PLATFORM_NAMES = {
    PLATFORM_IOS: "iOS",
    PLATFORM_MACOS: "macOS",
    PLATFORM_MACCATALYST: "Mac Catalyst",
}

# 必须出现在包里的内嵌框架（sherpa-onnx + onnxruntime）
EXPECTED_FRAMEWORKS = ["onnxruntime.framework", "SherpaOnnxC.framework"]


class Fail(Exception):
    pass


def read_macho(data):
    """从 Mach-O 二进制里抽出 (架构列表, 平台列表)。"""
    if len(data) < 8:
        raise Fail("文件太小，不是 Mach-O")

    # Mach-O 有大小端两种（Apple 的机器基本都是小端）。
    # magic 的字节序有两种看法，要都试一遍：
    #   小端文件头 4 字节是 CF FA ED FE -> 按 "<I" 读是 0xFEEDFACF
    #   大端文件头 4 字节是 FE ED FA CF -> 按 ">I" 读也是 0xFEEDFACF
    magic_le = struct.unpack("<I", data[:4])[0]
    magic_be = struct.unpack(">I", data[:4])[0]

    if magic_le == FAT_MAGIC or magic_be == FAT_MAGIC:
        endian = ">" if magic_be == FAT_MAGIC else "<"
        return read_fat(data, endian)

    if magic_le == MH_MAGIC_64:
        endian = "<"
        cputype, _sub, _ftype, ncmds, _sc, _flags, _res = struct.unpack(
            endian + "7I", data[4:32]
        )
        cmd_off = 32
    elif magic_le == MH_MAGIC_32:
        endian = "<"
        cputype, _sub, _ftype, ncmds, _sc, _flags = struct.unpack(endian + "6I", data[4:28])
        cmd_off = 28
    elif magic_be == MH_MAGIC_64:
        endian = ">"
        cputype, _sub, _ftype, ncmds, _sc, _flags, _res = struct.unpack(
            endian + "7I", data[4:32]
        )
        cmd_off = 32
    elif magic_be == MH_MAGIC_32:
        endian = ">"
        cputype, _sub, _ftype, ncmds, _sc, _flags = struct.unpack(endian + "6I", data[4:28])
        cmd_off = 28
    else:
        raise Fail("不是 Mach-O（magic=0x%08X / 0x%08X）" % (magic_le, magic_be))

    plats = []
    pos = cmd_off
    for _ in range(ncmds):
        if pos + 8 > len(data):
            break
        cmd, cmdsize = struct.unpack(endian + "II", data[pos:pos + 8])
        if cmd == LC_BUILD_VERSION and pos + 24 <= len(data):
            platform, minos, sdk = struct.unpack(endian + "3I", data[pos + 8:pos + 20])
            plats.append((platform, minos, sdk))
        elif cmd in (LC_VERSION_MIN_IPHONEOS, LC_VERSION_MIN_MACOSX):
            version, sdk = struct.unpack(endian + "2I", data[pos + 8:pos + 16])
            plats.append((PLATFORM_IOS if cmd == LC_VERSION_MIN_IPHONEOS else PLATFORM_MACOS, version, sdk))
        if cmdsize == 0:
            break
        pos += cmdsize

    return [cputype], plats


def read_fat(data, endian):
    """胖二进制（universal binary）：逐个切片看。"""
    nfat = struct.unpack(endian + "I", data[4:8])[0]
    archs, plats = [], []
    offset = 8
    for _ in range(nfat):
        cputype, _sub, _off, size, _align = struct.unpack(
            endian + "iiIII", data[offset:offset + 20]
        )
        offset += 20
        archs.append(cputype)
        found = read_macho(data[_off:_off + size])
        plats.extend(found[1])
    return archs, plats


def fmt_version(v):
    return "%d.%d.%d" % ((v >> 16) & 0xFFFF, (v >> 8) & 0xFF, v & 0xFF)


def collect_app(root):
    """root 指向 .app 目录，返回 (可执行文件路径, Info.plist 数据)。"""
    info_path = os.path.join(root, "Info.plist")
    if not os.path.exists(info_path):
        raise Fail("找不到 Info.plist：%s" % info_path)
    with open(info_path, "rb") as f:
        info = plistlib.load(f)

    exe = info.get("CFBundleExecutable")
    if not exe:
        raise Fail("Info.plist 里没有 CFBundleExecutable")
    exe_path = os.path.join(root, exe)
    if not os.path.exists(exe_path):
        raise Fail("找不到可执行文件：%s" % exe_path)
    return exe_path, info


def check_app(root, problems, notes):
    exe_path, info = collect_app(root)

    with open(exe_path, "rb") as f:
        macho = f.read()

    archs, plats = read_macho(macho)
    names = sorted({CPU_NAMES.get(a, hex(a)) for a in archs})

    print("  可执行文件：%s" % os.path.basename(exe_path))
    print("  架构：%s" % ", ".join(names))

    if CPU_TYPE_ARM64 not in archs:
        problems.append("没有 arm64 架构 —— 这是模拟器包，装到 iPhone 上会闪退")
    if CPU_TYPE_X86_64 in archs and CPU_TYPE_ARM64 not in archs:
        problems.append("只有 x86_64 —— 模拟器包，不是真机包")

    for platform, minos, sdk in plats:
        pname = PLATFORM_NAMES.get(platform, hex(platform))
        print("  平台：%s（最低 %s，SDK %s）" % (pname, fmt_version(minos), fmt_version(sdk)))
        if platform == PLATFORM_MACOS:
            problems.append("平台是 macOS，不是 iOS")
        if platform == PLATFORM_IOS:
            notes.append("最低系统版本要求 iOS %s" % fmt_version(minos))

    bundle_id = info.get("CFBundleIdentifier")
    version = info.get("CFBundleShortVersionString")
    build = info.get("CFBundleVersion")
    print("  Bundle ID：%s" % bundle_id)
    print("  版本：%s (%s)" % (version, build))
    if not bundle_id:
        problems.append("Info.plist 里没有 CFBundleIdentifier")

    frameworks_dir = os.path.join(root, "Frameworks")
    found = []
    if os.path.isdir(frameworks_dir):
        found = sorted(os.listdir(frameworks_dir))
    print("  内嵌框架：%s" % (", ".join(found) if found else "（无）"))
    for expected in EXPECTED_FRAMEWORKS:
        if expected not in found:
            problems.append("缺少内嵌框架 %s —— 语音识别会直接崩" % expected)

    # 框架本身的架构也得是 arm64
    for fw in found:
        if not fw.endswith(".framework"):
            continue
        bin_name = fw[: -len(".framework")]
        fw_bin = os.path.join(frameworks_dir, fw, bin_name)
        if os.path.exists(fw_bin):
            with open(fw_bin, "rb") as f:
                farchs, _ = read_macho(f.read())
            fnames = sorted({CPU_NAMES.get(a, hex(a)) for a in farchs})
            print("    %s：%s" % (fw, ", ".join(fnames)))
            if CPU_TYPE_ARM64 not in farchs:
                problems.append("%s 里没有 arm64 —— 装到手机上会崩" % fw)

    # 未签名是预期状态（签名交给用户自己的 Apple ID）
    has_sig = os.path.exists(os.path.join(root, "_CodeSignature"))
    print("  签名：%s" % ("已签（不需要再签）" if has_sig else "未签（正常，用 Sideloadly 签）"))

    return info


def check_ipa_file(target, problems, notes):
    """检查一个 ipa（zip）或 .app 目录，把问题塞进 problems。"""
    if os.path.isdir(target) and target.endswith(".app"):
        print("检查 .app：%s" % target)
        check_app(target, problems, notes)
        return

    if not zipfile.is_zipfile(target):
        problems.append("找不到文件（或者不是 zip）：%s" % target)
        return

    print("检查 ipa：%s（%.1f MB）" % (target, os.path.getsize(target) / 1024 / 1024))
    with zipfile.ZipFile(target) as z:
        payload = [n for n in z.namelist() if n.startswith("Payload/") and n.endswith(".app/")]
        if not payload:
            problems.append("打包结构不对：没有 Payload/*.app/")
            return
        app_root = payload[0][:-1]  # 去掉结尾的 /
        names = z.namelist()
        # 把 .app 抽到临时目录再检查
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            target_dir = os.path.join(tmp, "app")
            os.makedirs(target_dir, exist_ok=True)
            for n in names:
                if not n.startswith(app_root):
                    continue
                rel = n[len(app_root):].lstrip("/")
                if not rel:
                    continue
                dest = os.path.join(target_dir, rel.replace("/", os.sep))
                if n.endswith("/"):
                    os.makedirs(dest, exist_ok=True)
                    continue
                os.makedirs(os.path.dirname(dest), exist_ok=True)
                with z.open(n) as src, open(dest, "wb") as out:
                    out.write(src.read())
            check_app(target_dir, problems, notes)


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 1

    problems = []
    notes = []
    check_ipa_file(sys.argv[1], problems, notes)

    print()
    for n in notes:
        print("提示：%s" % n)
    if problems:
        print("有问题：")
        for p in problems:
            print("  [FAIL] %s" % p)
        return 1

    print("[OK] 是能装到 iPhone 上的真机包。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
