#!/bin/zsh
set -eu
umask 077
cd -- "${0:A:h}"
mkdir -p build
clang -O2 -fobjc-arc -Wall -Werror -ISources Sources/Live.m Tests/LiveTest.m -framework Foundation -o build/live-test
build/live-test
case "${1:-}" in
  '') ;;
  --read)
    clang -O2 -fobjc-arc -Wall -Werror -DDB_TEST -ISources Sources/DDC.m Tests/read.m -framework Foundation -framework IOKit -o build/read
    build/read ;;
  *) echo '用法  zsh test.sh [--read]' >&2; exit 2 ;;
esac
