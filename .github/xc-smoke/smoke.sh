#!/bin/sh
# ofd-converter 冒烟测试。用法：sh smoke.sh <程序> <样本目录> <期望版本>
# 只用老系统自带的命令（sh / grep / od），在 ubuntu:16.04、debian:10 的空容器里就能跑。
set -eu
EXE=$1; DIR=$2; VER=$3
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
fail() { echo "失败：$*" >&2; exit 1; }

# magic <文件> <十六进制文件头>
magic() {
  [ -s "$1" ] || fail "没有生成 $1"
  got=$(od -An -tx1 -N4 "$1" | tr -d ' \n')
  [ "$got" = "$2" ] || fail "$1 文件头是 $got，应为 $2"
}
conv() {
  echo "转换：$*"
  "$EXE" "$@" || fail "转换 $* 退出码 $?"
}

got=$("$EXE" --version | tr -d '\r')
[ "$got" = "$VER" ] || fail "版本是 $got，应为 $VER"

conv "$DIR/smoke.ofd" "$T/a.pdf";                     magic "$T/a.pdf" 25504446
conv --pdf-embed-external-fonts "$DIR/smoke.ofd" "$T/a2.pdf"; magic "$T/a2.pdf" 25504446
conv "$T/a.pdf" "$T/b.ofd";                           magic "$T/b.ofd" 504b0304
conv "$T/b.ofd" "$T/c.pdf";                           magic "$T/c.pdf" 25504446
conv "$T/b.ofd" "$T/d.docx";                          magic "$T/d.docx" 504b0304
conv -page 1 "$T/b.ofd" "$T/e.png";                   magic "$T/e.png" 89504e47
conv "$T/b.ofd" "$T/f.txt"
for w in 统信测试 麒麟测试 "smoke test"; do
  LC_ALL=C grep -qF "$w" "$T/f.txt" || { cat "$T/f.txt"; fail "往返转换后找不到文字「$w」"; }
done

# 中文加空格的路径
mkdir "$T/中文 目录"
cp "$DIR/smoke.ofd" "$T/中文 目录/测试 文件.ofd"
conv "$T/中文 目录/测试 文件.ofd" "$T/中文 目录/输出.pdf"; magic "$T/中文 目录/输出.pdf" 25504446

# 坏文件必须报错（退出码 1），不能当成功
echo broken > "$T/bad.pdf"
rc=0; "$EXE" "$T/bad.pdf" "$T/bad.ofd" 2>/dev/null || rc=$?
[ "$rc" = 1 ] || fail "坏文件的退出码是 $rc，应为 1"

echo "冒烟测试通过"
