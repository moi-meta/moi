#include "input/clipboard.h"

int moi_put_html(const char *plain, const char *html) { return moi_selection_write(plain, html); }
char *moi_read_html(void) { return moi_selection_read(); }
