// Loaded by Motorola's Egis fingerprint service (fingerprint-service-rbs) in place of libgf_hal.so.
//
// It wraps onTransact of IFingerprint and ISession, through AIBinder_Class_define:
//  - getSensorProps: sets halHandlesDisplayTouches to false, so the framework sends onPointerDown
//    and onPointerUp;
//  - onPointerDown: turns the panel HBM on before the HAL captures the finger;
//  - onPointerUp, onPointerCancel and close: turn it off.
//
// It also wraps AIBinder_transact, to turn HBM off when the HAL reports a result. After an unlock,
// the framework closes the fingerprint view without sending onPointerUp.
//
// Based on the behavior of fingerprint/ in LineageOS sm7635-common (Apache-2.0).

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

#define FINGERPRINT_AIDL "android.hardware.biometrics.fingerprint."

namespace {

// From uapi/display/drm/sde_drm.h, in Motorola's kernel.
struct panel_param_info {
  uint32_t param_idx;
  uint32_t value;
};

constexpr unsigned long kSetPanelFeature = _IOWR('d', 0xA0 - 1, struct panel_param_info);
constexpr uint32_t kParamHbm = 0;
constexpr uint32_t kHbmOff = 0;
constexpr uint32_t kHbmOn = 2;
constexpr long kNanosPerSecond = 1000000000L;

pthread_mutex_t gLock = PTHREAD_MUTEX_INITIALIZER;
pthread_cond_t gChanged = PTHREAD_COND_INITIALIZER;
bool gHbmOn = false;
bool gWatchdogRunning = false;
struct timespec gDeadline;

bool setPanelHbm(uint32_t value) {
  int fd = open("/dev/dri/card0", O_RDWR | O_CLOEXEC);
  if (fd < 0) {
    LOGE("card0: %s", strerror(errno));
    return false;
  }

  panel_param_info param = {kParamHbm, value};
  int result = ioctl(fd, kSetPanelFeature, &param);
  int error = errno;
  close(fd);

  if (result < 0) {
    LOGE("HBM=%u failed: %s", value, strerror(error));
    return false;
  }

  LOGI("HBM=%u", value);
  return true;
}

bool isPast(const struct timespec& now, const struct timespec& deadline) {
  if (now.tv_sec != deadline.tv_sec)
    return now.tv_sec > deadline.tv_sec;
  return now.tv_nsec >= deadline.tv_nsec;
}

// Keeps the screen from getting stuck at maximum brightness.
void* watchdog(void*) {
  pthread_mutex_lock(&gLock);

  for (;;) {
    if (!gHbmOn) {
      pthread_cond_wait(&gChanged, &gLock);
      continue;
    }

    struct timespec deadline = gDeadline;
    if (pthread_cond_timedwait(&gChanged, &gLock, &deadline) != ETIMEDOUT || !gHbmOn)
      continue;

    // A new touch may have moved the deadline while this thread was waking up.
    struct timespec now;
    clock_gettime(CLOCK_REALTIME, &now);
    if (!isPast(now, gDeadline))
      continue;

    LOGE("HBM was on for too long, turning it off");
    if (setPanelHbm(kHbmOff)) {
      gHbmOn = false;
    } else {
      gDeadline = now;
      gDeadline.tv_sec += 1;
    }
  }

  return nullptr;
}

void startWatchdog() {
  if (gWatchdogRunning)
    return;

  pthread_t thread;
  if (pthread_create(&thread, nullptr, watchdog, nullptr) == 0) {
    pthread_detach(thread);
    gWatchdogRunning = true;
  }
}

void turnHbmOn() {
  pthread_mutex_lock(&gLock);

  clock_gettime(CLOCK_REALTIME, &gDeadline);
  gDeadline.tv_sec += HBM_MAX_MS / 1000;
  gDeadline.tv_nsec += (HBM_MAX_MS % 1000) * 1000000L;
  if (gDeadline.tv_nsec >= kNanosPerSecond) {
    gDeadline.tv_sec++;
    gDeadline.tv_nsec -= kNanosPerSecond;
  }

  startWatchdog();
  if (!gHbmOn && gWatchdogRunning)
    gHbmOn = setPanelHbm(kHbmOn);

  pthread_cond_signal(&gChanged);
  pthread_mutex_unlock(&gLock);
}

void turnHbmOff() {
  pthread_mutex_lock(&gLock);

  if (gHbmOn && setPanelHbm(kHbmOff))
    gHbmOn = false;

  pthread_cond_signal(&gChanged);
  pthread_mutex_unlock(&gLock);
}

// On anything unexpected, the reply must stay as it was.

bool readInt(AParcel* parcel, int32_t* value) {
  return AParcel_readInt32(parcel, value) == STATUS_OK;
}

bool readIntInRange(AParcel* parcel, int32_t* value, int32_t min, int32_t max) {
  return readInt(parcel, value) && *value >= min && *value <= max;
}

// A non-null parcelable starts with 1, followed by its size, which counts the size field itself.
bool skipParcelable(AParcel* parcel) {
  int32_t present;
  if (!readIntInRange(parcel, &present, 1, 1))
    return false;

  int32_t start = AParcel_getDataPosition(parcel);
  int32_t size;
  if (!readIntInRange(parcel, &size, 4, 65536))
    return false;

  return AParcel_setDataPosition(parcel, start + size) == STATUS_OK;
}

bool fixSensor(AParcel* parcel) {
  int32_t present;
  if (!readIntInRange(parcel, &present, 1, 1))
    return false;

  const int32_t start = AParcel_getDataPosition(parcel);
  int32_t size;
  if (!readIntInRange(parcel, &size, 32, 65536))
    return false;

  if (!skipParcelable(parcel))
    return false;  // commonProps

  int32_t type;
  int32_t locations;
  if (!readIntInRange(parcel, &type, 0, 6))
    return false;
  if (!readIntInRange(parcel, &locations, 0, 16))
    return false;
  for (int i = 0; i < locations; i++) {
    if (!skipParcelable(parcel))
      return false;
  }

  int32_t navigation;
  int32_t detectInteraction;
  int32_t displayTouches;
  int32_t illumination;
  if (!readIntInRange(parcel, &navigation, 0, 1))
    return false;
  if (!readIntInRange(parcel, &detectInteraction, 0, 1))
    return false;
  const int32_t displayTouchesAt = AParcel_getDataPosition(parcel);
  if (!readIntInRange(parcel, &displayTouches, 0, 1))
    return false;
  if (!readIntInRange(parcel, &illumination, 0, 1))
    return false;

  if (AParcel_getDataPosition(parcel) > start + size)
    return false;

  LOGI("sensor type=%d locations=%d nav=%d detect=%d touches=%d illum=%d", type, locations,
       navigation, detectInteraction, displayTouches, illumination);

  if (displayTouches) {
    if (AParcel_setDataPosition(parcel, displayTouchesAt) != STATUS_OK)
      return false;
    if (AParcel_writeInt32(parcel, 0) != STATUS_OK)
      return false;
  }

  return AParcel_setDataPosition(parcel, start + size) == STATUS_OK;
}

bool fixSensorProps(AParcel* parcel, int32_t begin) {
  int32_t exception;
  int32_t count;

  if (AParcel_setDataPosition(parcel, begin) != STATUS_OK)
    return false;
  if (!readIntInRange(parcel, &exception, 0, 0))
    return false;
  if (!readIntInRange(parcel, &count, 1, 4))
    return false;

  for (int i = 0; i < count; i++) {
    if (!fixSensor(parcel))
      return false;
  }

  return true;
}

// Transaction codes of version 3 of the interfaces.

enum FingerprintCode : transaction_code_t {
  kGetSensorProps = 1,
};

enum SessionCode : transaction_code_t {
  kClose = 11,
  kPointerDown = 12,
  kPointerUp = 13,
  kPointerDownWithContext = 18,
  kPointerUpWithContext = 19,
  kPointerCancelWithContext = 21,
};

enum CallbackCode : transaction_code_t {
  kError = 4,
  kEnrollmentProgress = 5,
  kAuthenticationSucceeded = 6,
  kAuthenticationFailed = 7,
  kLockoutTimed = 8,
  kLockoutPermanent = 9,
  kInteractionDetected = 11,
  kSessionClosed = 16,
};

AIBinder_Class_onTransact gFingerprintTransact;
AIBinder_Class_onTransact gSessionTransact;
AIBinder_Class* gCallbackClass;

binder_status_t onFingerprintTransact(AIBinder* binder, transaction_code_t code, const AParcel* in,
                                      AParcel* out) {
  if (code != kGetSensorProps || !out)
    return gFingerprintTransact(binder, code, in, out);

  const int32_t begin = AParcel_getDataPosition(out);
  binder_status_t status = gFingerprintTransact(binder, code, in, out);

  if (status == STATUS_OK) {
    const int32_t end = AParcel_getDataPosition(out);
    if (!fixSensorProps(out, begin))
      LOGE("unexpected getSensorProps format, left as is");
    AParcel_setDataPosition(out, end);
  }

  return status;
}

binder_status_t onSessionTransact(AIBinder* binder, transaction_code_t code, const AParcel* in,
                                  AParcel* out) {
  if (code == kPointerDown || code == kPointerDownWithContext)
    turnHbmOn();

  binder_status_t status = gSessionTransact(binder, code, in, out);

  switch (code) {
    case kClose:
    case kPointerUp:
    case kPointerUpWithContext:
    case kPointerCancelWithContext:
      turnHbmOff();
      break;
  }

  return status;
}

bool endsCapture(transaction_code_t code) {
  switch (code) {
    case kError:
    case kEnrollmentProgress:
    case kAuthenticationSucceeded:
    case kAuthenticationFailed:
    case kLockoutTimed:
    case kLockoutPermanent:
    case kInteractionDetected:
    case kSessionClosed:
      return true;
    default:
      return false;
  }
}

void* findOriginal(const char* name) {
  void* library = dlopen("libbinder_ndk.so", RTLD_NOW);
  void* symbol = library ? dlsym(library, name) : nullptr;
  if (!symbol)
    LOGE("original %s not found", name);
  return symbol;
}

}  // namespace

#define EXPORT extern "C" __attribute__((visibility("default")))

EXPORT binder_status_t AIBinder_transact(AIBinder* binder, transaction_code_t code, AParcel** in,
                                         AParcel** out, binder_flags_t flags) {
  static decltype(&AIBinder_transact) original;
  if (!original) {
    original = reinterpret_cast<decltype(original)>(findOriginal("AIBinder_transact"));
    if (!original)
      return STATUS_UNEXPECTED_NULL;
  }

  // Read the class first: the binder may be freed during the call.
  const bool done =
      gCallbackClass && binder && endsCapture(code) && AIBinder_getClass(binder) == gCallbackClass;

  // Report first: the ioctl takes about 20 ms and would delay the unlock.
  binder_status_t status = original(binder, code, in, out, flags);
  if (done)
    turnHbmOff();

  return status;
}

// Called by static initializers, so nothing here can depend on constructors of this file.
EXPORT AIBinder_Class* AIBinder_Class_define(const char* descriptor,
                                             AIBinder_Class_onCreate onCreate,
                                             AIBinder_Class_onDestroy onDestroy,
                                             AIBinder_Class_onTransact onTransact) {
  static decltype(&AIBinder_Class_define) original;
  if (!original) {
    original = reinterpret_cast<decltype(original)>(findOriginal("AIBinder_Class_define"));
    if (!original)
      return nullptr;
  }

  if (!descriptor)
    return original(descriptor, onCreate, onDestroy, onTransact);

  if (onTransact && !gFingerprintTransact && !strcmp(descriptor, FINGERPRINT_AIDL "IFingerprint")) {
    gFingerprintTransact = onTransact;
    onTransact = onFingerprintTransact;
    LOGI("IFingerprint ok");
  } else if (onTransact && !gSessionTransact && !strcmp(descriptor, FINGERPRINT_AIDL "ISession")) {
    gSessionTransact = onTransact;
    onTransact = onSessionTransact;
    LOGI("ISession ok");
  }

  AIBinder_Class* clazz = original(descriptor, onCreate, onDestroy, onTransact);

  if (!strcmp(descriptor, FINGERPRINT_AIDL "ISessionCallback")) {
    gCallbackClass = clazz;
    LOGI("ISessionCallback ok");
  }

  return clazz;
}
