// libbinder_ndk minima para testar o shim no PC
#include <cstdint>
#include <cstring>
#include <vector>
struct AParcel { std::vector<int32_t> d; int pos = 0; };
typedef int (*Tr)(void*, uint32_t, const AParcel*, AParcel*);
struct Cls { Tr t; };
extern "C" {
Cls* AIBinder_Class_define(const char*, void*, void*, Tr t) { return new Cls{t}; }
int mock_call(Cls* c, uint32_t code, AParcel* out) { return c->t(nullptr, code, nullptr, out); }
struct Bnd { Cls* c; };
extern int gSent;
int gSent = 0;
const Cls* AIBinder_getClass(Bnd* b) { return b->c; }
int AIBinder_transact(Bnd* b, uint32_t code, AParcel**, AParcel**, uint32_t) { gSent++; return b->c->t(nullptr, code, nullptr, nullptr); }
int32_t AParcel_getDataPosition(const AParcel* p) { return p->pos * 4; }
int AParcel_setDataPosition(const AParcel* p, int32_t v) { if (v < 0 || v % 4 || (size_t)v / 4 > p->d.size()) return -22; const_cast<AParcel*>(p)->pos = v / 4; return 0; }
int AParcel_readInt32(const AParcel* p, int32_t* v) { if ((size_t)p->pos >= p->d.size()) return -61; *v = p->d[const_cast<AParcel*>(p)->pos++]; return 0; }
int AParcel_writeInt32(AParcel* p, int32_t v) { if ((size_t)p->pos < p->d.size()) p->d[p->pos] = v; else p->d.push_back(v); p->pos++; return 0; }
}
