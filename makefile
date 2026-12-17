.SILENT:
.PHONY: build clean test

CC      = cc
CFLAGS  = -Wall -Wextra -pedantic -std=c11

build: bin/repeat

bin/repeat: src/repeat.c
	mkdir -p bin
	$(CC) $(CFLAGS) -o bin/repeat src/repeat.c

clean:
	rm -rf bin

test: bin/repeat
	sh tst/run.sh bin/repeat
