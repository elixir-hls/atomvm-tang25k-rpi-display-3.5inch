/* one call of a NIF of src/lcd_nif.c: fill X Y W H COLOR | text X Y TEXT FG BG SCALE | touch 12 raw values.
 * Prints the ops, a line each, then for text the next x, for touch x and y. */
#include "../../src/lcd_nif.c"
#include <stdlib.h>

int touch_values[12];

int main(int argc, char **argv)
{
    Context ctx = { 0 };
    term a[6];
    if (!strcmp(argv[1], "touch")) {
        for (int i = 0; i < 12; i++) {
            touch_values[i] = atoi(argv[2 + i]);
        }
        nif_lcd_touch(&ctx, 0, a);
        return 0;
    }
    bool text = !strcmp(argv[1], "text");
    for (int i = 2; i < argc; i++) {
        a[i - 2] = text && i == 4 ? (term) argv[i] : atoi(argv[i]);
    }
    if (text) {
        printf("%d\n", (int) nif_lcd_text(&ctx, 6, a));
    } else {
        nif_lcd_fill(&ctx, 5, a);
    }
    return 0;
}
