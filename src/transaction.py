"""The same transaction is exercised on test copies and the installed bundle."""

import ctypes
import fcntl
import hashlib
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import time

os.environ["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
LIBRARY = Path("/Library")
LIVE = LIBRARY / "Input Methods/WeType.app"
LIB = "WeTypeCandidateGlass.dylib"
original_hash = "6973aa7da162c418fc1b9e0ef9a2e21225c332b22c4cf4834863fb5e8cc729a2"


def require(ok, msg):
    if not ok:
        raise SystemExit(msg)


def run(*args):
    return subprocess.check_output(args).decode().strip()


def digest(root):
    h = hashlib.sha256()
    for p in sorted(root.rglob("*")):
        k = p.relative_to(root).as_posix()
        if p.is_symlink():
            value = "link:" + os.readlink(p)
        elif p.is_dir():
            value = "dir"
        elif p.is_file():
            value = hashlib.sha256(p.read_bytes()).hexdigest()
        else:
            raise SystemExit(k)
        h.update((k + "\0" + value + "\0").encode())
    return h.hexdigest()


def verify(p):
    require(p.is_dir() and not p.is_symlink(), f"缺少可信目录 {p}")
    info = plistlib.loads((p / "Contents/Info.plist").read_bytes())
    require(
        [
            info.get(x)
            for x in (
                "CFBundleIdentifier",
                "CFBundleShortVersionString",
                "CFBundleVersion",
            )
        ]
        == ["com.tencent.inputmethod.wetype", "3.0.3", "697"],
        "版本或标识不符",
    )
    run("codesign", "--verify", "--strict", "--deep", "--all-architectures", p)
    return digest(p)


def original(p):
    require(verify(p) == original_hash, "原包校验失败")
    run(
        "codesign",
        "--verify",
        '-R=anchor apple generic and certificate leaf[subject.OU] = "88L2Q4487U"',
        p,
    )


def ent(p):
    return plistlib.loads(
        subprocess.check_output(["codesign", "-d", "--entitlements", "-", "--xml", p])
    )


def details(p):
    return subprocess.check_output(
        ["codesign", "-dvv", p], stderr=subprocess.STDOUT
    ).decode()


def check_stage(stage, backup):
    h = verify(stage)
    require(
        ent(stage) == ent(backup)
        and not ent(stage).get("com.apple.security.cs.disable-library-validation"),
        "权限变化",
    )
    meta = details(stage)
    require(
        any(
            "Authority=" + k + ":" in meta
            for k in ("Apple Development", "Developer ID Application")
        )
        and "runtime)" in meta,
        "主签名异常",
    )
    match = re.search(r"^TeamIdentifier=([A-Z0-9]{10})$", meta, re.M)
    require(match, "无团队签名")
    team = match.group(1)
    binary = stage / "Contents/MacOS/WeType"
    deps = run("otool", "-L", binary)
    require(
        deps.count(LIB) == 1 and run("lipo", "-archs", binary) == "arm64", "加载项异常"
    )
    for dep in re.findall(
        r"^\s+@(?:rpath/|executable_path/\.\./Frameworks/)(\S+)", deps, re.M
    ):
        require(
            "TeamIdentifier=" + team + "\n"
            in details(stage / "Contents/Frameworks" / dep),
            "签名团队不一致 " + dep,
        )
    return h


def swap(a, b):
    rename = ctypes.CDLL(None, use_errno=True).renamex_np
    rename.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint]
    if rename(os.fsencode(a), os.fsencode(b), 2):
        code = ctypes.get_errno()
        raise OSError(code, os.strerror(code))


def idle():
    return not any(
        "WeType.app/Contents/" in line or Path(line).name == "WeType"
        for line in run("ps", "-axo", "comm=").splitlines()
    )


def slot(library, checksum):
    require(re.fullmatch("[0-9a-f]{64}", checksum), "无效的应用摘要")
    return library / (".WeTypeGlass-697-" + checksum)


def owned(directory):
    return (
        directory.is_dir()
        and not directory.is_symlink()
        and directory.stat().st_uid == 0
        and directory.stat().st_mode & 0o077 == 0
    )


def transaction(target, library, action, src, checksum, ready):
    """Use the root-owned slot name as the receipt. Restore swaps the original back."""
    folder = slot(library, checksum)
    incoming = folder / "WeType.app"
    require(action in ("apply", "restore") and checksum != original_hash, "无效操作")
    installing = action == "apply"
    if installing:
        original(target)
        require(not folder.exists(), "已有同名备份，停止覆盖")
        folder.mkdir(mode=0o700)
        try:
            run("ditto", src, incoming)
            require(incoming.is_dir() and not incoming.is_symlink(), "暂存包不是目录")
            for child in incoming.rglob("*"):
                if child.is_symlink():
                    require(
                        not os.path.isabs(os.readlink(child))
                        and incoming.resolve(strict=True) in child.resolve(strict=True).parents,
                        "暂存包包含外部链接",
                    )
            if os.geteuid() == 0:
                run("chown", "-Rh", "root:wheel", incoming)
                run("chmod", "-R", "go-w", incoming)
            require(check_stage(incoming, target) == checksum, "签名副本已变化")
        except BaseException:
            shutil.rmtree(folder)
            raise
    else:
        require(folder.is_dir() and not folder.is_symlink(), "没有找到受保护的原版")
        original(incoming)
        require(verify(target) == checksum, "当前版本与安装记录不符")
    before, after = (
        (original_hash, checksum) if installing else (checksum, original_hash)
    )
    try:
        require(
            verify(target) == before and verify(incoming) == after, "交换前校验失败"
        )
        ready()
    except BaseException:
        if installing:
            shutil.rmtree(folder)
        raise
    swap(target, incoming)
    try:
        require(
            verify(target) == after and verify(incoming) == before, "交换后校验失败"
        )
    except BaseException:
        swap(target, incoming)
        raise
    if not installing:
        # Keep the previous build for recovery, but retire its active receipt.
        folder.rename(library / (".WeTypeGlass-retired-" + os.urandom(12).hex()))


def admin():
    require(os.geteuid() == 0, "需要管理员授权")
    action, src, checksum, name = sys.argv[1:]
    require(re.fullmatch(r"\.WeTypeGlass-ready-[0-9a-f]{24}", name), "无效标志")
    marker = LIBRARY / name
    lock = os.open(
        "/Library/.WeTypeGlass.lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600
    )
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    if action == "restore":
        require(owned(slot(LIBRARY, checksum)), "备份属主或权限异常")

    def ready():
        marker.touch(exist_ok=False)
        try:
            for _ in range(120):
                if idle():
                    return
                time.sleep(0.1)
            raise SystemExit("输入法进程未退出，请关闭设置、反馈或其他登录会话后重试")
        finally:
            marker.unlink()

    transaction(LIVE, LIBRARY, action, src, checksum, ready)
    if action == "apply":
        print("已保护原版", slot(LIBRARY, checksum))
