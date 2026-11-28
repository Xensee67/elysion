#version 460 core
#include <flutter/runtime_effect.glsl>

// Exact uniform layout (17 floats):
// 0..1: u_res, 2: u_time, 3: u_dim, 4: u_mode, 5..7: u_c0, 8..10: u_c1, 11..13: u_c2, 14..16: u_c3
uniform vec2 u_res;
uniform float u_time;
uniform float u_dim;
uniform float u_mode;
uniform vec3 u_c0;
uniform vec3 u_c1;
uniform vec3 u_c2;
uniform vec3 u_c3;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec3 clampSafe(vec3 c, float maxLum) {
  float l = dot(c, vec3(0.299, 0.587, 0.114));
  return l > maxLum ? c * (maxLum / l) : c;
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 uv = fc / max(u_res, vec2(1.0));
  vec2 p = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
  p.x *= u_res.x / max(1.0, u_res.y);
  float t = u_time;
  vec3 base = vec3(0.028, 0.018, 0.040);
  vec3 col = base;

  if (u_mode < 0.5) {
    // 0: Cloud Mesh — Rich drifting 4-color clouds with velvet depth
    vec2 m0 = vec2(-0.42 + 0.28 * sin(t * 0.30),  0.46 + 0.22 * cos(t * 0.24));
    vec2 m1 = vec2( 0.44 + 0.24 * cos(t * 0.26),  0.18 + 0.25 * sin(t * 0.22));
    vec2 m2 = vec2(-0.32 + 0.26 * cos(t * 0.24), -0.48 + 0.24 * sin(t * 0.28));
    vec2 m3 = vec2( 0.38 + 0.25 * sin(t * 0.23), -0.38 + 0.22 * cos(t * 0.26));
    float w0 = exp(-dot(p - m0, p - m0) * 1.85);
    float w1 = exp(-dot(p - m1, p - m1) * 1.80);
    float w2 = exp(-dot(p - m2, p - m2) * 2.00);
    float w3 = exp(-dot(p - m3, p - m3) * 1.90);
    vec3 clouds = u_c0 * w0 * 1.25 + u_c1 * w1 * 1.18 + u_c2 * w2 * 0.92 + u_c3 * w3 * 1.16;
    float valley = smoothstep(-0.35, 0.48, p.x * 0.62 - p.y * 0.45 + 0.16 * sin(t * 0.32));
    vec3 deepBg = mix(base, u_c2 * 0.58, 0.48);
    vec3 mixed = deepBg + clouds * mix(0.96, 0.66, valley);
    float sweep = exp(-pow(p.x * 0.68 + p.y * 0.42 + 0.12 * cos(t * 0.36), 2.0) * 4.2);
    mixed += mix(u_c0, u_c3, 0.52) * sweep * 0.24;
    col = clampSafe(mixed, 0.54);
  } else if (u_mode < 1.5) {
    // 1: Liquid Silk Mesh — Soft, velvety diagonal silk folds (refined smooth contrast)
    vec2 q = p * 1.05;
    for (int i = 1; i <= 4; i++) {
      float fi = float(i);
      q.x += 0.34 / fi * sin(fi * 1.75 * q.y + t * (0.34 + fi * 0.05) + fi * 1.30);
      q.y += 0.34 / fi * cos(fi * 1.65 * q.x - t * (0.30 + fi * 0.05) + fi * 2.00);
    }
    float f1 = 0.5 + 0.5 * sin(q.x * 2.05 + q.y * 1.55);
    float f2 = 0.5 + 0.5 * cos(q.x * 1.45 - q.y * 1.95 + t * 0.22);
    float ridge = pow(f1 * 0.58 + f2 * 0.42, 1.55);
    vec3 deepSilk = mix(base, u_c2 * 0.72, 0.55);
    vec3 silk = mix(deepSilk, u_c0 * 1.08, smoothstep(0.16, 0.86, f1));
    silk = mix(silk, u_c1 * 1.12, smoothstep(0.28, 0.90, ridge));
    silk += u_c3 * pow(f1 * f2, 2.4) * 0.26;
    col = clampSafe(mix(deepSilk, silk, 0.90), 0.48);
  } else {
    // 2: True OLED Halo — Pure deep black edges + luminous breathing aura right behind the cover
    vec2 c = p - vec2(0.0, 0.20);
    float distC = length(c * vec2(1.02, 1.15));
    float coverMask = smoothstep(0.96, 0.18, distC);
    float a = t * 0.38;
    vec2 h0 = c - vec2(-0.24 * cos(a),       0.16 * sin(a));
    vec2 h1 = c - vec2( 0.26 * cos(a + 2.1), 0.18 * sin(a + 2.1));
    vec2 h2 = c - vec2( 0.14 * sin(a * 0.8), -0.22 * cos(a * 0.8));
    vec3 s0 = u_c0 * exp(-dot(h0, h0) * 4.6) * 1.25;
    vec3 s1 = u_c1 * exp(-dot(h1, h1) * 4.8) * 1.15;
    vec3 s2 = u_c3 * exp(-dot(h2, h2) * 5.0) * 1.05;
    vec3 halo = 1.0 - (1.0 - clamp(s0, 0.0, 0.80)) * (1.0 - clamp(s1, 0.0, 0.80)) * (1.0 - clamp(s2, 0.0, 0.80));
    col = clampSafe(halo * coverMask * 1.12, 0.54);
  }

  col *= u_dim;
  vec3 outCol = clamp(col, 0.0, 1.0);
  float r1 = hash12(fc + fract(t * 6.17));
  float r2 = hash12(fc * 1.13 + 17.41 - fract(t * 4.93));
  vec3 dither = vec3((r1 + r2 - 1.0) / 255.0);
  vec3 edgeMask = step(vec3(0.5 / 255.0), outCol) * step(outCol, vec3(1.0 - 0.5 / 255.0));
  fragColor = vec4(clamp(outCol + dither * edgeMask, 0.0, 1.0), 1.0);
}
