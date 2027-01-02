#!/bin/zsh
set -eu
umask 077
cd -- "${0:A:h}"
mkdir -p build
clang -O2 -fobjc-arc -Wall -Werror -ISources Sources/Live.m Tests/LiveTest.m -framework Foundation -o build/live-test
build/live-test
clang -O2 -fobjc-arc -Wall -Werror -ISources Sources/Reading.m Tests/ReadingTest.m -framework Foundation -o build/reading-test
build/reading-test
clang -O2 -fobjc-arc -Wall -Werror -ISources Sources/{Controls,Reading,Live}.m Tests/PanelTest.m -framework AppKit -o build/panel-test
build/panel-test
case "${1:-}" in
  '') ;;
  --read)
    clang -O2 -fobjc-arc -Wall -Werror -DDB_TEST -ISources Sources/DDC.m Tests/read.m -framework Foundation -framework IOKit -o build/read
    build/read ;;
  *) echo '用法  zsh test.sh [--read]' >&2; exit 2 ;;
esac
