// Immersive Shop Hours helper: tells scripts\immersive_shop_hours.luau which world doors are near and whether they are locked.
// The script asks with an event, this answers with one. It only reads the game's door list, hooks nothing, changes nothing and
// does no work of its own. VISE's own door calls take about 10 ms each because they ask Windows about the whole heap first;
// here a read is a plain guarded copy. Door list layout: VISE docs/re-deep/world-doors-1.0.2.1.md.
//
// immersive_shop_hours.look  "walk x y z r id id ..."  walk 1: go through the whole door list and remember the loaded doors
//                            within r metres (ground plane) of x y; walk 0: look only at the remembered ones again.
//                            The ids are always looked at.
// immersive_shop_hours.doors {"ok":true,"walk":1,"n":doors in the list,"us":time taken,"d":["id flags ratio loaded x y z", ...]}
#define NOMINMAX
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <vise.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <string>
#include <unordered_map>
#include <vector>

namespace {
constexpr uintptr_t kTable = 0x07C22880, kPool = 0x0ABBE2E8; // game 1.0.2.1
constexpr uint64_t kMinImage = 0x0B06D000;
constexpr uint32_t kNoObject = 0x1FFFF;
constexpr size_t kMaxNear = 250;

const vise_host_api_v1 *g_host;
vise_handle_t g_event;
uintptr_t g_base;
std::unordered_map<uint64_t, uintptr_t> g_records; // every door of the last walk
std::vector<uint64_t> g_near;

struct Group { uint8_t ctrl[16]; struct { uint64_t id; uintptr_t record; } slot[16]; };
struct Pool { uintptr_t items; uint32_t stride, capacity, used, r; uintptr_t pages; uint64_t next; uintptr_t slots; uint32_t mask, p; };
static_assert(sizeof(Group) == 0x110 && sizeof(Pool) == 0x38);
struct Door { uint32_t flags, object; float ratio, x, y, z; bool loaded; };

// False when any of it can't be read. Kept out of line: only a call inside __try is guarded.
__declspec(noinline) void copy_raw(void *to, const void *from, size_t n) { memcpy(to, from, n); }
__declspec(noinline) bool copy(void *to, uintptr_t from, size_t n) {
    if (from < 0x10000 || from > 0x7FFFFFFE0000 - n) return false;
    __try { copy_raw(to, reinterpret_cast<const void *>(from), n); return true; }
    __except (EXCEPTION_EXECUTE_HANDLER) { return false; }
}
template <class T> bool read(uintptr_t from, T &to) { return copy(&to, from, sizeof to); }

float half(uint16_t h) {
    const int e = h >> 10 & 31, m = h & 1023;
    const float v = e == 31 ? 0.f : e ? ldexpf(1.f + m / 1024.f, e - 15) : ldexpf(static_cast<float>(m), -24);
    return h & 0x8000 ? -v : v;
}
bool place(const Pool &pool, uint32_t handle, Door &d) {
    const uint32_t i = handle & 0x1FFFF;
    uint32_t state;
    uint8_t e[0x80];
    if (i >= pool.capacity || !read(pool.slots + i * 4ull, state) || (~state & pool.mask) || (state & 0x07FE0000) != (handle & 0xFFFE0000) ||
        !read(pool.items + static_cast<uint64_t>(i) * pool.stride, e) || e[0x30] != 4) return false;
    float p[3];
    int16_t s[2];
    memcpy(p, e + 0x70, sizeof p);
    memcpy(s, e + 0x7C, sizeof s);
    d.x = p[0] + 32.f * s[0]; d.y = p[1] + 32.f * s[1]; d.z = p[2];
    return fabsf(d.x) <= 65536 && fabsf(d.y) <= 65536 && fabsf(d.z) <= 16384;
}
bool door(const Pool *pool, uint64_t id, uintptr_t record, Door &d) {
    uint8_t r[0xF0];
    uint64_t own;
    uint16_t ratio;
    if (!read(record, r)) return false;
    memcpy(&own, r + 0x10, 8);
    if (own != id) return false;
    memcpy(&d.object, r + 0x2C, 4);
    memcpy(&d.flags, r + 0x34, 4);
    memcpy(&ratio, r + 0xEA, 2);
    d.ratio = half(ratio);
    d.x = d.y = d.z = 0;
    d.loaded = d.object != kNoObject && pool && place(*pool, d.object, d);
    return true;
}
bool walk(const Pool *pool, double x, double y, double radius) {
    struct { uint32_t groups, doors; uintptr_t at; } h;
    if (!read(g_base + kTable, h) || !h.groups || h.groups > 16384 || h.groups & (h.groups - 1) || h.doors > h.groups * 16) return false;
    static std::vector<Group> groups;
    groups.resize(h.groups);
    if (!copy(groups.data(), h.at, h.groups * sizeof(Group))) return false;
    g_records.clear();
    g_near.clear();
    for (const Group &g : groups) for (int i = 0; i < 16; ++i) {
        const uint64_t id = g.slot[i].id;
        Door d;
        if (g.ctrl[i] != (id & 0x7F) || !id || !door(pool, id, g.slot[i].record, d)) continue;
        g_records[id] = g.slot[i].record;
        if (d.loaded && hypot(d.x - x, d.y - y) <= radius && g_near.size() < kMaxNear) g_near.push_back(id);
    }
    return true;
}
void answer(std::string &out, const Pool *pool, uint64_t id) {
    const auto r = g_records.find(id);
    Door d;
    if (r == g_records.end() || out.size() > VISE_EVENT_MAX_PAYLOAD_BYTES - 256 || !door(pool, id, r->second, d)) return;
    char t[128];
    snprintf(t, sizeof t, "%s\"0x%016llX %u %.3f %d %.2f %.2f %.2f\"", out.back() == '[' ? "" : ",", static_cast<unsigned long long>(id), d.flags, d.ratio, d.loaded, d.x, d.y, d.z);
    out += t;
}
void VISE_CALL on_look(void *, vise_str_view_t, vise_str_view_t payload) {
    LARGE_INTEGER hz, a, b;
    QueryPerformanceCounter(&a);
    if (payload.len < 3 || payload.data[0] != '"') return;
    const std::string text(payload.data + 1, payload.len - 2);
    char *p = const_cast<char *>(text.c_str());
    const bool all = strtol(p, &p, 10) != 0;
    const double x = strtod(p, &p), y = strtod(p, &p);
    strtod(p, &p);
    const double radius = strtod(p, &p);

    if (!g_base) {
        vise_target_image_info_v1 image{};
        image.size = sizeof image;
        if (g_host->target_image(g_host->ctx, &image) != VISE_OK || image.image_size < kMinImage) return;
        g_base = static_cast<uintptr_t>(image.base_address);
    }
    uintptr_t at;
    Pool pool;
    const bool pool_ok = read(g_base + kPool, at) && read(at, pool) && pool.stride >= 0x80 && pool.stride <= 0x4000 && pool.mask && pool.capacity <= 0x20000;
    const Pool *const objects = pool_ok ? &pool : nullptr;
    const bool ok = !all || walk(objects, x, y, radius);
    std::string out;
    out.reserve(8192);
    out = "\"d\":[";
    for (;;) {
        char *end;
        const uint64_t id = strtoull(p, &end, 16);
        if (end == p) break;
        p = end;
        answer(out, objects, id);
    }
    for (const uint64_t id : g_near) answer(out, objects, id);
    QueryPerformanceCounter(&b);
    QueryPerformanceFrequency(&hz);
    char head[96];
    snprintf(head, sizeof head, "{\"ok\":%s,\"walk\":%d,\"n\":%zu,\"us\":%lld,", ok ? "true" : "false", all, g_records.size(), (b.QuadPart - a.QuadPart) * 1000000 / hz.QuadPart);
    out = head + out + "]}";
    g_host->emit_event(g_host->ctx, vise_str_view_t{ "immersive_shop_hours.doors", 26 }, vise_str_view_t{ out.data(), out.size() }, VISE_EVENT_EMIT_DEFERRED);
}
} // namespace

VISE_PLUGIN_ENTRY(const vise_host_api_v1 *host, vise_plugin_info_v1 *info) {
    if (!vise_host_compatible(host) || !info) return VISE_ERR_ABI_MISMATCH;
    g_host = host;
    info->size = sizeof *info; info->abi_major = VISE_ABI_MAJOR; info->abi_minor = VISE_ABI_MINOR;
    info->name = vise_str_view_t{ "immersive_shop_hours", 20 }; info->version = vise_str_view_t{ "0.3.0", 5 }; info->author = vise_str_view_t{ "M. Roshi", 8 };
    return host->subscribe_event(host->ctx, vise_str_view_t{ "immersive_shop_hours.look", 25 }, on_look, nullptr, &g_event);
}
VISE_PLUGIN_SHUTDOWN(const vise_host_api_v1 *) { g_records.clear(); g_near.clear(); }
