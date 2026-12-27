#version 460 core
// The hold menu's liquid: a message, two drops leaving it (one becomes the
// menu, one the reactions) and the thread of liquid between them.
#include <flutter/runtime_effect.glsl>
precision highp float;

uniform float uDpr;
uniform float uLight;
uniform vec4 uMsg;    // centre, half size
uniform vec4 uA;      // the menu's drop
uniform vec4 uB;      // the reactions' drop
uniform vec3 uRad;    // their corners
uniform vec4 uNeckA;  // x, from y, to y, how thick in its middle
uniform vec4 uNeckB;
uniform vec2 uEnd;    // how wide each drop is at the thread's end
uniform vec2 uCling;  // how strongly each still clings to the message
uniform vec3 uFrom;   // the message's colour
uniform vec3 uTo;     // the menu's colour
uniform vec2 uTurn;   // how far each drop has taken the menu's colour
uniform vec2 uWet;

out vec4 fragColor;

float rbox(vec2 p, vec4 b, float r) {
  vec2 q = abs(p - b.xy) - b.zw + vec2(r);
  return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

float join2(float a, float b, float k) {
  if (k < 0.01) return min(a, b);
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * h * k / 6.0;
}

// Flares where it leaves the message, thinnest in the middle. Thinner than
// nothing means it has parted, and both tips draw back.
float neck(vec2 p, vec4 n, float r) {
  float len = n.z - n.y;
  if (abs(len) < 2.0) return 1000.0;
  float u = (p.y - n.y) / len;
  float e = max(-u, u - 1.0) * abs(len);
  u = clamp(u, 0.0, 1.0);
  float a = max(1.0 - u / 0.52, 0.0);
  float b = max((u - 0.48) / 0.52, 0.0);
  float f = clamp((n.w + 36.0) / 24.0, 0.0, 1.0);
  float w = n.w + max(23.0 * f - n.w, 0.0) * pow(a, 2.6) +
            max(r * 0.86 * f - n.w, 0.0) * pow(b, 1.9);
  return max((abs(p.x - n.x) - w) * 0.8, e);
}

// x: everything, y: the message, z: the drops without their threads
vec3 liquid(vec2 p) {
  float m = rbox(p, uMsg, uRad.x);
  float ba = rbox(p, uA, uRad.y);
  float bb = rbox(p, uB, uRad.z);
  float a = join2(ba, neck(p, uNeckA, uEnd.x), 4.0);
  float b = join2(bb, neck(p, uNeckB, uEnd.y), 4.0);
  // the thread takes its colour from whichever end it's nearer
  return vec3(join2(join2(m, a, uCling.x), b, uCling.y), m, min(ba, bb));
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec3 l = liquid(p);
  float d = l.x;
  float a = clamp(0.5 - d * uDpr, 0.0, 1.0);
  float da = rbox(p, uA, uRad.y);
  float db = rbox(p, uB, uRad.z);
  vec2 low = p - vec2(0.0, 10.0);
  float s = min(rbox(low, uA, uRad.y), rbox(low, uB, uRad.z));
  float sh = clamp(1.0 - (s + 12.0) / 44.0, 0.0, 1.0);
  float shade = 0.26 * mix(1.0, 0.5, uLight) * sh * sh * max(uTurn.x, uTurn.y);
  float near = step(db, da);
  float w = smoothstep(-12.0, 12.0, l.y - l.z);
  vec3 c = mix(uFrom, uTo, w * mix(uTurn.x, uTurn.y, near));
  // a soft light along the upper edge, stronger while it's still wet
  if (a > 0.0 && d > -7.0) {
    vec2 e = vec2(1.2, 0.0);
    vec2 n = vec2(liquid(p + e.xy).x - liquid(p - e.xy).x,
                  liquid(p + e.yx).x - liquid(p - e.yx).x);
    n /= max(length(n), 0.001);
    float wet = w * mix(uWet.x, uWet.y, near);
    float up = smoothstep(0.1, 1.0, -n.y * 0.92 - n.x * 0.38);
    c += vec3(up * w * exp(-abs(d + 1.0) * 1.25) * mix(0.06, 0.20, wet) *
              mix(1.0, 0.4, uLight));
    c += vec3(up * wet * 0.045 * smoothstep(-7.0, -1.0, d));
  }
  c = clamp(c, 0.0, 1.0);
  fragColor = vec4(c * a, a + shade * (1.0 - a));
}
