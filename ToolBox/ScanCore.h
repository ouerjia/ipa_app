#ifndef SCAN_CORE_H
#define SCAN_CORE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/*
 * 文档扫描的像素处理内核（纯 C，无框架依赖）。
 * filter: 0 原图 / 1 增强 / 2 灰度 / 3 黑白
 * brightness -50…50, contrast -50…50, shadow 0…100,
 * whiten 0…100, sharpen 0…100, saturation -100…100
 * 就地处理 RGBA8 缓冲区（非预乘），alpha 不变。
 */
void scan_apply_look(uint8_t *rgba, int width, int height, int filter,
                     float brightness, float contrast, float shadow,
                     float whiten, float sharpen, float saturation);

#ifdef __cplusplus
}
#endif

#endif
