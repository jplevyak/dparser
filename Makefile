# Makefile for D_Parser

D_DEBUG ?= 0
D_OPTIMIZE ?= 1
D_PROFILE ?= 0
D_USE_GC ?= 0
D_LEAK_DETECT ?= 0
D_USE_FREELISTS ?= 1

MAJOR=1
MINOR=41
RELEASE=$(MAJOR).$(MINOR)

CC ?= gcc
PREFIX ?= /usr/local

.PHONY: test_spec_globals all gram test install myexample

OS_TYPE = $(shell uname -s | \
  awk '{ split($$1,a,"_"); printf("%s", a[1]);  }')
OS_VERSION = $(shell uname -r | \
  awk '{ split($$1,a,"."); sub("V","",a[1]); \
  printf("%d%d%d",a[1],a[2],a[3]); }')
ARCH = $(shell uname -m)
ifeq ($(ARCH),i386)
  ARCH = x86
endif
ifeq ($(ARCH),i486)
  ARCH = x86
endif
ifeq ($(ARCH),i586)
  ARCH = x86
endif
ifeq ($(ARCH),i686)
  ARCH = x86
endif

ifeq ($(ARCH),x86_64)
  CFLAGS += -fPIC
endif

ifeq ($(D_USE_GC),1)
CFLAGS += -DUSE_GC ${GC_CFLAGS}
ifeq ($(OS_TYPE),Darwin)
LIBS += -L/opt/homebrew/lib
endif
LIBS += -lgc
ifeq ($(OS_TYPE),Linux)
  LIBS += -ldl
endif
endif
ifeq ($(D_LEAK_DETECT),1)
CFLAGS += -DLEAK_DETECT ${GC_CFLAGS}
LIBS += -lleak
endif

ifdef D_USE_FREELISTS
CFLAGS += -DUSE_FREELISTS
endif

CFLAGS += -Wall
CXXFLAGS += -Wall -std=c++17

ifeq ($(D_DEBUG),1)
CFLAGS += -g -DD_DEBUG=1
endif

ifeq ($(D_OPTIMIZE),1)
CFLAGS += -O3 -Wno-strict-aliasing
ifeq ($(ARCH),x86)
ifneq ($(D_PROFILE),1)
CFLAGS += -fomit-frame-pointer
endif
endif
endif
ifeq ($(D_PROFILE),1)
CFLAGS += -pg
endif

C_STD := $(shell $(CC) -std=c23 -x c -c /dev/null -o /dev/null 2>/dev/null && echo -std=c23 || echo -std=c2x)
CFLAGS += $(C_STD) -pedantic
ifeq ($(OS_TYPE),Darwin)
CFLAGS += -I/opt/homebrew/include
endif
CFLAGS += -DD_MAJOR_VERSION=$(MAJOR) -DD_MINOR_VERSION=$(MINOR)
CXXFLAGS += -DD_MAJOR_VERSION=$(MAJOR) -DD_MINOR_VERSION=$(MINOR)

AUX_FILES = dparser/Makefile dparser/LICENSE.txt dparser/README.md dparser/CHANGES dparser/4calc.g dparser/4calc.in dparser/my.g dparser/my.c dparser/make_dparser.1 dparser/make_dparser.cat
TESTS = $(shell ls tests/*g tests/*[0-9] tests/*.check tests/*.flags)
TEST_FILES = dparser/parser_tests dparser/baseline $(TESTS:%=dparser/%)
PYTHON_FILES = dparser/python/Makefile dparser/python/dparser.pyx dparser/python/dparser_attrs.py dparser/python/README dparser/python/*.html dparser/python/contrib/d* dparser/python/tests/*.py
VERILOG_FILES = dparser/verilog/Makefile dparser/verilog/verilog.g dparser/verilog/README dparser/verilog/ambig.c \
dparser/verilog/main.c dparser/verilog/vparse.c dparser/verilog/vparse.h dparser/verilog/verilog_tests
TAR_FILES = $(AUX_FILES) $(TEST_FILES) $(PYTHON_FILES) $(VERILOG_FILES) \
dparser/grammar.g dparser/sample.g dparser/my.g

LIB_SRCS = arg.c parse.c scan.c dsymtab.c util.c read_binary.c dparse_tree.c dattr.c
LIB_OBJS = $(LIB_SRCS:%.c=%.o)

MK_LIB_SRCS = mkdparse.c write_tables.c grammar.g.c gram.c lex.c lr.c
MK_LIB_OBJS = $(MK_LIB_SRCS:%.c=%.o)

ifeq ($(D_USE_GC), 1)
LIBMKDPARSE = libmkdparse_gc.a
LIBDPARSE = libdparse_gc.a
else
LIBMKDPARSE = libmkdparse.a
LIBDPARSE = libdparse.a
endif

MAKE_PARSER_SRCS = make_dparser.c
MAKE_PARSER_OBJS = $(MAKE_PARSER_SRCS:%.c=%.o)

SAMPLE_GRAMMAR ?= sample.g
BASE_SAMPLE_PARSER_SRCS = sample_parser.c
SAMPLE_PARSER_SRCS = sample_parser.c $(SAMPLE_GRAMMAR).d_parser.c
SAMPLE_PARSER_OBJS = $(SAMPLE_PARSER_SRCS:%.c=%.o)

TEST_PARSER_SRCS = test_parser.c
TEST_PARSER_OBJS = $(TEST_PARSER_SRCS:%.c=%.o)

PYTHON_PARSER_SRCS = python_driver.c python.g.d_parser.c
PYTHON_PARSER_OBJS = $(PYTHON_PARSER_SRCS:%.c=%.o)

MAKE_DPARSER = ./make_dparser

EXECUTABLES = make_dparser
LIBRARIES = $(LIBMKDPARSE) $(LIBDPARSE)
INSTALL_LIBRARIES = $(LIBDPARSE)
INCLUDES = dparse.h dparse_tables.h dsymtab.h dparse_tree.h read_binary.h dparse.hpp dattr.h dattr.hpp
MANPAGES = make_dparser.1

EXECS = $(EXECUTABLES) sample_parser test_parser test_dsymtab test_fail_handler test_disambiguation test_cpp test_cpp_actions test_bounds test_state test_cpp_state test_attr test_cpp_attr
ifeq ($(OS_TYPE),CYGWIN)
EXEC_FILES = $(EXECS:%=%.exe)
EXECUTABLE_FILES = $(EXECUTABLES:%=%.exe)
else
EXEC_FILES = $(EXECS)
EXECUTABLE_FILES = $(EXECUTABLES)
endif

ALL_SRCS = $(MAKE_PARSER_SRCS) $(BASE_SAMPLE_PARSER_SRCS) $(LIB_SRCS) $(MK_LIB_SRCS)

all: $(EXECS) $(LIBRARIES) make_dparser.cat

debug:
	make clean
	D_DEBUG=1 D_OPTIMIZE=0 $(MAKE)

version:
	echo $(OS_TYPE) $(OS_VERSION)

test: test_cpp test_cpp_actions test_bounds test_state test_cpp_state test_attr test_cpp_attr test_dsymtab test_fail_handler test_disambiguation test_spec_globals test_python
	(MAKE=$(MAKE) ./parser_tests)
	./test_cpp
	./test_cpp_actions
	./test_bounds
	./test_state
	./test_cpp_state
	./test_attr
	./test_cpp_attr
	./test_dsymtab
	./test_fail_handler
	./test_disambiguation

# $g is read-only in speculative actions unless the grammar declares
# ${declare mutable_speculative_globals}: check that this is enforced in C and C++.
SPEC_GLOBALS_DIR = tests/spec_globals
test_spec_globals: make_dparser
	@set -e; d=$(SPEC_GLOBALS_DIR); \
	for g in read write mutable; do ./make_dparser -o $$d/$$g.g.d_parser.c $$d/$$g.g; done; \
	for cc in "$(CC) $(CFLAGS) -x c" "$(CXX) $(CXXFLAGS) -x c++"; do \
	  $$cc -I. -c -o /dev/null $$d/read.g.d_parser.c; \
	  $$cc -I. -c -o /dev/null $$d/mutable.g.d_parser.c; \
	  if $$cc -I. -c -o /dev/null $$d/write.g.d_parser.c 2>/dev/null; then \
	    echo "FAILED: $$cc allowed a speculative action to write \$$g"; exit 1; fi; \
	done; \
	rm -f $$d/*.d_parser.c; echo "speculative globals tests passed"

test-dsymtab: test_dsymtab
	./test_dsymtab

check: test

install:
	mkdir -p $(PREFIX)/bin
	cp -f $(EXECUTABLES) $(PREFIX)/bin
	mkdir -p $(PREFIX)/include
	cp -f $(INCLUDES) $(PREFIX)/include
	mkdir -p $(PREFIX)/lib
	cp -f $(INSTALL_LIBRARIES) $(PREFIX)/lib
ifneq ($(OS_TYPE),Darwin)
	mkdir -p $(PREFIX)/man/man1
	cp -f $(MANPAGES) $(PREFIX)/man/man1
endif

deinstall:
	rm $(EXECUTABLES:%=$(PREFIX)/bin/%)
	rm $(INCLUDES:%=$(PREFIX)/include/%)
	rm $(INSTALL_LIBRARIES:%=$(PREFIX)/lib/%)
	rm $(MANPAGES:%=$(PREFIX)/man/man1/%)

make_dparser: $(MAKE_PARSER_OBJS) $(LIBRARIES) version.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

$(LIBDPARSE): $(LIB_OBJS)
	ar crv $@ $^
	ranlib $@

$(LIBMKDPARSE): $(MK_LIB_OBJS)
	ar crv $@ $^
	ranlib $@

%.d_parser.c: % make_dparser
	$(MAKE_DPARSER) $<

sample_parser: $(SAMPLE_PARSER_OBJS) $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ version.c $(LIBS)

test_parser: $(TEST_PARSER_OBJS) $(LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ version.c $(LIBS)

TEST_CPP_OBJS = test_cpp.o sample.g.d_parser.o
test_cpp: $(TEST_CPP_OBJS) version.o $(INSTALL_LIBRARIES)
	$(CXX) $(CFLAGS) $(LDFLAGS) -std=c++17 -I. -o $@ $^ $(LIBS)

TEST_CPP_ACTIONS_OBJS = test_cpp_actions.o test_cpp_actions.g.d_parser.o

TEST_BOUNDS_OBJS = test_bounds.o test_bounds.g.d_parser.o
test_bounds: $(TEST_BOUNDS_OBJS) $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

TEST_STATE_OBJS = test_state.o test_state.g.d_parser.o test_state_ws.g.d_parser.o
test_state: $(TEST_STATE_OBJS) $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

test_state.g.d_parser.c: test_state.g make_dparser
	$(MAKE_DPARSER) -A -i state $<

test_state_ws.g.d_parser.c: test_state_ws.g make_dparser
	$(MAKE_DPARSER) -i state_ws $<

TEST_ATTR_OBJS = test_attr.o test_attr.g.d_parser.o
test_attr: $(TEST_ATTR_OBJS) $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

test_attr.g.d_parser.c test_attr.g.d_parser.h: test_attr.g make_dparser
	$(MAKE_DPARSER) -A -H 1 -i attr $<

test_attr.o: test_attr.g.d_parser.h

TEST_CPP_ATTR_OBJS = test_cpp_attr.o test_attr.g.d_parser.o
test_cpp_attr: $(TEST_CPP_ATTR_OBJS) version.o $(INSTALL_LIBRARIES)
	$(CXX) $(CFLAGS) $(LDFLAGS) -std=c++17 -I. -o $@ $^ $(LIBS)

test_cpp_attr.o: test_cpp_attr.cc test_attr.g.d_parser.h dattr.hpp
	$(CXX) $(CXXFLAGS) -std=c++17 -I. -c -o $@ $<

TEST_CPP_STATE_OBJS = test_cpp_state.o test_cpp_state.g.d_parser.o
test_cpp_state: $(TEST_CPP_STATE_OBJS) version.o $(INSTALL_LIBRARIES)
	$(CXX) $(CFLAGS) $(LDFLAGS) -std=c++17 -I. -o $@ $^ $(LIBS)

test_cpp_state.g.d_parser.c: test_cpp_state.g make_dparser
	$(MAKE_DPARSER) -i cpp_state $<

test_cpp_state.g.d_parser.o: test_cpp_state.g.d_parser.c
	$(CXX) $(CXXFLAGS) -I. -x c++ -c -o $@ $<

test_cpp_actions.g.d_parser.o: test_cpp_actions.g.d_parser.c
	$(CXX) $(CXXFLAGS) -I. -x c++ -c -o $@ $<

test_cpp_actions: $(TEST_CPP_ACTIONS_OBJS) version.o $(INSTALL_LIBRARIES)
	$(CXX) $(CFLAGS) $(LDFLAGS) -std=c++17 -I. -o $@ $^ $(LIBS)

test_dsymtab: test_dsymtab.o $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

test_fail_handler: test_fail_handler.o version.o $(LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

test_disambiguation: test_disambiguation.o version.o $(LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LIBS)

python_parser: $(PYTHON_PARSER_OBJS) $(INSTALL_LIBRARIES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ version.c $(LIBS)

test_python: python_parser
	./python_parser coverage.py
	bash tests/python_g/run

myexample: make_dparser
	$(MAKE_DPARSER) my.g
	cc -I/usr/local/include my.c my.g.d_parser.c -L/usr/local/lib -ldparse

gram: make_dparser
	$(MAKE_DPARSER) -i dparser_gram grammar.g
	mv grammar.g.d_parser.c grammar.g.c
	rm -f grammar.g.o
	$(MAKE) make_dparser

make_dparser.cat: make_dparser.1
	rm -f make_dparser.cat
	nroff -man make_dparser.1 | sed -e 's/.//g' > make_dparser.cat

tar:
	(cd ..;tar czf dparser-$(RELEASE)-src.tar.gz dparser/*.c dparser/*.h $(TAR_FILES))

bintar:
	(cd ..;tar czf d-$(RELEASE)-$(OS_TYPE)-bin.tar.gz $(AUX_FILES) $(LIBRARIES:%=dparser/%) $(INCLUDES:%=dparser/%) $(EXECUTABLE_FILES:%=dparser/%))

clean:
	\rm -f *.o core *.core *.gmon *.d_parser.c *.d_parser.h *.a $(EXEC_FILES) python_parser
	\rm -rf build .pytest_cache
	$(MAKE) -C python clean
	$(MAKE) -C rust clean

depend:
	./mkdep $(CFLAGS) $(ALL_SRCS)

-include .depend
