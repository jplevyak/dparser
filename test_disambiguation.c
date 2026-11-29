/* Tests D_Parser.disambiguation_fn: the parser reports the decisions it
   makes by itself (here rule priority and associativity), and parses as
   before. */
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include "d.h"
#include "gram.h"
#include "mkdparse.h"

static int failures = 0;
#define CHECK(c, what)              \
  do {                              \
    if (!(c)) {                     \
      printf("FAILED: %s\n", what); \
      ++failures;                   \
    }                               \
  } while (0)

static char seen[16][64];
static int nseen = 0;

static void on_decision(D_Parser *p, const D_Disambiguation *d) {
  (void)p;
  if (nseen >= 16) return;
  int n = (int)(d->end - d->start_loc.s);
  while (n > 0 && d->start_loc.s[n - 1] == ' ') --n;
  snprintf(seen[nseen++], sizeof(seen[0]), "%d %s %.*s", (int)d->kind,
           d->child_position == 0 ? "left" : d->child_position == 1 ? "right" : "-", n, d->start_loc.s);
}

static int has(const char *s) {
  for (int i = 0; i < nseen; ++i)
    if (!strcmp(seen[i], s)) return 1;
  return 0;
}

static D_ParserTables *tables_for(const char *grammar) {
  Grammar *g = new_D_Grammar((char *)"-");
  g->set_op_priority_from_rule = 1;
  g->right_recursive_BNF = 0;
  g->states_for_whitespace = 1;
  g->tokenizer = 0;
  g->longest_match = 0;
  g->save_parse_tree = 1;
  g->scanner_blocks = 4;
  g->scanner_block_size = 0;
  strcpy(g->grammar_ident, "gram");
  g->write_pathname = (char *)"-";
  /* MALLOC / FREE, not strdup / free: d.h maps them for every build mode
     (under D_USE_GC, free is poisoned and FREE is GC_FREE). */
  char *copy = (char *)MALLOC(strlen(grammar) + 1);
  strcpy(copy, grammar);
  mkdparse_from_string(g, copy);
  unsigned char *buf = NULL;
  unsigned int len = 0;
  int rc = write_binary_tables_to_string(g, &buf, &len);
  free_D_Grammar(g);
  FREE(copy);
  if (rc < 0) return NULL;
  BinaryTables *bt = read_binary_tables_from_string(buf, len, NULL, NULL);
  return bt ? bt->parser_tables_gram : NULL;
}

int main(void) {
  D_ParserTables *t = tables_for(
      "E : E '-' E $left 1 | E '*' E $left 2 | \"[0-9]+\";\n");
  CHECK(t != NULL, "grammar compiles");
  if (!t) return 1;

  /* Without the callback nothing changes. */
  char in1[] = "1 - 2 - 3 * 4";
  D_Parser *p = new_D_Parser(t, 0);
  p->save_parse_tree = 1;
  D_ParseNode *pn = dparse(p, in1, (int)strlen(in1));
  CHECK(pn && p->syntax_errors == 0, "parses without the callback");
  if (pn) free_D_ParseNode(p, pn);
  free_D_Parser(p);

  /* With it, each derivation that priority or associativity rules out is
     reported, with the child that could not appear there. */
  char in2[] = "1 - 2 - 3 * 4";
  p = new_D_Parser(t, 0);
  p->save_parse_tree = 1;
  p->disambiguation_fn = on_decision;
  pn = dparse(p, in2, (int)strlen(in2));
  CHECK(pn && p->syntax_errors == 0, "parses with the callback");
  CHECK(has("2 right 1 - 2 - 3"), "1 - (2 - 3): right child of the same priority, left associative");
  CHECK(has("2 left 2 - 3 * 4"), "(2 - 3) * 4: left child of lower priority");
  for (int i = 0; i < nseen; ++i) CHECK(strncmp(seen[i], "2 ", 2) == 0, "only rule-priority decisions");
  if (pn) free_D_ParseNode(p, pn);
  free_D_Parser(p);

  if (failures) {
    for (int i = 0; i < nseen; ++i) printf("  seen: %s\n", seen[i]);
    return 1;
  }
  printf("disambiguation callback tests passed (%d decisions)\n", nseen);
  return 0;
}
