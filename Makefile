## Makefile

all:

REPO_USER    := conao3
PACKAGE_NAME := satysfi-mode
REPO_NAME    := satysfi-mode.el

EMACS        ?= emacs
BATCH        := $(EMACS) -Q --batch
EL           := $(PACKAGE_NAME).el

GIT_HOOKS    := pre-commit

##################################################

.PHONY: all git-hook help build lint test clean

all: git-hook help

git-hook: $(GIT_HOOKS:%=.git/hooks/%)

.git/hooks/%: git-hooks/%
	cp -a $< $@

help:
	$(info )
	$(info Commands)
	$(info ========)
	$(info   - make          # Install git-hook to your local .git folder)
	$(info   - make build    # Compile Elisp files)
	$(info   - make lint     # Run checkdoc and package-lint)
	$(info   - make test     # Compile Elisp files and test $(PACKAGE_NAME))
	$(info )
	$(info Cleaning)
	$(info ========)
	$(info   - make clean    # Clean compiled files)
	$(info )
	$(info See https://github.com/$(REPO_USER)/$(REPO_NAME)#contribution)
	$(info )

##############################

build:
	$(BATCH) --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile $(EL)

lint:
	$(BATCH) -l checkdoc $(EL) -f checkdoc-batch
	$(BATCH) -f package-initialize -l package-lint --eval '(setq package-lint-fail-on-warnings t)' -f package-lint-batch-and-exit $(EL)

test: build
	$(BATCH) -L . -l $(PACKAGE_NAME)-tests.el -f ert-run-tests-batch-and-exit

clean:
	rm -f $(EL)c
