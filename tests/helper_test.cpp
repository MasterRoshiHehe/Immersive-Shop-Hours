// Loads the real helper, gives it a fake game image with 2,000 doors in a 1 GB heap block, and asks it like the script does.
#define NOMINMAX
#include <windows.h>
#include <vise.h>
#include <stdio.h>
#include <string.h>
#include <string>
static int bad; static std::string reply; static vise_event_fn look; static uint8_t *img;
#define CHECK(c) do { if (!(c)) { ++bad; printf("BAD %d %s\n", __LINE__, #c); } } while (0)
static vise_status_t VISE_CALL image(void *, vise_target_image_info_v1 *o) { o->base_address = (uint64_t)img; o->image_size = 0x0B06D000; return VISE_OK; }
static vise_status_t VISE_CALL sub(void *, vise_str_view_t n, vise_event_fn f, void *, vise_handle_t *) { CHECK(n.len == 25 && !memcmp(n.data, "immersive_shop_hours.look", 25)); look = f; return VISE_OK; }
static vise_status_t VISE_CALL emit(void *, vise_str_view_t n, vise_str_view_t p, uint32_t f) { CHECK(n.len == 26 && !memcmp(n.data, "immersive_shop_hours.doors", 26) && f == VISE_EVENT_EMIT_DEFERRED); reply.assign(p.data, p.len); return VISE_OK; }
static void ask(const char *t) { reply.clear(); std::string q = std::string("\"") + t + "\""; look(nullptr, {}, { q.data(), q.size() }); }
static int count(const char *t) { int n = 0; for (size_t p = 0; (p = reply.find(t, p)) != reply.npos; ++p) ++n; return n; }
template <class T> void put(uint8_t *p, T v) { memcpy(p, &v, sizeof v); }
int main() {
    img = (uint8_t *)VirtualAlloc(nullptr, 0x0B06D000, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
    uint8_t *heap = (uint8_t *)VirtualAlloc(nullptr, 1u << 30, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
    uint8_t *groups = heap, *rec = heap + 0x100000, *items = heap + 0x800000, *slots = heap + 0x4000000, *pool = heap + 0x5000000;
    const uint32_t G = 256, N = 2000;
    for (uint32_t g = 0; g < G; ++g) memset(groups + g * 0x110, 0x80, 16);
    put<uint64_t>(pool, (uint64_t)items); put<uint32_t>(pool + 8, 0x110); put<uint32_t>(pool + 12, 27500); put<uint64_t>(pool + 0x28, (uint64_t)slots); put<uint32_t>(pool + 0x30, 0x1FFFF);
    put<uint64_t>(img + 0x0ABBE2E8, (uint64_t)pool);
    uint64_t ids[N];
    for (uint32_t i = 0; i < N; ++i) {
        const uint64_t id = ids[i] = 0x9E3779B97F4A7C15ull * (i + 1); uint8_t *r = rec + i * 0x110, *g = groups + (i * 7 % G) * 0x110; const uint32_t s = i / G;
        g[s] = id & 0x7F; put(g + 16 + s * 16, id); put<uint64_t>(g + 24 + s * 16, (uint64_t)r);
        put(r + 0x10, id); put<uint32_t>(r + 0x2C, 0x1FFFF); put<uint32_t>(r + 0x34, 0x01036000);
        if (i < 40) { // loaded, in a row along x from -500.5
            const uint32_t h = 3u << 17 | (i + 100); put(r + 0x2C, h); put<uint32_t>(slots + (i + 100) * 4, 3u << 17 | 0x1FFFF); put<uint16_t>(r + 0xEA, 0x3800);
            uint8_t *e = items + (i + 100) * 0x110; e[0x30] = 4; put<float>(e + 0x70, 11.5f); put<float>(e + 0x74, 2.f); put<float>(e + 0x78, 7.25f); put<int16_t>(e + 0x7C, (int16_t)(-16 + (int)i)); put<int16_t>(e + 0x7E, -1);
        }
    }
    put<uint32_t>(img + 0x7C22880, G); put<uint32_t>(img + 0x7C22884, N); put<uint64_t>(img + 0x7C22888, (uint64_t)groups);
    HMODULE m = LoadLibraryA("immersive_shop_hours.asi"); CHECK(m); if (!m) return 1;
    vise_host_api_v1 host{}; host.size = sizeof host; host.abi_major = VISE_ABI_MAJOR; host.abi_minor = VISE_ABI_MINOR; host.target_image = image; host.subscribe_event = sub; host.emit_event = emit;
    vise_plugin_info_v1 info{}; auto init = (vise_status_t(VISE_CALL *)(const vise_host_api_v1 *, vise_plugin_info_v1 *))GetProcAddress(m, "vise_plugin_init"); CHECK(init); if (!init) return 1;
    CHECK(init(&host, &info) == VISE_OK && look);
    ask("1 -500.5 -30.0 0 160"); printf("%.230s\n", reply.c_str());
    char first[80]; snprintf(first, sizeof first, "\"0x%016llX 16998400 0.500 1 -500.50 -30.00 7.25\"", ids[0]);
    CHECK(reply.find("\"ok\":true,\"walk\":1,\"n\":2000,") != reply.npos && reply.find(first) != reply.npos && count("0x") == 6); // 0,32,..,160
    LARGE_INTEGER f, a, b; QueryPerformanceFrequency(&f); QueryPerformanceCounter(&a); for (int i = 0; i < 100; ++i) ask("1 -500.5 -30.0 0 160"); QueryPerformanceCounter(&b); printf("walk: %.0f us\n", (b.QuadPart - a.QuadPart) * 1e4 / f.QuadPart);
    char q[120]; snprintf(q, sizeof q, "0 0 0 0 160 0x%016llX 0xDEAD", ids[1500]); put<uint32_t>(rec + 0x34, 0x01036001); ask(q); // remembered doors with fresh flags, plus one far door by id; an unknown id is left out
    CHECK(count("0x") == 7 && reply.find("16998401 ") != reply.npos && reply.find("\"walk\":0") != reply.npos);
    put<uint64_t>(rec + 0x10, 1); ask("0 0 0 0 160"); CHECK(count("0x") == 5); // record used for another door now
    put<uint64_t>(groups + 7 * 0x110 + 24, 0x12345000); DWORD o; VirtualProtect(rec + 0x2000, 0x1000, PAGE_NOACCESS, &o); ask("1 -500.5 -30.0 0 160"); CHECK(reply.find("\"ok\":true") != reply.npos && count("0x") == 4); // unreadable records are skipped
    ask("1 -500.5 -30.0 0 100000"); CHECK(reply.size() < VISE_EVENT_MAX_PAYLOAD_BYTES && reply.substr(reply.size() - 2) == "]}");
    put<uint32_t>(img + 0x7C22880, 77); ask("1 0 0 0 160"); CHECK(reply.find("\"ok\":false") != reply.npos);
    ask(""); look(nullptr, {}, {});
    printf(bad ? "%d bad\n" : "all ok\n", bad); return bad;
}
