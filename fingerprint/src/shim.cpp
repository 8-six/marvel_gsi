// Filtro carregado dentro do HAL Egis (fingerprint-service-rbs) da Motorola.
// Intercepta AIBinder_Class_define para envolver o onTransact de IFingerprint e ISession:
//  - getSensorProps: halHandlesDisplayTouches=false, para o framework enviar onPointerDown/Up;
//  - onPointerDown: liga o HBM do painel antes de o HAL capturar; onPointerUp/Cancel/close: desliga.
// Intercepta AIBinder_transact para desligar o HBM quando o HAL avisa o resultado (ISessionCallback):
// apos o desbloqueio o framework fecha a tela da digital e NAO envia onPointerUp (medido em 27/12/2026).
// Comportamento baseado em fingerprint/ de LineageOS sm7635-common (Apache-2.0), sem processo extra.
#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <android/binder_status.h>
#include <android/log.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdint.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

#define LOGI(...) __android_log_print(ANDROID_LOG_INFO, "marvel_fps", __VA_ARGS__)
#define LOGE(...) __android_log_print(ANDROID_LOG_ERROR, "marvel_fps", __VA_ARGS__)
#ifndef HBM_MAX_MS
#define HBM_MAX_MS 1500
#endif

// uapi/display/drm/sde_drm.h da Motorola
struct panel_param_info { uint32_t param_idx; uint32_t value; };
static const unsigned long kSetPanelFeature = _IOWR('d', 0xA0 - 1, struct panel_param_info);
enum { PARAM_HBM = 0, HBM_OFF = 0, HBM_ON = 2 };

static pthread_mutex_t gLock = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t gCond = PTHREAD_COND_INITIALIZER;
static bool gOn = false, gThread = false;
static struct timespec gDeadline;

static bool panel(uint32_t v) {
    int fd = open("/dev/dri/card0", O_RDWR | O_CLOEXEC);
    if (fd < 0) { LOGE("card0: %s", strerror(errno)); return false; }
    panel_param_info p = {PARAM_HBM, v};
    int r = ioctl(fd, kSetPanelFeature, &p), e = errno;
    close(fd);
    if (r < 0) LOGE("HBM=%u falhou: %s", v, strerror(e)); else LOGI("HBM=%u", v);
    return r >= 0;
}

static void* watchdog(void*) {  // garante que a tela nao fique presa em brilho maximo
    pthread_mutex_lock(&gLock);
    for (;;) {
        if (!gOn) { pthread_cond_wait(&gCond, &gLock); continue; }
        struct timespec d = gDeadline;
        if (pthread_cond_timedwait(&gCond, &gLock, &d) == ETIMEDOUT && gOn) {
            struct timespec n; clock_gettime(CLOCK_REALTIME, &n);
            if (n.tv_sec > gDeadline.tv_sec || (n.tv_sec == gDeadline.tv_sec && n.tv_nsec >= gDeadline.tv_nsec)) {
                LOGE("HBM ligado por tempo demais, desligando");
                if (panel(HBM_OFF)) gOn = false;
                else { gDeadline = n; gDeadline.tv_sec += 1; }
            }
        }
    }
    return nullptr;
}

static void hbm(bool on) {
    pthread_mutex_lock(&gLock);
    if (on) {
        clock_gettime(CLOCK_REALTIME, &gDeadline);
        gDeadline.tv_sec += HBM_MAX_MS / 1000; gDeadline.tv_nsec += (HBM_MAX_MS % 1000) * 1000000L;
        if (gDeadline.tv_nsec >= 1000000000L) { gDeadline.tv_sec++; gDeadline.tv_nsec -= 1000000000L; }
        if (!gThread) { pthread_t t; if (!pthread_create(&t, nullptr, watchdog, nullptr)) { pthread_detach(t); gThread = true; } }
        if (!gOn && gThread) gOn = panel(HBM_ON);  // sem vigia, nao liga
    } else if (gOn && panel(HBM_OFF)) gOn = false;
    pthread_cond_signal(&gCond);
    pthread_mutex_unlock(&gLock);
}

// Percorre a resposta de getSensorProps() e altera um unico booleano. Qualquer surpresa: nao mexe.
static bool skipParcelable(AParcel* p, bool marker) {
    int32_t m = 1, size; int32_t at;
    if (marker && (AParcel_readInt32(p, &m) || m != 1)) return false;
    at = AParcel_getDataPosition(p);
    if (AParcel_readInt32(p, &size) || size < 4 || size > 65536) return false;
    return AParcel_setDataPosition(p, at + size) == STATUS_OK;
}
static bool fixProps(AParcel* p, int32_t begin) {
    int32_t ex, n;
    if (AParcel_setDataPosition(p, begin) || AParcel_readInt32(p, &ex) || ex != 0) return false;
    if (AParcel_readInt32(p, &n) || n < 1 || n > 4) return false;
    for (int i = 0; i < n; i++) {
        int32_t m, size, type, locs, v[4];
        if (AParcel_readInt32(p, &m) || m != 1) return false;
        const int32_t at = AParcel_getDataPosition(p);
        if (AParcel_readInt32(p, &size) || size < 32 || size > 65536) return false;
        if (!skipParcelable(p, true)) return false;                                   // commonProps
        if (AParcel_readInt32(p, &type) || type < 0 || type > 6) return false;        // sensorType
        if (AParcel_readInt32(p, &locs) || locs < 0 || locs > 16) return false;       // sensorLocations
        for (int k = 0; k < locs; k++) if (!skipParcelable(p, true)) return false;
        int32_t handles = 0;
        for (int k = 0; k < 4; k++) {
            if (k == 2) handles = AParcel_getDataPosition(p);
            if (AParcel_readInt32(p, &v[k]) || (v[k] != 0 && v[k] != 1)) return false;
        }
        if (AParcel_getDataPosition(p) > at + size) return false;
        LOGI("sensor tipo=%d locais=%d nav=%d detect=%d touches=%d illum=%d", type, locs, v[0], v[1], v[2], v[3]);
        if (v[2]) {
            if (AParcel_setDataPosition(p, handles) || AParcel_writeInt32(p, 0)) return false;
        }
        if (AParcel_setDataPosition(p, at + size)) return false;
    }
    return true;
}

static AIBinder_Class_onTransact gFp, gSession;
static binder_status_t onFp(AIBinder* b, transaction_code_t c, const AParcel* in, AParcel* out) {
    if (c != 1 || !out) return gFp(b, c, in, out);
    const int32_t begin = AParcel_getDataPosition(out);
    binder_status_t s = gFp(b, c, in, out);
    if (s == STATUS_OK) {
        const int32_t end = AParcel_getDataPosition(out);
        if (!fixProps(out, begin)) LOGE("getSensorProps com formato inesperado, sem alteracao");
        AParcel_setDataPosition(out, end);
    }
    return s;
}
static binder_status_t onSession(AIBinder* b, transaction_code_t c, const AParcel* in, AParcel* out) {
    // codigos de ISession V3: close=11, down=12, up=13, downCtx=18, upCtx=19, cancelCtx=21
    if (c == 12 || c == 18) hbm(true);
    binder_status_t s = gSession(b, c, in, out);
    if (c == 11 || c == 13 || c == 19 || c == 21) hbm(false);
    return s;
}

static AIBinder_Class* gCallback;
static void* realSym(const char* n) {
    void* h = dlopen("libbinder_ndk.so", RTLD_NOW);
    return h ? dlsym(h, n) : nullptr;
}

// ISessionCallback V3: onError=4, onEnrollmentProgress=5, onAuthenticationSucceeded=6, onAuthenticationFailed=7,
// onLockoutTimed=8, onLockoutPermanent=9, onInteractionDetected=11, onSessionClosed=16
static bool endsCapture(transaction_code_t c) { return (c >= 4 && c <= 9) || c == 11 || c == 16; }

extern "C" __attribute__((visibility("default")))
binder_status_t AIBinder_transact(AIBinder* b, transaction_code_t c, AParcel** in, AParcel** out, binder_flags_t f) {
    static decltype(&AIBinder_transact) real;
    if (!real) real = reinterpret_cast<decltype(real)>(realSym("AIBinder_transact"));
    if (!real) { LOGE("AIBinder_transact original nao encontrada"); return STATUS_UNEXPECTED_NULL; }
    // le a classe antes: o binder pode ser liberado durante a chamada
    const bool end = gCallback && b && endsCapture(c) && AIBinder_getClass(b) == gCallback;
    binder_status_t s = real(b, c, in, out, f);  // avisa primeiro: o ioctl leva ~20 ms e atrasaria o desbloqueio
    if (end) hbm(false);
    return s;
}

extern "C" __attribute__((visibility("default")))
AIBinder_Class* AIBinder_Class_define(const char* desc, AIBinder_Class_onCreate cr, AIBinder_Class_onDestroy de,
                                      AIBinder_Class_onTransact tr) {
    // chamado por inicializadores estaticos: nada aqui depende de construtores deste arquivo
    static decltype(&AIBinder_Class_define) real;
    if (!real) {
        real = reinterpret_cast<decltype(real)>(realSym("AIBinder_Class_define"));
        if (!real) { LOGE("AIBinder_Class_define original nao encontrada"); return nullptr; }
    }
    if (desc && tr) {
        if (!gFp && !strcmp(desc, "android.hardware.biometrics.fingerprint.IFingerprint")) { gFp = tr; tr = onFp; LOGI("IFingerprint ok"); }
        else if (!gSession && !strcmp(desc, "android.hardware.biometrics.fingerprint.ISession")) { gSession = tr; tr = onSession; LOGI("ISession ok"); }
    }
    AIBinder_Class* k = real(desc, cr, de, tr);
    if (desc && !strcmp(desc, "android.hardware.biometrics.fingerprint.ISessionCallback")) { gCallback = k; LOGI("ISessionCallback ok"); }
    return k;
}
