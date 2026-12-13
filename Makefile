SHELL := /bin/bash

.PHONY: build install uninstall clean

build:
	./scripts/build.sh

install:
	./scripts/install.sh

uninstall:
	./scripts/uninstall.sh

clean:
	rm -rf .tmp dist
