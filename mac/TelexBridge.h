#include <stdint.h>
#include <stdbool.h>
#include <stddef.h>

void *telex_new(void);
void telex_free(void *engine);
void telex_reset(void *engine);
size_t telex_word_length(const void *engine);
const uint8_t *telex_feed(void *engine, uint8_t key, size_t *deleted, size_t *byte_count);
void telex_configure(void *engine, uint8_t method, bool modern, bool restore_english);
