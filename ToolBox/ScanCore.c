/* 文档扫描像素内核：与网页版证件扫描同算法，纯 C 实现。 */

#include "ScanCore.h"

#include <math.h>
#include <stdlib.h>
#include <string.h>

#define FILTER_ORIGINAL 0
#define FILTER_ENHANCE 1
#define FILTER_GRAY 2
#define FILTER_BW 3

static inline float luma_of(uint8_t r, uint8_t g, uint8_t b) {
    return (r * 299.0f + g * 587.0f + b * 114.0f) / 1000.0f;
}

static inline uint8_t clamp_u8(float v) {
    if (v <= 0.0f) return 0;
    if (v >= 255.0f) return 255;
    return (uint8_t)(v + 0.5f);
}

/* 纸张亮度曲线：读纸面而不是死黑，先提亮再压一点黑场。 */
static void paper_curve_lut(const uint8_t *px, int total, int step,
                            float brightness, float contrast, uint8_t *lut) {
    long hist[256];
    memset(hist, 0, sizeof(hist));
    long count = 0;

    for (int p = 0; p < total; p += step) {
        int i = p << 2;
        float l = luma_of(px[i], px[i + 1], px[i + 2]);
        hist[(int)l]++;
        count++;
    }

    long paper = 255;
    long black = 0;
    long target_paper = (long)(count * 0.92);
    if (target_paper < 1) target_paper = 1;
    long acc = 0;
    for (int i = 0; i < 256; i++) {
        acc += hist[i];
        if (acc >= target_paper) { paper = i; break; }
    }
    long target_black = (long)(count * 0.01);
    if (target_black < 1) target_black = 1;
    acc = 0;
    for (int i = 0; i < 256; i++) {
        acc += hist[i];
        if (acc >= target_black) { black = i; break; }
    }
    if (black > 24) black = 24;

    float paper_f = (float)(paper < 1 ? 1 : paper);
    float gain = 250.0f / paper_f;
    if (gain < 1.0f) gain = 1.0f;
    if (gain > 1.5f) gain = 1.5f;
    float bright = (brightness / 100.0f) * 70.0f;
    float gain_c = 1.0f + contrast / 100.0f;

    for (int i = 0; i < 256; i++) {
        float lifted = (float)(i - black) * gain;
        lut[i] = clamp_u8((lifted - 128.0f) * gain_c + 128.0f + bright);
    }
}

static void plain_lut(float brightness, float contrast, uint8_t *lut) {
    float bright = (brightness / 100.0f) * 70.0f;
    float gain_c = 1.0f + contrast / 100.0f;
    for (int i = 0; i < 256; i++) {
        lut[i] = clamp_u8((i - 128.0f) * gain_c + 128.0f + bright);
    }
}

/* 阴影来自不均匀的光：用大面积均值估出“本该有的亮度”，再除回去。 */
static void flatten_shadow(uint8_t *px, int w, int h, float strength) {
    int total = w * h;
    float *luma = (float *)malloc(sizeof(float) * (size_t)total);
    if (!luma) return;

    long hist[256];
    memset(hist, 0, sizeof(hist));

    for (int i = 0, p = 0; p < total; i += 4, p++) {
        float l = luma_of(px[i], px[i + 1], px[i + 2]);
        luma[p] = l;
        hist[(int)l]++;
    }

    long target = (long)((double)total * 0.95);
    if (target < 1) target = 1;
    long acc = 0;
    int paper = 235;
    for (int i = 0; i < 256; i++) {
        acc += hist[i];
        if (acc >= target) { paper = i; break; }
    }

    int stride = w + 1;
    double *integral = (double *)calloc((size_t)stride * (size_t)(h + 1), sizeof(double));
    if (!integral) {
        free(luma);
        return;
    }

    for (int y = 0; y < h; y++) {
        double row_sum = 0.0;
        for (int x = 0; x < w; x++) {
            row_sum += luma[y * w + x];
            integral[(y + 1) * stride + x + 1] = integral[y * stride + x + 1] + row_sum;
        }
    }

    int longest = w > h ? w : h;
    int radius = (int)roundf((float)longest / 9.0f);
    if (radius < 10) radius = 10;
    float mix = strength / 100.0f;

    for (int y = 0; y < h; y++) {
        int y0 = y - radius < 0 ? 0 : y - radius;
        int y1 = y + radius > h - 1 ? h - 1 : y + radius;
        int row = y * w;
        for (int x = 0; x < w; x++) {
            int x0 = x - radius < 0 ? 0 : x - radius;
            int x1 = x + radius > w - 1 ? w - 1 : x + radius;

            double sum = integral[(y1 + 1) * stride + x1 + 1]
                       - integral[y0 * stride + x1 + 1]
                       - integral[(y1 + 1) * stride + x0]
                       + integral[y0 * stride + x0];
            double area = (double)(x1 - x0 + 1) * (double)(y1 - y0 + 1);
            double light = sum / area;
            if (light < 1.0) light = 1.0;

            float ratio = (float)((double)paper / light);
            if (ratio > 2.2f) ratio = 2.2f;
            float gain = 1.0f + mix * (ratio - 1.0f);
            if (gain < 1.002f) continue;

            int i = (row + x) << 2;
            px[i] = clamp_u8(px[i] * gain);
            px[i + 1] = clamp_u8(px[i + 1] * gain);
            px[i + 2] = clamp_u8(px[i + 2] * gain);
        }
    }

    free(integral);
    free(luma);
}

/* 把接近纸面的像素提白并压平偏色，墨迹不动。 */
static void whiten_paper(uint8_t *px, int total, float amount) {
    float strength = amount / 100.0f;
    if (strength <= 0.0f) return;

    float flat = 0.55f * strength;
    float lift = 0.9f * strength;

    for (int i = 0; i < total * 4; i += 4) {
        float r = px[i], g = px[i + 1], b = px[i + 2];
        float l = luma_of((uint8_t)r, (uint8_t)g, (uint8_t)b);
        if (l <= 182.0f) continue;

        float t = (l - 182.0f) / 46.0f;
        if (t > 1.0f) t = 1.0f;
        float mean = (r + g + b) / 3.0f;
        float nr = r + (mean - r) * flat * t;
        float ng = g + (mean - g) * flat * t;
        float nb = b + (mean - b) * flat * t;

        px[i] = clamp_u8(nr + (255.0f - nr) * lift * t);
        px[i + 1] = clamp_u8(ng + (255.0f - ng) * lift * t);
        px[i + 2] = clamp_u8(nb + (255.0f - nb) * lift * t);
    }
}

static void apply_saturation(uint8_t *px, int total, float amount) {
    if (amount == 0.0f) return;
    float factor = 1.0f + amount / 100.0f;
    for (int i = 0; i < total * 4; i += 4) {
        float r = px[i], g = px[i + 1], b = px[i + 2];
        float l = luma_of((uint8_t)r, (uint8_t)g, (uint8_t)b);
        px[i] = clamp_u8(l + (r - l) * factor);
        px[i + 1] = clamp_u8(l + (g - l) * factor);
        px[i + 2] = clamp_u8(l + (b - l) * factor);
    }
}

/* 只在亮度上做 unsharp mask，避免锐化带出彩边。 */
static void apply_sharpen(uint8_t *px, int w, int h, float amount) {
    float strength = (amount / 100.0f) * 1.15f;
    if (strength <= 0.0f) return;

    int total = w * h;
    float *luma = (float *)malloc(sizeof(float) * (size_t)total);
    if (!luma) return;

    for (int i = 0, p = 0; p < total; i += 4, p++) {
        luma[p] = luma_of(px[i], px[i + 1], px[i + 2]);
    }

    for (int y = 0; y < h; y++) {
        int up = (y > 0 ? y - 1 : y) * w;
        int down = (y < h - 1 ? y + 1 : y) * w;
        int row = y * w;
        for (int x = 0; x < w; x++) {
            int left = x > 0 ? x - 1 : x;
            int right = x < w - 1 ? x + 1 : x;
            float blurred = (luma[up + left] + luma[up + x] + luma[up + right]
                           + luma[row + left] + luma[row + x] + luma[row + right]
                           + luma[down + left] + luma[down + x] + luma[down + right]) / 9.0f;
            float delta = (luma[row + x] - blurred) * strength;
            if (delta == 0.0f) continue;
            int i = (row + x) << 2;
            px[i] = clamp_u8(px[i] + delta);
            px[i + 1] = clamp_u8(px[i + 1] + delta);
            px[i + 2] = clamp_u8(px[i + 2] + delta);
        }
    }

    free(luma);
}

/* Bradley 自适应阈值：局部均值比全局阈值更抗不均匀光照。 */
static void bradley_threshold(uint8_t *px, int w, int h,
                              float brightness, float contrast) {
    int total = w * h;
    uint8_t *gray = (uint8_t *)malloc((size_t)total);
    if (!gray) return;

    for (int i = 0, p = 0; p < total; i += 4, p++) {
        gray[p] = clamp_u8(luma_of(px[i], px[i + 1], px[i + 2]));
    }

    int stride = w + 1;
    double *integral = (double *)calloc((size_t)stride * (size_t)(h + 1), sizeof(double));
    if (!integral) {
        free(gray);
        return;
    }

    for (int y = 0; y < h; y++) {
        double row_sum = 0.0;
        for (int x = 0; x < w; x++) {
            row_sum += gray[y * w + x];
            integral[(y + 1) * stride + x + 1] = integral[y * stride + x + 1] + row_sum;
        }
    }

    int shortest = w < h ? w : h;
    int radius = (int)roundf((float)shortest / 24.0f);
    if (radius < 8) radius = 8;
    float bias = (brightness / 100.0f) * 36.0f;
    float strength = 1.0f - 0.14f * (1.0f + contrast / 100.0f);

    for (int y = 0; y < h; y++) {
        int y0 = y - radius < 0 ? 0 : y - radius;
        int y1 = y + radius > h - 1 ? h - 1 : y + radius;
        for (int x = 0; x < w; x++) {
            int x0 = x - radius < 0 ? 0 : x - radius;
            int x1 = x + radius > w - 1 ? w - 1 : x + radius;

            double sum = integral[(y1 + 1) * stride + x1 + 1]
                       - integral[y0 * stride + x1 + 1]
                       - integral[(y1 + 1) * stride + x0]
                       + integral[y0 * stride + x0];
            double area = (double)(x1 - x0 + 1) * (double)(y1 - y0 + 1);
            float mean = (float)(sum / area);
            float threshold = mean * strength - bias;

            int p = y * w + x;
            uint8_t value = gray[p] < threshold ? 0 : 255;
            int i = p << 2;
            px[i] = value;
            px[i + 1] = value;
            px[i + 2] = value;
            px[i + 3] = 255;
        }
    }

    free(integral);
    free(gray);
}

void scan_apply_look(uint8_t *px, int w, int h, int filter,
                     float brightness, float contrast, float shadow,
                     float whiten, float sharpen, float saturation) {
    if (!px || w <= 0 || h <= 0) return;
    int total = w * h;

    int untouched = (filter == FILTER_ORIGINAL)
                 && brightness == 0.0f && contrast == 0.0f
                 && shadow == 0.0f && whiten == 0.0f
                 && sharpen == 0.0f && saturation == 0.0f;
    if (untouched) return;

    if (filter == FILTER_BW) {
        if (shadow > 0.0f) flatten_shadow(px, w, h, shadow);
        bradley_threshold(px, w, h, brightness, contrast);
        return;
    }

    if (shadow > 0.0f) flatten_shadow(px, w, h, shadow);

    uint8_t lut[256];
    if (filter == FILTER_ENHANCE) {
        paper_curve_lut(px, total, 5, brightness, contrast, lut);
    } else {
        plain_lut(brightness, contrast, lut);
    }

    if (filter == FILTER_GRAY) {
        for (int i = 0; i < total * 4; i += 4) {
            uint8_t v = lut[(int)luma_of(px[i], px[i + 1], px[i + 2])];
            px[i] = v;
            px[i + 1] = v;
            px[i + 2] = v;
        }
    } else {
        for (int i = 0; i < total * 4; i += 4) {
            px[i] = lut[px[i]];
            px[i + 1] = lut[px[i + 1]];
            px[i + 2] = lut[px[i + 2]];
        }
    }

    if (filter == FILTER_ENHANCE || filter == FILTER_GRAY) {
        whiten_paper(px, total, whiten);
    }
    if (filter != FILTER_GRAY) {
        apply_saturation(px, total, saturation);
    }
    apply_sharpen(px, w, h, sharpen);
}
