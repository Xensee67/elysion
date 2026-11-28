#version 460 core
#include <flutter/runtime_effect.glsl>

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
  vec3 base = vec3(0.024, 0.016, 0.044);
  vec3 col = base;

  if (u_mode < 0.5) {
    // 0: Cloud Mesh 3.0 (Concept 1 — High-contrast 4-color Apple Music clouds + dark velvet valley)
    vec2 m0 = vec2(-0.44 + 0.26 * sin(t * 0.32),  0.48 + 0.22 * cos(t * 0.25));
    vec2 m1 = vec2( 0.46 + 0.24 * cos(t * 0.28),  0.22 + 0.26 * sin(t * 0.23));
    vec2 m2 = vec2(-0.34 + 0.28 * cos(t * 0.26), -0.52 + 0.24 * sin(t * 0.30));
    vec2 m3 = vec2( 0.42 + 0.25 * sin(t * 0.24), -0.42 + 0.22 * cos(t * 0.27));
    float w0 = exp(-dot(p - m0, p - m0) * 2.15);
    float w1 = exp(-dot(p - m1, p - m1) * 2.05);
    float w2 = exp(-dot(p - m2, p - m2) * 2.25);
    float w3 = exp(-dot(p - m3, p - m3) * 2.10);
    vec3 clouds = u_c0 * w0 * 1.18 + u_c1 * w1 * 1.12 + u_c2 * w2 * 0.95 + u_c3 * w3 * 1.15;
    float valley = smoothstep(-0.35, 0.45, p.x * 0.65 - p.y * 0.48 + 0.16 * sin(t * 0.35));
    vec3 deepBg = mix(vec3(0.022, 0.014, 0.042), u_c2 * 0.55, 0.45);
    vec3 mixed = deepBg + clouds * mix(0.95, 0.62, valley);
    float sweep = exp(-pow(p.x * 0.72 + p.y * 0.45 + 0.12 * cos(t * 0.38), 2.0) * 4.5);
    mixed += mix(u_c0, u_c3, 0.55) * sweep * 0.26;
    col = clampSafe(mixed, 0.54);
  } else if (u_mode < 1.5) {
    // 1: Liquid Silk Mesh 2.0 — Deep diagonal velvet folds
    vec2 q = p * 1.18;
    for (int i = 1; i <= 4; i++) {
      float fi = float(i);
      q.x += 0.40 / fi * sin(fi * 1.95 * q.y + t * (0.38 + fi * 0.06) + fi * 1.35);
      q.y += 0.40 / fi * cos(fi * 1.85 * q.x - t * (0.34 + fi * 0.05) + fi * 2.05);
    }
    float f1 = 0.5 + 0.5 * sin(q.x * 2.35 + q.y * 1.80);
    float f2 = 0.5 + 0.5 * cos(q.x * 1.65 - q.y * 2.25 + t * 0.24);
    float ridge = pow(f1 * 0.62 + f2 * 0.38, 1.9);
    vec3 silk = mix(base * 1.2, u_c0 * 1.22, smoothstep(0.12, 0.82, f1));
    silk = mix(silk, u_c1 * 1.28, smoothstep(0.24, 0.88, ridge));
    silk += u_c3 * pow(f1 * f2, 2.8) * 0.34;
    col = clampSafe(mix(base, silk, 0.92), 0.50);
  } else {
    // 2: OLED Ambient Bloom Halo 3.0 (Concept 3 — Pure #000 edges + tight luminous aura around cover)
    vec2 c = p - vec2(0.0, 0.22);
    float distC = length(c * vec2(1.05, 1.18));
    float coverMask = smoothstep(0.92, 0.22, distC);
    float a = t * 0.36;
    vec2 h0 = c - vec2(-0.26 * cos(a),       0.18 * sin(a));
    vec2 h1 = c - vec2( 0.28 * cos(a + 2.0), 0.20 * sin(a + 2.0));
    vec2 h2 = c - vec2( 0.16 * sin(a * 0.8), -0.26 * cos(a * 0.8));
    vec3 s0 = u_c0 * exp(-dot(h0, h0) * 5.2) * 1.15;
    vec3 s1 = u_c1 * exp(-dot(h1, h1) * 5.4) * 1.05;
    vec3 s2 = u_c3 * exp(-dot(h2, h2) * 5.6) * 0.98;
    vec3 halo = 1.0 - (1.0 - clamp(s0, 0.0, 0.76)) * (1.0 - clamp(s1, 0.0, 0.76)) * (1.0 - clamp(s2, 0.0, 0.76));
    col = clampSafe(halo * coverMask * 1.05, 0.52);
  }

  col *= u_dim;
  vec3 outCol = clamp(col, 0.0, 1.0);
  float r1 = hash12(fc + fract(t * 6.17));
  float r2 = hash12(fc * 1.13 + 17.41 - fract(t * 4.93));
  vec3 dither = vec3((r1 + r2 - 1.0) / 255.0);
  vec3 edgeMask = step(vec3(0.5 / 255.0), outCol) * step(outCol, vec3(1.0 - 0.5 / 255.0));
  fragColor = vec4(clamp(outCol + dither * edgeMask, 0.0, 1.0), 1.0);
}
