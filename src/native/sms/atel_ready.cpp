// Tells qcril (AIDL) that the phone app is ready, so it stops holding incoming SMS.
//
// Protocol from cawilliamson/treble_restlessos, patch 0053 (#255), rewritten for the NDK.
// AServiceManager_checkService is not part of the NDK, so libbinder_ndk is loaded with dlopen.

#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <android/binder_status.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include <algorithm>
#include <condition_variable>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace {

constexpr char kInterface[] = "vendor.qti.hardware.radio.qcrilhook.IQtiOemHook";
constexpr transaction_code_t kOemHookRawRequest = 2;
constexpr int32_t kSetAtelUiStatus = 0x8001a;
constexpr uid_t kRadioUid = 1001;

// About 10 minutes in total: the second SIM slot may not exist.
constexpr int kMaxAttempts = 24;
constexpr int kMaxWaitSeconds = 30;

#define BINDER_FUNCTIONS(X)      \
  X(AIBinder_Class_define)       \
  X(AIBinder_DeathRecipient_new) \
  X(AIBinder_associateClass)     \
  X(AIBinder_decStrong)          \
  X(AIBinder_linkToDeath)        \
  X(AIBinder_prepareTransaction) \
  X(AIBinder_transact)           \
  X(AParcel_delete)              \
  X(AParcel_writeByteArray)      \
  X(AParcel_writeInt32)

#define DECLARE(name) decltype(&::name) p_##name;
BINDER_FUNCTIONS(DECLARE)
#undef DECLARE

AIBinder* (*p_checkService)(const char*);
bool (*p_setMaxThreads)(uint32_t);
void (*p_startThreadPool)();

AIBinder_Class* gClass;

template <typename T>
bool find(void* library, const char* name, T* function) {
  *function = reinterpret_cast<T>(dlsym(library, name));
  if (!*function)
    fprintf(stderr, "%s not found\n", name);
  return *function != nullptr;
}

bool loadBinder() {
  void* library = dlopen("libbinder_ndk.so", RTLD_NOW);
  if (!library) {
    fprintf(stderr, "dlopen: %s\n", dlerror());
    return false;
  }

  bool ok = true;

#define LOAD(name) ok &= find(library, #name, &p_##name);
  BINDER_FUNCTIONS(LOAD)
#undef LOAD

  ok &= find(library, "AServiceManager_checkService", &p_checkService);
  ok &= find(library, "ABinderProcess_setThreadPoolMaxThreadCount", &p_setMaxThreads);
  ok &= find(library, "ABinderProcess_startThreadPool", &p_startThreadPool);
  return ok;
}

struct Death {
  std::mutex mutex;
  std::condition_variable changed;
  bool dead = false;

  void wait() {
    std::unique_lock<std::mutex> lock(mutex);
    changed.wait(lock, [this] {
      return dead;
    });
  }
};

void onDied(void* cookie) {
  auto* death = static_cast<Death*>(cookie);
  {
    std::lock_guard<std::mutex> lock(death->mutex);
    death->dead = true;
  }
  death->changed.notify_all();
}

binder_status_t sendReady(AIBinder* hook) {
  // "QOEMHOOK", request id, payload length and the payload: 1 means ready.
  const int32_t id = kSetAtelUiStatus;
  const int32_t length = 1;
  int8_t request[17];
  memcpy(request, "QOEMHOOK", 8);
  memcpy(request + 8, &id, 4);
  memcpy(request + 12, &length, 4);
  request[16] = 1;

  AParcel* in = nullptr;
  AParcel* out = nullptr;

  binder_status_t status = p_AIBinder_prepareTransaction(hook, &in);
  if (status == STATUS_OK)
    status = p_AParcel_writeInt32(in, 1);
  if (status == STATUS_OK)
    status = p_AParcel_writeByteArray(in, request, sizeof(request));
  if (status == STATUS_OK) {
    status = p_AIBinder_transact(hook, kOemHookRawRequest, &in, &out, FLAG_ONEWAY);
  }

  if (in)
    p_AParcel_delete(in);
  if (out)
    p_AParcel_delete(out);
  return status;
}

AIBinder* waitForHook(const std::string& instance) {
  const std::string name = std::string(kInterface) + "/" + instance;
  int seconds = 1;

  for (int attempt = 0; attempt <= kMaxAttempts; attempt++) {
    AIBinder* hook = p_checkService(name.c_str());
    if (hook)
      return hook;

    sleep(seconds);
    seconds = std::min(seconds * 2, kMaxWaitSeconds);
  }

  return nullptr;
}

void watch(std::string instance) {
  for (;;) {
    AIBinder* hook = waitForHook(instance);
    if (!hook) {
      printf("%s: not found, giving up\n", instance.c_str());
      break;
    }

    if (!p_AIBinder_associateClass(hook, gClass)) {
      printf("%s: unexpected interface, giving up\n", instance.c_str());
      p_AIBinder_decStrong(hook);
      break;
    }

    // Never freed: the notification may arrive late.
    auto* death = new Death;
    auto* recipient = p_AIBinder_DeathRecipient_new(onDied);
    const bool linked = p_AIBinder_linkToDeath(hook, recipient, death) == STATUS_OK;

    // qcril may ignore a request that arrives right after it registers, so send it twice.
    const binder_status_t first = sendReady(hook);
    sleep(5);
    const binder_status_t second = sendReady(hook);

    printf("%s: sent (%d, %d)%s\n", instance.c_str(), first, second,
           linked ? "" : ", no death notification");
    fflush(stdout);

    if (linked) {
      death->wait();
    } else {
      sleep(60);
    }

    p_AIBinder_decStrong(hook);
    sleep(2);
  }

  fflush(stdout);
}

}  // namespace

int main(int argc, char** argv) {
  if (!loadBinder())
    return 2;

  gClass = p_AIBinder_Class_define(
      kInterface,
      [](void*) -> void* {
        return nullptr;
      },
      [](void*) {},
      [](AIBinder*, transaction_code_t, const AParcel*, AParcel*) -> binder_status_t {
        return STATUS_UNKNOWN_TRANSACTION;
      });

  // Same user as the original helper.
  if (getuid() == 0 && (setgid(kRadioUid) || setuid(kRadioUid))) {
    perror("setuid radio");
    return 3;
  }

  p_setMaxThreads(1);
  p_startThreadPool();

  std::vector<std::thread> threads;
  for (int i = 1; i < argc; i++)
    threads.emplace_back(watch, std::string(argv[i]));
  for (auto& thread : threads)
    thread.join();
}
