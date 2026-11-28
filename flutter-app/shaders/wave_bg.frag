#version 460 core
#include <flutter/runtime_effect.glsl>

// Exact uniform layout (14 floats):
// 0..1: u_res, 2: u_time, 3: u_energy, 4: u_style, 5..7: u_c1, 8..10: u_c2, 11..13: u_c3
uniform vec2 u_res;
uniform float u_time;
uniform float u_energy;
uniform float u_style;
uniform vec3 u_c1;
uniform vec3 u_c2;
uniform vec3 u_c3;

out vec4 fragColor;

float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

vec3 liftColor(vec3 c, float minL) {
  float l = max(max(c.r, c.g), c.b);
  return l < minL ? mix(c, vec3(0.85, 0.36, 0.42), 0.32) + vec3(minL - l) : c;
}

float auroraCurtain(vec2 p, float t, float yBase, float freq, float speed, float rayFreq, float phase) {
  float x = p.x * 1.15;
  float ridge = yBase
    + 0.16 * sin(x * freq + t * speed + phase)
    + 0.09 * cos(x * (freq * 1.85) - t * (speed * 0.72) + phase * 1.7)
    + 0.04 * sin(x * (freq * 3.1) + t * (speed * 1.15));
  float dy = p.y - ridge;
  float vShape = dy >= 0.0 ? exp(-dy * 2.15) : exp(dy * 11.5);
  float warpX = x * rayFreq + sin(x * 2.3 + t * 0.42 + phase) * 2.4 + t * (speed * 1.25);
  float rays = 0.42 + 0.58 * pow(0.5 + 0.5 * sin(warpX), 1.55);
  float fineRays = 0.68 + 0.32 * sin(x * (rayFreq * 2.1) - t * 0.85 + phase);
  return vShape * rays * fineRays;
}

void main() {
  vec2 fc = FlutterFragCoord().xy;
  vec2 uv = fc / max(u_res, vec2(1.0));
  vec2 p = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
  p.x *= u_res.x / max(1.0, u_res.y);
  vec3 bg = vec3(0.032, 0.018, 0.044);
  vec3 c1 = liftColor(u_c1, 0.45);
  vec3 c2 = liftColor(u_c2, 0.52);
  vec3 c3 = liftColor(u_c3, 0.34);
  float t = u_time;
  float e = u_energy;
  vec3 col = bg;

  if (u_style < 0.5) {
    // 0: Silk
    vec2 q = p * 1.22;
    for (int i = 1; i <= 4; i++) {
      float fi = float(i);
      q.x += 0.38 / fi * sin(fi * 2.05 * q.y + t * (0.46 + fi * 0.06) + fi * 1.35);
      q.y += 0.38 / fi * cos(fi * 1.85 * q.x - t * (0.40 + fi * 0.06) + fi * 2.05);
    }
    float fold1 = 0.5 + 0.5 * sin(q.x * 2.55 + q.y * 1.85);
    float fold2 = 0.5 + 0.5 * cos(q.x * 1.75 - q.y * 2.45 + t * 0.32);
    float ridge = pow(fold1 * 0.62 + fold2 * 0.38, 2.05);
    float sheen = pow(fold1 * fold2, 3.2);
    vec3 silk = mix(c3 * 0.18, c1 * 1.06, smoothstep(0.12, 0.82, fold2));
    silk = mix(silk, c2 * 1.24, smoothstep(0.22, 0.88, ridge));
    silk += (c2 * 0.62 + vec3(0.38)) * sheen * (0.46 + e * 0.45);
    col = mix(bg, silk, 0.95);
  } else if (u_style < 1.5) {
    // 1: Aurora (vertical rising curtains)
    float cur1 = auroraCurtain(p, t, -0.22, 1.7, 0.48, 7.2, 0.0);
    float cur2 = auroraCurtain(p, t,  0.04, 1.3, -0.38, 9.6, 2.1);
    float cur3 = auroraCurtain(p, t,  0.26, 2.1, 0.55, 5.8, 4.3);
    float hGrad = clamp((1.0 - uv.y) * 1.15, 0.0, 1.0);
    vec3 rimA = mix(c2 * 1.20, vec3(0.32, 0.90, 0.94), 0.32);
    vec3 topA = mix(c1 * 1.08, vec3(0.76, 0.34, 0.78), 0.32);
    vec3 col1 = mix(rimA, topA, hGrad);
    vec3 col2 = mix(c1 * 1.16, c2 * 1.22, smoothstep(-0.85, 0.85, p.x));
    vec3 col3 = mix(c3 * 1.20, rimA, 0.52);
    vec3 skyGlow = mix(c3, c1, 0.5) * exp(-abs(p.y - 0.1) * 1.8) * 0.24;
    col = bg + skyGlow + (col1 * cur1 * 0.90 + col2 * cur2 * 0.70 + col3 * cur3 * 0.48) * (0.84 + e * 0.42);
  } else {
    // 2: Pulsar (expanding organic sound rings)
    vec2 c = p - vec2(0.0, 0.08);
    float d = length(c);
    float ang = atan(c.y, c.x);
    float organic = 0.032 * sin(ang * 3.0 + t * 0.82) + 0.020 * cos(ang * 5.0 - t * 0.62);
    float r1 = fract((d + organic) * 2.4 - t * 0.34);
    float r2 = fract((d - organic * 0.75) * 1.65 - t * 0.22 + 0.45);
    float ring1 = exp(-pow((r1 - 0.5) * 6.4, 2.0));
    float ring2 = exp(-pow((r2 - 0.5) * 5.2, 2.0));
    float env = smoothstep(0.14, 0.38, d) * exp(-max(0.0, d - 0.42) * 1.65);
    vec3 rCol = mix(c1 * 1.15, c2 * 1.24, 0.5 + 0.5 * sin(ang * 2.0 + t * 0.52));
    float dualGlow = exp(-d * 3.0) * 0.52 + exp(-d * 10.5) * 0.38;
    vec3 glow = mix(c1, c2, 0.55) * dualGlow * (0.80 + e * 0.42);
    col = bg + glow + rCol * (ring1 * 0.90 + ring2 * 0.54) * env * (0.84 + e * 0.44);
  }

  vec3 outCol = clamp(col, 0.0, 1.0);
  float r1 = hash12(fc + fract(t * 7.13));
  float r2 = hash12(fc * 1.17 + 19.31 - fract(t * 5.71));
  vec3 dither = vec3((r1 + r2 - 1.0) / 255.0);
  vec3 edgeMask = step(vec3(0.5 / 255.0), outCol) * step(outCol, vec3(1.0 - 0.5 / 255.0));
  fragColor = vec4(clamp(outCol + dither * edgeMask, 0.0, 1.0), 1.0);
}
