// Avisa o qcril (AIDL) que a telefonia esta pronta, para ele parar de reter SMS recebidos.
// Protocolo de cawilliamson/treble_restlessos, patch 0053 (#255). Reescrito para o NDK:
// AServiceManager_checkService nao faz parte do NDK, entao libbinder_ndk e carregada com dlopen.
// Fica dormindo e reenvia so quando o qcril reinicia (link-to-death), sem polling.
#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <android/binder_status.h>
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <condition_variable>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

#ifndef FAST
#define FAST 1  // os testes no PC usam um divisor maior
#endif
static const char* kIface = "vendor.qti.hardware.radio.qcrilhook.IQtiOemHook";
static const transaction_code_t kOemHookRawRequest = 2;
static const int32_t kSetAtelUiStatus = 0x8001a;

#define FUNCS(X) X(AIBinder_Class_define) X(AIBinder_associateClass) X(AIBinder_prepareTransaction) \
    X(AIBinder_transact) X(AIBinder_decStrong) X(AIBinder_linkToDeath) X(AIBinder_DeathRecipient_new) \
    X(AParcel_writeInt32) X(AParcel_writeByteArray) X(AParcel_delete)
#define DECL(f) static decltype(&::f) p_##f;
FUNCS(DECL)
static AIBinder* (*p_checkService)(const char*);
static void (*p_startThreadPool)();
static bool (*p_setMaxThreads)(uint32_t);
static AIBinder_Class* gClass;

static bool load() {
    void* h = dlopen("libbinder_ndk.so", RTLD_NOW);
    if (!h) { fprintf(stderr, "dlopen: %s\n", dlerror()); return false; }
    bool ok = true;
    auto get = [&](const char* n) { void* s = dlsym(h, n); if (!s) { fprintf(stderr, "falta %s\n", n); ok = false; } return s; };
#define LOAD(f) p_##f = reinterpret_cast<decltype(p_##f)>(get(#f));
    FUNCS(LOAD)
    p_checkService = reinterpret_cast<decltype(p_checkService)>(get("AServiceManager_checkService"));
    p_startThreadPool = reinterpret_cast<decltype(p_startThreadPool)>(get("ABinderProcess_startThreadPool"));
    p_setMaxThreads = reinterpret_cast<decltype(p_setMaxThreads)>(get("ABinderProcess_setThreadPoolMaxThreadCount"));
    return ok;
}

struct Death { std::mutex m; std::condition_variable cv; bool dead = false; };
static void onDied(void* c) {
    auto* d = static_cast<Death*>(c);
    { std::lock_guard<std::mutex> l(d->m); d->dead = true; }
    d->cv.notify_all();
}

static binder_status_t sendReady(AIBinder* hook) {
    int8_t req[17];
    int32_t id = kSetAtelUiStatus, len = 1;
    memcpy(req, "QOEMHOOK", 8); memcpy(req + 8, &id, 4); memcpy(req + 12, &len, 4); req[16] = 1;
    AParcel *in = nullptr, *out = nullptr;
    binder_status_t s = p_AIBinder_prepareTransaction(hook, &in);
    if (s == STATUS_OK) s = p_AParcel_writeInt32(in, 1);
    if (s == STATUS_OK) s = p_AParcel_writeByteArray(in, req, sizeof(req));
    if (s == STATUS_OK) s = p_AIBinder_transact(hook, kOemHookRawRequest, &in, &out, FLAG_ONEWAY);
    if (in) p_AParcel_delete(in);
    if (out) p_AParcel_delete(out);
    return s;
}

static void watch(std::string inst) {
    const std::string name = std::string(kIface) + "/" + inst;
    int wait = 1, misses = 0;
    for (;;) {
        AIBinder* hook = p_checkService(name.c_str());
        if (!hook) {
            // o segundo chip pode nao existir: apos ~10 min, desiste desse slot
            if (++misses > 24) { printf("%s: nao encontrado, encerrando\n", inst.c_str()); fflush(stdout); return; }
            usleep(wait * 1000000 / FAST); if (wait < 30) wait = wait * 2 > 30 ? 30 : wait * 2;
            continue;
        }
        misses = 0; wait = 1;
        if (!p_AIBinder_associateClass(hook, gClass)) {
            printf("%s: interface inesperada, encerrando\n", inst.c_str()); fflush(stdout);
            p_AIBinder_decStrong(hook); return;
        }
        auto* d = new Death;  // vive ate o fim: a notificacao pode chegar atrasada
        auto* rec = p_AIBinder_DeathRecipient_new(onDied);
        bool linked = p_AIBinder_linkToDeath(hook, rec, d) == STATUS_OK;
        binder_status_t a = sendReady(hook);
        usleep(5000000 / FAST);  // o qcril pode ignorar um pedido feito logo apos o registro
        binder_status_t b = sendReady(hook);
        printf("%s: enviado (%d, %d)%s\n", inst.c_str(), a, b, linked ? "" : " sem link-to-death"); fflush(stdout);
        if (linked) { std::unique_lock<std::mutex> l(d->m); d->cv.wait(l, [&] { return d->dead; }); }
        else usleep(60000000 / FAST);
        p_AIBinder_decStrong(hook);
        usleep(2000000 / FAST);
    }
}

int main(int argc, char** argv) {
    if (!load()) return 2;
    gClass = p_AIBinder_Class_define(kIface, [](void*) -> void* { return nullptr; }, [](void*) {},
        [](AIBinder*, transaction_code_t, const AParcel*, AParcel*) -> binder_status_t { return STATUS_UNKNOWN_TRANSACTION; });
    // mesmo usuario (radio) que a versao original usa
    if (getuid() == 0 && (setgid(1001) || setuid(1001))) { perror("setuid radio"); return 3; }
    p_setMaxThreads(1); p_startThreadPool();
    std::vector<std::thread> t;
    for (int i = 1; i < argc; i++) t.emplace_back(watch, std::string(argv[i]));
    for (auto& x : t) x.join();
}
