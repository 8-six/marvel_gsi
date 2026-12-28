#include <cassert>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <unistd.h>
#include <vector>
struct AParcel { std::vector<int32_t> d; int pos = 0; };
typedef int (*Tr)(void*, uint32_t, const AParcel*, AParcel*);
extern "C" { void* AIBinder_Class_define(const char*, void*, void*, Tr); int mock_call(void*, uint32_t, AParcel*); int AIBinder_transact(void*, uint32_t, AParcel**, AParcel**, uint32_t); int AParcel_writeInt32(AParcel*, int32_t);
int __android_log_print(int, const char*, const char* f, ...) { va_list a; va_start(a, f); printf("   log: "); vprintf(f, a); puts(""); va_end(a); return 0; } }
std::string ev; int failOff = 0;
extern "C" int open(const char* p, int, ...) { return strstr(p, "card0") ? 77 : -1; }
#ifdef __BIONIC__
extern "C" int ioctl(int fd, int r0, ...) { const unsigned long r = (unsigned)r0;
#define r_last r0
#else
extern "C" int ioctl(int fd, unsigned long r, ...) throw() {
#define r_last r
#endif
  va_list a; va_start(a, r_last); uint32_t* v = va_arg(a, uint32_t*); va_end(a);
  assert(fd == 77 && r == 0xc008649f && v[0] == 0); if (v[1] == 0 && failOff) { failOff--; return -1; } ev += v[1] ? "+" : "-"; return 0; }
std::vector<int32_t> resp;
int fpT(void*, uint32_t, const AParcel*, AParcel* o) { for (int v : resp) AParcel_writeInt32(o, v); return 0; }
int seT(void*, uint32_t c, const AParcel*, AParcel*) { ev += "[" + std::to_string(c) + "]"; return 0; }
std::vector<int32_t> props(int touches) {
  // commonProps(16 bytes), tipo 3, 1 local (28 bytes), nav, detect, touches, illum, touchParams=null
  std::vector<int32_t> b = {1, 16, 9, 9, 9, 3, 1, 1, 28, 0, 636, 2504, 106, 0, 0, 0, 1, touches, 0, 0};
  std::vector<int32_t> r = {0, 1, 1, (int)(b.size() + 1) * 4}; r.insert(r.end(), b.begin(), b.end()); return r; }
#define CHECK(x) do { if (!(x)) { printf("FALHOU linha %d: %s (ev=%s)\n", __LINE__, #x, ev.c_str()); return 1; } } while (0)
int main() {
  void* f = AIBinder_Class_define("android.hardware.biometrics.fingerprint.IFingerprint", 0, 0, fpT);
  void* s = AIBinder_Class_define("android.hardware.biometrics.fingerprint.ISession", 0, 0, seT);
  void* o = AIBinder_Class_define("com.motorola.hardware.biometric.fingerprint.IMotoFingerPrint", 0, 0, seT);
  { AParcel p; resp = props(1); mock_call(f, 1, &p); CHECK(p.d == props(0)); CHECK(p.pos == (int)p.d.size()); }
  { AParcel p; resp = props(0); mock_call(f, 1, &p); CHECK(p.d == props(0)); }
  { AParcel p; resp = props(1); mock_call(f, 2, &p); CHECK(p.d == props(1)); }                      // createSession intacto
  for (size_t n = 0; n < props(1).size() - 3; n++) { AParcel p; resp = props(1); resp.resize(n); mock_call(f, 1, &p); CHECK(p.d == resp); }  // truncado
  { AParcel p; resp = props(1); resp[1] = 1 << 30; mock_call(f, 1, &p); CHECK(p.d == resp); }
  { AParcel p; resp = {-3, 0}; mock_call(f, 1, &p); CHECK(p.d == resp); }
  void* k = AIBinder_Class_define("android.hardware.biometrics.fingerprint.ISessionCallback", 0, 0, seT);
  struct { void* c; } cb{k}, other{o};
  { AParcel q; for (int c : {4, 5, 6, 7, 8, 9, 11, 16}) { ev = ""; mock_call(s, 18, &q); CHECK(AIBinder_transact(&cb, c, 0, 0, 1) == 0);
      CHECK(ev == "+[18][" + std::to_string(c) + "]-"); mock_call(s, 19, &q); CHECK(ev == "+[18][" + std::to_string(c) + "]-[19]"); } }  // resultado desliga uma vez, depois do aviso
  { AParcel q; for (int c : {1, 2, 3, 10, 12, 15}) { ev = ""; mock_call(s, 18, &q); AIBinder_transact(&cb, c, 0, 0, 1); CHECK(ev == "+[18][" + std::to_string(c) + "]"); mock_call(s, 19, &q); } }  // onAcquired nao apaga
  { AParcel q; ev = ""; mock_call(s, 18, &q); AIBinder_transact(&other, 6, 0, 0, 1); CHECK(ev == "+[18][6]"); mock_call(s, 19, &q); }  // outra interface
  { AParcel q; ev = ""; mock_call(s, 18, &q); AIBinder_transact(&cb, 5, 0, 0, 1); mock_call(s, 18, &q); mock_call(s, 19, &q); CHECK(ev == "+[18][5]-+[18][19]-"); }  // cadastro: novo toque reacende
  AParcel p; ev = ""; mock_call(s, 18, &p); mock_call(s, 19, &p); CHECK(ev == "+[18][19]-");
  ev = ""; mock_call(s, 12, &p); mock_call(s, 12, &p); mock_call(s, 13, &p); mock_call(s, 11, &p); CHECK(ev == "+[12][12][13]-[11]");
  ev = ""; mock_call(s, 15, &p); mock_call(o, 12, &p); CHECK(ev == "[15][12]");                     // outra interface nao aciona
  ev = ""; mock_call(s, 18, &p); usleep(500000); CHECK(ev == "+[18]-");                             // vigia
  ev = ""; failOff = 1; mock_call(s, 18, &p); mock_call(s, 19, &p); usleep(500000); CHECK(ev == "+[18][19]-");  // falha ao desligar: vigia repete
  puts("TODOS OS TESTES PASSARAM"); fflush(stdout); _exit(0); }
