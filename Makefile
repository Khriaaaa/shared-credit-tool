PYTHON ?= python
MCP_PORT ?= 8765
MCP_ARGS ?=

.PHONY: install start stdio test lint typecheck

install:
	$(PYTHON) -m pip install -e ".[dev,image]"

start:
	$(PYTHON) -m shared_credit_tool --port $(MCP_PORT) $(MCP_ARGS)

stdio:
	$(PYTHON) -m shared_credit_tool --stdio $(MCP_ARGS)

test:
	$(PYTHON) -m unittest discover -s tests -p "test_*.py"

lint:
	$(PYTHON) -m ruff check shared_credit_tool tests

typecheck:
	$(PYTHON) -m mypy --python-version 3.11 shared_credit_tool
