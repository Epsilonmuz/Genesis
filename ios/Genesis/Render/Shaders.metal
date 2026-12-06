#include <metal_stdlib>
using namespace metal;

// Layouts must match the Swift structs in Core.swift and Renderer.swift.
struct Uniforms {
    float2 viewSize;   // drawable, pixels
    float2 camCenter;  // world units
    float2 worldSize;  // world units
    float scale;       // pixels per world unit
    float time;        // seconds
    float minPx;       // smallest half-size of a swimmer, pixels
    float fishHalf;    // half-size of a swimmer, world units
    float fade;        // trail fade per sim frame
    float glide;       // 0 → draw at the previous snapshot, 1 → at the newest
};

struct FishInstance {
    float2 pos;
    float heading;
    float hue;
    float turn;
    float speed;
    float phase;
    float dim;
    float2 prev;
};

struct LightInstance {
    float2 pos;
    float phase;
    float pad;
};

struct RingInstance {
    float2 pos;
    float radius;
    float age;
    float hue;
    float kind;   // 0 catch spark, 1 drop ripple, 2 vision field, 3 reticle
    float2 pad;
};

constant float2 kQuad[6] = {
    float2(-1, -1), float2(1, -1), float2(-1, 1),
    float2(1, -1), float2(1, 1), float2(-1, 1)
};

static float wrapd(float v, float w) { return v - w * floor(v / w + 0.5); }

static float2 relWorld(float2 p, constant Uniforms& u) {
    return float2(wrapd(p.x - u.camCenter.x, u.worldSize.x), wrapd(p.y - u.camCenter.y, u.worldSize.y));
}

static float4 toClip(float2 px, constant Uniforms& u) {
    return float4(px.x / (u.viewSize.x * 0.5), -px.y / (u.viewSize.y * 0.5), 0.0, 1.0);
}

static float3 hsv(float h, float s, float v) {
    float3 k = float3(1.0, 2.0 / 3.0, 1.0 / 3.0);
    float3 p = abs(fract(float3(h) + k) * 6.0 - 3.0);
    return v * mix(float3(1.0), clamp(p - 1.0, 0.0, 1.0), s);
}

// 1 inside a, falling to 0 at b (a < b)
static float falloff(float a, float b, float x) { return 1.0 - smoothstep(a, b, x); }

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// ---------------------------------------------------------------- full screen
struct FSOut {
    float4 position [[position]];
    float2 uv;
};

vertex FSOut fullscreenVertex(uint vid [[vertex_id]]) {
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    FSOut o;
    o.position = float4(p * 2.0 - 1.0, 0.0, 1.0);
    o.uv = float2(p.x, 1.0 - p.y);
    return o;
}

fragment float4 backgroundFragment(FSOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    float2 uv = in.uv;
    float3 top = float3(0.035, 0.115, 0.165);
    float3 bottom = float3(0.006, 0.018, 0.04);
    float3 c = mix(top, bottom, smoothstep(0.0, 1.0, uv.y));

    // Drifting light shafts from the surface
    float x = uv.x + uv.y * 0.35;
    float shafts = pow(max(0.0, sin(x * 9.0 + u.time * 0.15)), 12.0)
                 + 0.6 * pow(max(0.0, sin(x * 15.0 - u.time * 0.11 + 1.7)), 16.0);
    c += float3(0.10, 0.22, 0.24) * shafts * (1.0 - uv.y) * 0.32;

    // Plankton with parallax against the camera
    float2 px = (uv - 0.5) * u.viewSize;
    float cell = max(u.viewSize.y / 38.0, 8.0);
    float2 q = px + u.camCenter * u.scale * 0.35;
    float2 id = floor(q / cell);
    float h = hash21(id);
    float2 f = fract(q / cell) - (0.2 + 0.6 * float2(hash21(id + 7.1), hash21(id + 3.7)));
    float star = step(0.92, h) * falloff(0.0, 0.07, length(f)) * (0.55 + 0.45 * sin(u.time * 1.3 + h * 40.0));
    c += float3(0.45, 0.78, 0.82) * star * 0.22;

    float2 v = uv - 0.5;
    c *= 1.0 - dot(v, v) * 0.95;
    return float4(c, 1.0);
}

// Darkens the trail buffer a little each sim frame (premultiplied blend: dst * (1 - a)).
fragment float4 fadeFragment(FSOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    return float4(0.0, 0.0, 0.0, u.fade);
}

// Adds the trail buffer onto the frame (alpha 0 = additive under premultiplied blending).
fragment float4 compositeFragment(FSOut in [[stage_in]], texture2d<float> trail [[texture(0)]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float3 c = trail.sample(s, in.uv).rgb;
    return float4(c, 0.0);
}

// ---------------------------------------------------------------- swimmers
struct FishOut {
    float4 position [[position]];
    float2 local;
    float hue;
    float turn;
    float speed;
    float phase;
    float dim;
    float tiny;
};

vertex FishOut fishVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                          const device FishInstance* fish [[buffer(0)]],
                          constant Uniforms& u [[buffer(1)]]) {
    FishInstance f = fish[iid];
    float2 c = kQuad[vid];
    float hs = max(u.fishHalf * u.scale, u.minPx);
    float cs = cos(f.heading), sn = sin(f.heading);
    float2 r = float2(c.x * cs - c.y * sn, c.x * sn + c.y * cs);
    // Glide between sim snapshots (shortest way round the wrapped tank)
    float2 delta = float2(wrapd(f.pos.x - f.prev.x, u.worldSize.x), wrapd(f.pos.y - f.prev.y, u.worldSize.y));
    float2 at = f.pos - delta * (1.0 - u.glide);
    float2 px = relWorld(at, u) * u.scale + r * hs;
    FishOut o;
    o.position = toClip(px, u);
    o.local = c;
    o.hue = f.hue;
    o.turn = f.turn;
    o.speed = f.speed;
    o.phase = f.phase;
    o.dim = f.dim;
    o.tiny = hs < u.minPx * 2.2 ? 1.0 : 0.0;
    return o;
}

fragment float4 fishFragment(FishOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    float2 p = in.local;           // x points forward
    float3 col = hsv(in.hue, 0.72, 1.0);

    if (in.tiny > 0.5) {           // zoomed far out: a glowing dot reads better than a fish
        float r = length(p * float2(0.8, 1.4));
        float a = falloff(0.25, 1.0, r);
        return float4(col * a * in.dim, a * 0.8 * in.dim);
    }

    // Tail wags faster for fast swimmers and bends with the current turn
    float wag = sin(u.time * (7.0 + 12.0 * in.speed) + in.phase) * 0.10 + in.turn * 0.22;

    float2 b = (p - float2(0.12, 0.0)) / float2(0.52, 0.21);
    float bodyD = length(b);
    float body = falloff(0.85, 1.0, bodyD);

    float tx = (-0.32 - p.x) / 0.5;            // 0 at the tail root, 1 at the tip
    float txc = clamp(tx, 0.0, 1.0);
    float ty = p.y - wag * txc;
    float w = 0.05 + 0.22 * txc;
    float tail = (tx > 0.0 && tx < 1.0) ? falloff(w - 0.05, w, abs(ty)) : 0.0;

    float2 dp = (p - float2(0.05, -0.2)) / float2(0.2, 0.1);  // dorsal fin
    float fin = falloff(0.8, 1.0, length(dp)) * step(p.y, -0.12);

    float shape = max(max(body, tail), fin * 0.8);
    float shade = 0.62 + 0.38 * (1.0 - clamp(abs(p.y) / 0.21, 0.0, 1.0));
    float3 c = col * shade + float3(0.35) * body * falloff(0.0, 0.6, bodyD) * 0.45;
    float eye = falloff(0.035, 0.06, length(p - float2(0.44, -0.06)));
    c = mix(c, float3(0.02, 0.04, 0.06), eye * body);

    float2 gp = p * float2(0.8, 1.6);
    float glow = exp(-dot(gp, gp) * 2.5) * 0.45 * falloff(0.45, 0.98, length(p));
    float3 rgb = c * shape + col * glow * (1.0 - shape);
    return float4(rgb * in.dim, shape * in.dim);
}

// Soft dots drawn into the trail buffer
fragment float4 trailFragment(FishOut in [[stage_in]]) {
    float r = length(in.local);
    float a = falloff(0.0, 1.0, r);
    float3 col = hsv(in.hue, 0.8, 1.0);
    return float4(col * a * 0.22 * in.dim, 0.0);
}

// ---------------------------------------------------------------- lights and rings
struct GlowOut {
    float4 position [[position]];
    float2 local;
    float phase;
    float hue;
    float age;
    float kind;
};

vertex GlowOut lightVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                           const device LightInstance* lights [[buffer(0)]],
                           constant Uniforms& u [[buffer(1)]]) {
    LightInstance l = lights[iid];
    float2 c = kQuad[vid];
    float hs = max(10.0 * u.scale, u.minPx * 1.8);
    GlowOut o;
    o.position = toClip(relWorld(l.pos, u) * u.scale + c * hs, u);
    o.local = c;
    o.phase = l.phase;
    o.hue = 0.0;
    o.age = 0.0;
    o.kind = 0.0;
    return o;
}

fragment float4 lightFragment(GlowOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    float r = length(in.local);
    float pulse = 0.75 + 0.25 * sin(u.time * 2.4 + in.phase);
    float core = falloff(0.0, 0.24, r);
    float halo = exp(-r * r * 6.0) * 0.6 * pulse;
    float3 gold = float3(1.0, 0.81, 0.44);
    float3 rgb = gold * halo * (1.0 - core) + float3(1.0, 0.97, 0.86) * core;
    return float4(rgb, core);
}

vertex GlowOut ringVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                          const device RingInstance* rings [[buffer(0)]],
                          constant Uniforms& u [[buffer(1)]]) {
    RingInstance r = rings[iid];
    float2 c = kQuad[vid];
    float rad = max(r.radius * u.scale, u.minPx * 3.0);
    GlowOut o;
    o.position = toClip(relWorld(r.pos, u) * u.scale + c * rad, u);
    o.local = c;
    o.phase = 0.0;
    o.hue = r.hue;
    o.age = r.age;
    o.kind = r.kind;
    return o;
}

fragment float4 ringFragment(GlowOut in [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    float r = length(in.local);
    float3 col = hsv(in.hue, 0.6, 1.0);
    int kind = int(in.kind + 0.5);
    if (kind == 0) {                      // catch spark
        float rr = mix(0.15, 0.95, in.age);
        float ring = falloff(0.0, 0.09, abs(r - rr));
        float core = falloff(0.0, 0.3, r) * (1.0 - in.age) * 0.6;
        float3 gold = float3(1.0, 0.85, 0.5);
        return float4(mix(gold, col, 0.4) * (ring + core) * (1.0 - in.age), 0.0);
    }
    if (kind == 1) {                      // dropped lights
        float ring = falloff(0.0, 0.04, abs(r - in.age)) + 0.5 * falloff(0.0, 0.03, abs(r - in.age * 0.62));
        return float4(float3(1.0, 0.81, 0.44) * ring * (1.0 - in.age), 0.0);
    }
    if (kind == 2) {                      // vision field of the selected swimmer
        float inside = falloff(0.96, 1.0, r);
        float edge = falloff(0.0, 0.012, abs(r - 0.985));
        return float4(col * (inside * 0.045 + edge * 0.4), inside * 0.04);
    }
    // reticle
    float ang = atan2(in.local.y, in.local.x);
    float dash = step(0.0, sin(ang * 6.0 + u.time * 2.0));
    float ring = falloff(0.0, 0.07, abs(r - 0.82));
    float3 mint = float3(0.435, 0.89, 0.784);
    return float4(mint * ring * (0.3 + 0.7 * dash), 0.0);
}
