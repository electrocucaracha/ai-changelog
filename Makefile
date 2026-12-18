.PHONY: help install install-dev lint format test func mutation clean run lock
# SPDX-license-identifier: Apache-2.0
##############################################################################
# Copyright (c) 2026
# All rights reserved. This program and the accompanying materials
# are made available under the terms of the Apache License, Version 2.0
# which accompanies this distribution, and is available at
# http://www.apache.org/licenses/LICENSE-2.0
##############################################################################

DOCKER_CMD ?= $(shell which docker 2> /dev/null || which podman 2> /dev/null || echo docker)

help:
	@echo "Available targets:"
	@echo "  test  - Run tests using tox"
	@echo "  func  - Run functional Deepeval summarization tests"
	@echo "  lint  - Run linters using super-linter and tox"
	@echo "  fmt   - Format code using shfmt, yamlfmt, prettier, and tox lint"
	@echo "  clean - Remove build artifacts and caches"
	@echo "  run   - Run the application (requires REPO_PATH)"
	@echo "  mutation - Run mutation tests using mutmut"
	@echo "  help  - Show this help message"

.PHONY: test
test: clean
	command -v uvx > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	command -v uv > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	uv sync --extra test
	uvx tox
	@echo "Tests complete!"

.PHONY: mutation
mutation:
	command -v uv > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	uv sync --extra test
	uv run mutmut run
	uv run mutmut results
	@echo "Mutation tests complete!"

.PHONY: func
func:
	command -v uv > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	uv sync --extra test --extra eval
	AI_CHANGELOG_DEEPEVAL_RUN=1 uv run --extra eval pytest tests/test_deepeval_summarization.py -m "integration and slow" -s
	@echo "Functional tests complete!"

.PHONY: lint
lint: clean lock-check
	sudo -E $(DOCKER_CMD) run --rm -v $$(pwd):/tmp/lint \
	-e RUN_LOCAL=true \
	-e LINTER_RULES_PATH=/ \
	-e DEFAULT_BRANCH=main \
	ghcr.io/super-linter/super-linter
	command -v uvx > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	uvx tox -e lint-check
	@echo "Lint complete!"

.PHONY: fmt
fmt: clean
	command -v shfmt > /dev/null || curl -s "https://i.jpillora.com/mvdan/sh!!?as=shfmt" | bash
	shfmt -l -w -s -i 4 .
	command -v yamlfmt > /dev/null || curl -s "https://i.jpillora.com/google/yamlfmt!!" | bash
	yamlfmt -dstar **/*.{yaml,yml}
	command -v textlint > /dev/null && npm list --global --depth=0 textlint-rule-terminology > /dev/null 2>&1 || sudo npm install --global textlint textlint-rule-terminology
	textlint . --fix
	command -v prettier > /dev/null || npm install prettier
	npx prettier . --write
	find . -type d \( -name .git -o -name node_modules \) -prune -o \
		-type f \( -name '*.md' -o -name '*.mdown' -o -name '*.markdown' \) \
		-print0 | xargs -0 npx --yes markdownlint-cli@0.50.1
	command -v uvx > /dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
	uvx tox -e lint
	$(MAKE) lock-check
	@echo "Format complete!"

.PHONY: lock-check
lock-check:
	uv lock --check

.PHONY: clean
clean:
	find . -type d -name '__pycache__' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name '.pytest_cache' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name '.tox' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name 'htmlcov' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name 'build' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name 'dist' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name '*.egg-info' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name '.ruff_cache' -exec rm -rf {} + 2>/dev/null || true
	find . -type d -name 'node_modules' -exec rm -rf {} + 2>/dev/null || true
	find . -type f -name '.coverage' -exec rm -f {} + 2>/dev/null || true
	find . -type f -name '*.pyc' -exec rm -f {} + 2>/dev/null || true
	find . -type f -name '*.pyo' -exec rm -f {} + 2>/dev/null || true
	find . -type f -name '*.pyd' -exec rm -f {} + 2>/dev/null || true
	rm -rf .venv
	@echo "Clean complete!"

.PHONY: run
run:
	@if [ -z "$(REPO_PATH)" ]; then \
		echo "Error: REPO_PATH not set"; \
		echo "Usage: make run REPO_PATH=/path/to/repo"; \
		exit 1; \
	fi
	uvx --from . ai-changelog $(REPO_PATH) $(ARGS)

.DEFAULT_GOAL := help
