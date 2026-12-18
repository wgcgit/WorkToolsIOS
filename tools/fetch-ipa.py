#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""一条命令拿到「最新的、能装到自己 iPhone 上的」ipa，并当场验一遍。

    python tools/fetch-ipa.py

做三件事：
    1. 问 GitHub 要 master 上最新一次 CI 运行
    2. 找到里面 `ios-ipa` 那个 artifact，下载解开
    3. 拿 tools/check_ipa.py 验一遍 —— 确认是 arm64 真机版，不是模拟器版

需要 GitHub token（下载 artifact 一定要认证，公开仓库也一样）：
    - 设环境变量：  export GITHUB_TOKEN=ghp_xxx          （Windows: set GITHUB_TOKEN=ghp_xxx）
    - 或者放一个文件： ~/.config/gh-token  或  %USERPROFILE%\.config\gh-token

国内网络连不上 api.github.com 的话，加 --proxy 走 gh-proxy.com。
"""

import os
import sys
import zipfile
import urllib.request
import urllib.error

# Windows 控制台默认 GBK，输出中文 + 进度条（\r 频繁 flush）时
# 会在多字节字符中间断开，显示成乱码。统一走 UTF-8。
try:
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
except Exception:
    pass

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

REPO = "wgcgit/WorkToolsIOS"
BRANCH = "master"
ARTIFACT_NAME = "ios-ipa"

API = "https://api.github.com"
PROXY_API = "https://gh-proxy.com/https://api.github.com"


def token_from_env_or_file():
    token = os.environ.get("GITHUB_TOKEN") or os.environ.get("GH_TOKEN")
    if token:
        return token.strip()

    candidates = [
        os.path.expanduser("~/.config/gh-token"),
        os.path.join(os.environ.get("USERPROFILE", os.path.expanduser("~")), ".config", "gh-token"),
    ]
    for path in candidates:
        if os.path.exists(path):
            with open(path, encoding="utf-8") as f:
                text = f.read().strip()
            if text:
                return text
    return None


def api_get(url, token, timeout=60):
    req = urllib.request.Request(url)
    req.add_header("Authorization", "Bearer %s" % token)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("User-Agent", "worktools-fetch-ipa")
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return resp.read()


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    """不让 urllib 自动跟跳转 —— 我们要自己拿着 Location 去下载。"""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def download_artifact(url, token, zip_path):
    """下载 artifact 的 zip。

    要点：**跳转后的那个地址不能带 Authorization 头**。
    GitHub 把 artifact 存在 Azure Blob 上，那个链接自带签名（?sig=...）；
    再带上 Bearer 头的话 Blob 会报 `InvalidAuthenticationInfo`。
    所以这里分两步：先问 GitHub 要跳转地址，再干干净净地去取。

    （走 --proxy 时 gh-proxy 会自己跟完跳转、直接返回字节，
      这时响应是 200 而不是 3xx，下面也兼容。）
    """
    req = urllib.request.Request(url)
    req.add_header("Authorization", "Bearer %s" % token)
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("User-Agent", "worktools-fetch-ipa")

    opener = urllib.request.build_opener(_NoRedirect)
    try:
        resp = opener.open(req, timeout=120)
    except urllib.error.HTTPError as exc:
        if exc.code not in (301, 302, 303, 307, 308):
            raise
        location = exc.headers.get("Location")
        if not location:
            raise
        # 关键：不带任何 Authorization 头
        with urllib.request.urlopen(location, timeout=900) as r, open(zip_path, "wb") as out:
            return _copy(r, out)

    with resp:
        with open(zip_path, "wb") as out:
            return _copy(resp, out)


def _copy(resp, out):
    total = 0
    while True:
        chunk = resp.read(1 << 16)
        if not chunk:
            break
        out.write(chunk)
        total += len(chunk)
        sys.stdout.write("\r  %.1f MB" % (total / 1024 / 1024))
        sys.stdout.flush()
    print()
    return total


def main():
    args = [a for a in sys.argv[1:]]
    base = PROXY_API if ("--proxy" in args or os.environ.get("GH_PROXY")) else API

    token = token_from_env_or_file()
    if not token:
        print("找不到 GitHub token。下载 artifact 必须认证（公开仓库也一样）。")
        print("  设环境变量 GITHUB_TOKEN=ghp_xxx  或者写一个 ~/.config/gh-token 文件。")
        print("  token 在 <https://github.com/settings/tokens> 生成，勾 'repo' 就行。")
        return 1

    # 1) 最新一次 CI 运行
    runs_url = "%s/repos/%s/actions/runs?branch=%s&per_page=5" % (base, REPO, BRANCH)
    try:
        import json
        runs = json.loads(api_get(runs_url, token).decode("utf-8"))
    except Exception as exc:
        print("拿不到 CI 运行列表：%s" % exc)
        return 1

    candidates = [r for r in runs.get("workflow_runs", []) if r.get("head_branch") == BRANCH]
    if not candidates:
        print("没找到 %s 分支上的 CI 运行。" % BRANCH)
        return 1

    chosen = None
    artifact = None
    for run in candidates:
        arts_url = "%s/repos/%s/actions/runs/%s/artifacts" % (base, REPO, run["id"])
        try:
            arts = json.loads(api_get(arts_url, token).decode("utf-8"))
        except Exception:
            continue
        for a in arts.get("artifacts", []):
            if a.get("name") == ARTIFACT_NAME:
                chosen, artifact = run, a
                break
        if artifact:
            break

    if not artifact:
        print("最近几次 CI 里都没找到 %s 这个 artifact。" % ARTIFACT_NAME)
        print("（真机包那个 job 可能还没跑完，或者失败了 —— 去 Actions 页面看看）")
        return 1

    print("CI 运行 %s（%s）" % (chosen["id"], chosen["head_commit"]["message"].splitlines()[0][:60]))
    print("artifact：%s（%.1f MB）" % (artifact["name"], artifact["size_in_bytes"] / 1024 / 1024))

    # 2) 下载
    out_dir = os.path.join("build", "ipa")
    os.makedirs(out_dir, exist_ok=True)
    zip_path = os.path.join(out_dir, "artifact.zip")

    url = "%s/repos/%s/actions/artifacts/%s/zip" % (base, REPO, artifact["id"])
    print("下载中…")
    try:
        download_artifact(url, token, zip_path)
    except Exception as exc:
        print("下载失败：%s" % exc)
        return 1

    with zipfile.ZipFile(zip_path) as z:
        names = z.namelist()
        ipas = [n for n in names if n.lower().endswith(".ipa")]
        if not ipas:
            print("artifact 里没有 ipa：%s" % names)
            return 1
        for n in ipas:
            target = os.path.join(out_dir, os.path.basename(n))
            with z.open(n) as src, open(target, "wb") as out:
                out.write(src.read())
            print("解出：%s（%.1f MB）" % (target, os.path.getsize(target) / 1024 / 1024))
            ipa_path = target

    # 3) 验一遍
    print("验架构…")
    import check_ipa
    problems, notes = [], []
    check_ipa.check_ipa_file(ipa_path, problems, notes)
    for n in notes:
        print("提示：%s" % n)
    if problems:
        print("有问题：")
        for p in problems:
            print("  [FAIL] %s" % p)
        return 1
    print("[OK] 是能装到 iPhone 上的真机包。")
    print()
    print("下一步：拿 Sideloadly 选这个 ipa + 你的 Apple ID 装到 iPhone。")
    print("详细步骤见 docs/RUN-ON-IPHONE.md")
    return 0


if __name__ == "__main__":
    sys.exit(main())
