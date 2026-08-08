# Makefile for Phase 1 Tests
# اختبارات المرحلة 1
#
# Author: Ahmad Ali Parr
# License: Sovereign Source

CC = gcc
CFLAGS = -Wall -Wextra -O2 -std=c11 -I../../kernel-module
LDFLAGS = -lpthread

TESTS = test_ring_buffer

all: $(TESTS)

test_ring_buffer: test_ring_buffer.c
	$(CC) $(CFLAGS) -o $@ $< $(LDFLAGS)

run: all
	@echo "═══════════════════════════════════════════════════════"
	@echo "  Running Phase 1 Tests..."
	@echo "═══════════════════════════════════════════════════════"
	@./test_ring_buffer

clean:
	rm -f $(TESTS) *.o

.PHONY: all run clean
