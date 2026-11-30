#pragma once
#include <stddef.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct { double speed, angle; } Motion;

const char* allocate_motion(Motion** motions, size_t count);
void free_motion(Motion* motions);
const char* step(Motion* motions, size_t count, double dt_s);

#ifdef __cplusplus
}
#endif
