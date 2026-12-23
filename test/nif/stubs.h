/* what src/lcd_nif.c needs of AtomVM and Zephyr, enough to run its drawing on the host: the ops it writes are printed */
#pragma once
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef intptr_t term;
typedef int64_t avm_int64_t;
typedef struct { int heap; } Context;
struct Nif { struct { int type; } base; term (*nif_ptr)(Context *, int, term *); };
enum { NIFFunctionType, MEMORY_GC_OK };
#define OK_ATOM 0
#define FALSE_ATOM 0
#define BADARG_ATOM (-1)
#define OUT_OF_MEMORY_ATOM (-1)
#define RAISE_ERROR(e) do { puts("error"); return (e); } while (0)
#define VALIDATE_VALUE(v, check) do { if (!check(v)) { RAISE_ERROR(BADARG_ATOM); } } while (0)
#define UNUSED(x) (void) (x)
#define UNLIKELY(x) (x)
#define TUPLE_SIZE(n) (n)
#define BIT(n) (1u << (n))
#define MIN(a, b) ((a) < (b) ? (a) : (b))
#define CLAMP(v, lo, hi) ((v) < (lo) ? (lo) : (v) > (hi) ? (hi) : (v))
#define REGISTER_NIF_COLLECTION(name, init, destroy, get) const struct Nif *(*name##_nifs)(const char *) = get;

static inline bool term_is_integer(term t) { (void) t; return true; }
static inline bool term_is_binary(term t) { (void) t; return true; }
static inline bool term_is_list(term t) { (void) t; return true; }
static inline bool term_is_nonempty_list(term t) { (void) t; return false; }
static inline bool term_is_int64(term t) { (void) t; return true; }
static inline term term_get_list_head(term t) { return t; }
static inline term term_get_list_tail(term t) { return t; }
static inline avm_int64_t term_maybe_unbox_int64(term t) { return t; }
static inline int term_to_int(term t) { return (int) t; }
static inline term term_from_int(int i) { return i; }
static inline const char *term_binary_data(term t) { return (const char *) t; }
static inline size_t term_binary_size(term t) { return strlen((const char *) t); }
static inline int memory_ensure_free(Context *c, int n) { (void) c; (void) n; return MEMORY_GC_OK; }
static inline term *term_alloc_tuple(int n, int *heap) { static term t[2]; (void) n; (void) heap; return t; }
#define term_put_tuple_element(t, i, v) printf("%d\n", (int) (v))

enum { CSR_HLS_ILI9486_ROOM_ADDR, CSR_HLS_ILI9486_OP_ADDR, CSR_HLS_ILI9486_STATUS_ADDR, CSR_HLS_ILI9486_INIT_ADDR,
       CSR_HLS_ILI9486_TOUCH_ADDR, CSR_HLS_ILI9486_TOUCH_POP_ADDR, CSR_HLS_ILI9486_DIV_ADDR };

/* the raw values the touch gives, in the order of the reading */
extern int touch_values[12];
static int touch_at = 12;

static inline uint32_t sys_read32(int reg)
{
    switch (reg) {
    case CSR_HLS_ILI9486_ROOM_ADDR: return 512;
    case CSR_HLS_ILI9486_STATUS_ADDR: return 3;
    case CSR_HLS_ILI9486_TOUCH_ADDR: return touch_at < 12 ? (uint32_t) touch_values[touch_at] | 1u << 16 : 0;
    default: return 0;
    }
}

static inline void sys_write32(uint32_t v, int reg)
{
    if (reg == CSR_HLS_ILI9486_OP_ADDR) {
        printf("%u\n", v);
        touch_at = v >> 28 == 11 ? 0 : 12;
    } else if (reg == CSR_HLS_ILI9486_TOUCH_POP_ADDR) {
        touch_at++;
    }
}
static inline void k_yield(void) { }
static inline void k_msleep(int ms) { (void) ms; }
static inline int64_t k_uptime_get(void) { return 0; }
