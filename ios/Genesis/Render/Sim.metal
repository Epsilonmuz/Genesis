#include <metal_stdlib>
using namespace metal;

// The Genesis engine as GPU compute kernels. Same equations as the CPU engine (World.swift):
// one thread per swimmer for sensing/thinking/swimming, one per light for the grid and respawns,
// one per child for evolution. Randomness is a counter-based hash of (seed, generation, tick,
// index), so results don't depend on which GPU thread runs first.

// Must match SimParams in GPUWorld.swift (20 × 4 bytes).
struct SimParams {
    uint n;
    uint lightCount;
    uint cellsX;
    uint cellsY;
    float width;
    float height;
    float cellW;
    float cellH;
    uint seedLo;
    uint seedHi;
    uint g;
    uint t;
    uint habitat;      // 0 scattered, 1 two islands, 2 moving oasis
    float scale;
    float mutation;    // percent
    uint crossover;
    uint watch;        // swimmer whose inputs are reported, 0xFFFFFFFF = none
    uint genBaseUid;
    int focus;         // spotlighted family, -1 = none
    uint resetPrev;    // 1 = new generation, don't glide from old positions
};

// Must match FishInstance / LightInstance in Shaders.metal and Core.swift.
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

constant uint NONE = 0xFFFFFFFFu;
constant uint GENES = 27;

static uint pcg(uint v) {
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}

static uint seedFor(constant SimParams& p, uint stream, uint index) {
    return pcg(p.seedLo ^ pcg(p.seedHi ^ pcg(stream ^ pcg(index * 0x9E3779B9u + 0x7F4A7C15u))));
}

static float rnd(thread uint& s) {
    s = pcg(s);
    return float(s >> 8) * (1.0 / 16777216.0);
}

static float wrapDelta(float v, float w) {
    return v > w * 0.5 ? v - w : (v < -w * 0.5 ? v + w : v);
}

static float wrapInto(float v, float w) {
    float r = fmod(v, w);
    return r < 0.0 ? r + w : r;
}

static uint cellOf(float2 q, constant SimParams& p) {
    uint cx = uint(clamp(int(q.x / p.cellW), 0, int(p.cellsX) - 1));
    uint cy = uint(clamp(int(q.y / p.cellH), 0, int(p.cellsY) - 1));
    return cy * p.cellsX + cx;
}

static float2 spawnLight(constant SimParams& p, thread uint& s) {
    float x = rnd(s) * p.width;
    float y = rnd(s) * p.height;
    if (p.habitat != 0) {
        float time = float(p.g * 600u + p.t) / 450.0;
        if (p.habitat == 1) {
            x = (rnd(s) < 0.5 ? 0.25 : 0.75) * p.width + 160.0 * p.scale * (rnd(s) + rnd(s) - 1.0);
            y = 0.5 * p.height + 130.0 * p.scale * (rnd(s) + rnd(s) - 1.0);
        } else {
            x = 0.5 * p.width + 290.0 * p.scale * cos(time) + 160.0 * p.scale * (rnd(s) + rnd(s) - 1.0);
            y = 0.5 * p.height + 150.0 * p.scale * sin(time) + 130.0 * p.scale * (rnd(s) + rnd(s) - 1.0);
        }
        x = wrapInto(x, p.width);
        y = wrapInto(y, p.height);
    }
    return float2(x, y);
}

static float familyHue(int f) { return fract(float(f) * 0.38196667); }

// ------------------------------------------------------------------ light grid (rebuilt every tick)

kernel void gridClear(device atomic_uint* counts [[buffer(0)]],
                      constant SimParams& p [[buffer(1)]],
                      uint c [[thread_position_in_grid]]) {
    if (c < p.cellsX * p.cellsY) atomic_store_explicit(&counts[c], 0u, memory_order_relaxed);
}

kernel void gridCount(device const LightInstance* lights [[buffer(0)]],
                      device atomic_uint* counts [[buffer(2)]],
                      constant SimParams& p [[buffer(1)]],
                      uint l [[thread_position_in_grid]]) {
    if (l >= p.lightCount) return;
    atomic_fetch_add_explicit(&counts[cellOf(lights[l].pos, p)], 1u, memory_order_relaxed);
}

// One threadgroup: each thread sums a run of cells, thread 0 scans the run totals, then each
// thread writes its cells' start offsets.
kernel void gridScan(device const uint* counts [[buffer(2)]],
                     device uint* starts [[buffer(3)]],
                     device uint* cursor [[buffer(4)]],
                     constant SimParams& p [[buffer(1)]],
                     uint tid [[thread_position_in_threadgroup]],
                     uint tg [[threads_per_threadgroup]]) {
    threadgroup uint partial[1024];
    uint cells = p.cellsX * p.cellsY;
    uint per = (cells + tg - 1) / tg;
    uint lo = min(cells, tid * per);
    uint hi = min(cells, lo + per);
    uint sum = 0;
    for (uint c = lo; c < hi; c++) sum += counts[c];
    partial[tid] = sum;
    threadgroup_barrier(mem_flags::mem_threadgroup);
    if (tid == 0) {
        uint acc = 0;
        for (uint i = 0; i < tg; i++) { uint v = partial[i]; partial[i] = acc; acc += v; }
        starts[cells] = acc;
    }
    threadgroup_barrier(mem_flags::mem_threadgroup);
    uint acc = partial[tid];
    for (uint c = lo; c < hi; c++) { starts[c] = acc; cursor[c] = acc; acc += counts[c]; }
}

kernel void gridScatter(device const LightInstance* lights [[buffer(0)]],
                        device atomic_uint* cursor [[buffer(4)]],
                        device uint* items [[buffer(5)]],
                        constant SimParams& p [[buffer(1)]],
                        uint l [[thread_position_in_grid]]) {
    if (l >= p.lightCount) return;
    uint slot = atomic_fetch_add_explicit(&cursor[cellOf(lights[l].pos, p)], 1u, memory_order_relaxed);
    items[slot] = l;
}

// ------------------------------------------------------------------ one tick

// Sense the nearest light in the 3×3 cells around the swimmer, run the brain, steer, swim, and
// bid for the light if it was within reach (lowest swimmer index wins, like swimmer order on the CPU).
kernel void think(device float4* state [[buffer(0)]],          // x, y, heading, previous turn
                  constant SimParams& p [[buffer(1)]],
                  device const float* genome [[buffer(2)]],
                  device const LightInstance* lights [[buffer(3)]],
                  device const uint* starts [[buffer(4)]],
                  device const uint* items [[buffer(5)]],
                  device uint* cand [[buffer(6)]],
                  device atomic_uint* claim [[buffer(7)]],
                  device float4* watchOut [[buffer(8)]],
                  uint i [[thread_position_in_grid]]) {
    if (i >= p.n) return;
    device const float* a = genome + i * GENES;
    float4 st = state[i];
    float sx = st.x, sy = st.y;
    float r = 35.0 + 200.0 * a[1];
    float best = r * r;
    uint b = NONE;
    float bx = 0.0, by = 0.0;
    int cX = int(p.cellsX), cY = int(p.cellsY);
    int gx = clamp(int(sx / p.cellW), 0, cX - 1);
    int gy = clamp(int(sy / p.cellH), 0, cY - 1);
    bool allCols = cX <= 3, allRows = cY <= 3;
    int rowN = allRows ? cY : 3, colN = allCols ? cX : 3;
    for (int rr = 0; rr < rowN; rr++) {
        int row = allRows ? rr : gy + rr - 1;
        if (row < 0) row += cY; else if (row >= cY) row -= cY;
        for (int cc = 0; cc < colN; cc++) {
            int col = allCols ? cc : gx + cc - 1;
            if (col < 0) col += cX; else if (col >= cX) col -= cX;
            uint cell = uint(row * cX + col);
            uint s1 = starts[cell + 1];
            for (uint q = starts[cell]; q < s1; q++) {
                uint j = items[q];
                float2 lp = lights[j].pos;
                float dx = wrapDelta(lp.x - sx, p.width);
                float dy = wrapDelta(lp.y - sy, p.height);
                float dd = dx * dx + dy * dy;
                if (dd < best) { best = dd; b = j; bx = dx; by = dy; }
            }
        }
    }

    float L = 0.0, F = 0.0;
    if (b != NONE) {
        float angle = atan2(by, bx) - st.z;
        L = sin(angle); F = cos(angle);
    }
    float D = 1.0 - sqrt(best) / r;
    float prev = st.w;
    if (i == p.watch) watchOut[0] = float4(L, F, D, prev);

    float v = a[26];
    for (uint j = 2; j < 26; j += 6) {
        v += a[j + 5] * tanh(a[j] * L + a[j + 1] * F + a[j + 2] * D + a[j + 3] * prev + a[j + 4]);
    }
    float out = tanh(v);
    float hd = st.z + 0.23 * out;
    if (hd > M_PI_F) hd -= 2.0 * M_PI_F; else if (hd < -M_PI_F) hd += 2.0 * M_PI_F;
    float speed = 0.65 + 2.1 * a[0];
    float nx = sx + speed * cos(hd);
    float ny = sy + speed * sin(hd);
    if (nx >= p.width) nx -= p.width; else if (nx < 0.0) nx += p.width;
    if (ny >= p.height) ny -= p.height; else if (ny < 0.0) ny += p.height;
    if (!(nx < p.width)) nx = 0.0;
    if (!(ny < p.height)) ny = 0.0;
    state[i] = float4(nx, ny, hd, out);

    if (b != NONE && best < 64.0) {
        cand[i] = b;
        atomic_fetch_min_explicit(&claim[b], i, memory_order_relaxed);
    } else {
        cand[i] = NONE;
    }
}

// The winning bidder for each light scores it; a few catches become sparks for the renderer.
kernel void resolve(device const uint* cand [[buffer(0)]],
                    constant SimParams& p [[buffer(1)]],
                    device const uint* claim [[buffer(2)]],
                    device uint* haul [[buffer(3)]],
                    device const LightInstance* lights [[buffer(4)]],
                    device const int* fam [[buffer(5)]],
                    device atomic_uint* eventCount [[buffer(6)]],
                    device float4* events [[buffer(7)]],
                    uint i [[thread_position_in_grid]]) {
    if (i >= p.n) return;
    uint b = cand[i];
    if (b == NONE || claim[b] != i) return;
    haul[i] += 1;
    uint e = atomic_fetch_add_explicit(eventCount, 1u, memory_order_relaxed);
    if (e < 256) events[e] = float4(lights[b].pos, familyHue(fam[i]), 0.0);
}

// Eaten lights reappear somewhere new.
kernel void respawn(device LightInstance* lights [[buffer(0)]],
                    constant SimParams& p [[buffer(1)]],
                    device uint* claim [[buffer(2)]],
                    uint l [[thread_position_in_grid]]) {
    if (l >= p.lightCount) return;
    if (claim[l] == NONE) return;
    uint s = seedFor(p, p.g * 1024u + p.t, l + 0x51ED27u);
    lights[l].pos = spawnLight(p, s);
    claim[l] = NONE;
}

// New generation, or a density/habitat change: scatter every light.
kernel void scatterLights(device LightInstance* lights [[buffer(0)]],
                          constant SimParams& p [[buffer(1)]],
                          device uint* claim [[buffer(2)]],
                          uint l [[thread_position_in_grid]]) {
    if (l >= p.lightCount) return;
    uint s = seedFor(p, p.g * 1024u + 1023u, l + 0xA11CEu);
    lights[l] = LightInstance{ spawnLight(p, s), float(l % 31u) * 0.71, 0.0 };
    claim[l] = NONE;
}

// ------------------------------------------------------------------ evolution

static float score(device const float* genome, device const uint* haul, uint i) {
    float a0 = genome[i * GENES];
    return float(haul[i]) - 1.6 * a0 * a0;
}

static uint tournament(device const float* genome, device const uint* haul, uint n, thread uint& s) {
    uint best = min(n - 1, uint(rnd(s) * float(n)));
    float bs = score(genome, haul, best);
    for (int k = 0; k < 3; k++) {
        uint q = min(n - 1, uint(rnd(s) * float(n)));
        float qs = score(genome, haul, q);
        if (qs > bs) { best = q; bs = qs; }
    }
    return best;
}

kernel void evolve(device const float* oldGenome [[buffer(0)]],
                   constant SimParams& p [[buffer(1)]],
                   device float* newGenome [[buffer(2)]],
                   device const uint* haul [[buffer(3)]],
                   device const int* oldFam [[buffer(4)]],
                   device int* newFam [[buffer(5)]],
                   device uint* parent [[buffer(6)]],
                   device float4* state [[buffer(7)]],
                   uint c [[thread_position_in_grid]]) {
    if (c >= p.n) return;
    uint s = seedFor(p, p.g * 1024u + 1000u, c);
    uint pa = tournament(oldGenome, haul, p.n, s);
    uint pb = p.crossover != 0 ? tournament(oldGenome, haul, p.n, s) : pa;
    device const float* A = oldGenome + pa * GENES;
    device const float* B = oldGenome + pb * GENES;
    device float* dst = newGenome + c * GENES;
    for (uint j = 0; j < GENES; j++) {
        float v = (p.crossover != 0 && rnd(s) < 0.5) ? B[j] : A[j];
        if (rnd(s) * 100.0 < p.mutation) {
            bool trait = j < 2;
            v += (rnd(s) + rnd(s) - 1.0) * (trait ? 0.23 : 0.7);
            v = trait ? clamp(v, 0.0, 1.0) : clamp(v, -4.0, 4.0);
        }
        dst[j] = v;
    }
    newFam[c] = oldFam[pa];
    parent[c] = p.genBaseUid + pa;
    state[c] = float4(rnd(s) * p.width, rnd(s) * p.height, rnd(s) * 6.0, 0.0);
}

kernel void clearHaul(device uint* haul [[buffer(0)]],
                      constant SimParams& p [[buffer(1)]],
                      uint i [[thread_position_in_grid]]) {
    if (i < p.n) haul[i] = 0;
}

// ------------------------------------------------------------------ hand-off to the renderer

kernel void packFish(device const float4* state [[buffer(0)]],
                     constant SimParams& p [[buffer(1)]],
                     device const float* genome [[buffer(2)]],
                     device const int* fam [[buffer(3)]],
                     device float2* prevPos [[buffer(4)]],
                     device FishInstance* out [[buffer(5)]],
                     uint i [[thread_position_in_grid]]) {
    if (i >= p.n) return;
    float4 st = state[i];
    int f = fam[i];
    float2 pos = st.xy;
    float2 before = p.resetPrev != 0 ? pos : prevPos[i];
    prevPos[i] = pos;
    FishInstance o;
    o.pos = pos;
    o.heading = st.z;
    o.hue = familyHue(f);
    o.turn = st.w;
    o.speed = genome[i * GENES];
    o.phase = float(i % 97u) * 0.37;
    o.dim = (p.focus < 0 || p.focus == f) ? 1.0 : 0.18;
    o.prev = before;
    out[i] = o;
}
