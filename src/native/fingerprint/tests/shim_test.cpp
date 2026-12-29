#include <unistd.h>

#include <cassert>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

struct AParcel {
  std::vector<int32_t> data;
  int pos = 0;
};

typedef int (*OnTransact)(void*, uint32_t, const AParcel*, AParcel*);

extern "C" {
void* AIBinder_Class_define(const char*, void*, void*, OnTransact);
int AIBinder_transact(void*, uint32_t, AParcel**, AParcel**, uint32_t);
int AParcel_writeInt32(AParcel*, int32_t);
int mock_call(void*, uint32_t, AParcel*);

int __android_log_print(int, const char*, const char* format, ...) {
  va_list args;
  va_start(args, format);
  printf("   log: ");
  vprintf(format, args);
  puts("");
  va_end(args);
  return 0;
}
}

// What happened, in order: "+" HBM on, "-" HBM off, "[12]" transaction 12 reached the HAL.
static std::string events;
static int failuresToTurnOff = 0;

extern "C" int open(const char* path, int, ...) {
  return strstr(path, "card0") ? 77 : -1;
}

#ifdef __BIONIC__
extern "C" int ioctl(int fd, int request, ...) {
#else
extern "C" int ioctl(int fd, unsigned long request, ...) throw() {
#endif
  va_list args;
  va_start(args, request);
  uint32_t* param = va_arg(args, uint32_t*);
  va_end(args);

  assert(fd == 77 && (unsigned)request == 0xc008649f && param[0] == 0);

  if (param[1] == 0 && failuresToTurnOff > 0) {
    failuresToTurnOff--;
    return -1;
  }

  events += param[1] ? "+" : "-";
  return 0;
}

static std::vector<int32_t> reply;

static int fingerprintTransact(void*, uint32_t, const AParcel*, AParcel* out) {
  for (int value : reply)
    AParcel_writeInt32(out, value);
  return 0;
}

static int otherTransact(void*, uint32_t code, const AParcel*, AParcel*) {
  events += "[" + std::to_string(code) + "]";
  return 0;
}

static std::vector<int32_t> sensorProps(int displayTouches) {
  std::vector<int32_t> sensor;
  auto append = [&](std::vector<int32_t> values) {
    sensor.insert(sensor.end(), values.begin(), values.end());
  };

  append({1, 16, 9, 9, 9});                     // commonProps, 16 bytes
  append({3});                                  // sensorType
  append({1, 1, 28, 0, 636, 2504, 106, 0, 0});  // one location, 28 bytes
  append({0, 1, displayTouches, 0});            // navigation, detect, touches, illumination
  append({0});                                  // touchDetectionParameters is null

  std::vector<int32_t> props = {0, 1, 1, (int)(sensor.size() + 1) * 4};
  props.insert(props.end(), sensor.begin(), sensor.end());
  return props;
}

#define CHECK(condition)                                                                \
  do {                                                                                  \
    if (!(condition)) {                                                                 \
      printf("FAILED line %d: %s (events=%s)\n", __LINE__, #condition, events.c_str()); \
      _exit(1);                                                                         \
    }                                                                                   \
  } while (0)

static void* fingerprint;
static void* session;
static void* motorola;

struct FakeBinder {
  void* clazz;
};

static std::vector<int32_t> getSensorProps(std::vector<int32_t> halReply, int code = 1) {
  AParcel out;
  reply = halReply;
  mock_call(fingerprint, code, &out);
  CHECK(out.pos == (int)out.data.size());
  return out.data;
}

static void call(uint32_t code) {
  AParcel out;
  mock_call(session, code, &out);
}

static void testSensorProps() {
  CHECK(getSensorProps(sensorProps(1)) == sensorProps(0));
  CHECK(getSensorProps(sensorProps(0)) == sensorProps(0));

  // createSession is left alone.
  CHECK(getSensorProps(sensorProps(1), 2) == sensorProps(1));
}

static void testBrokenSensorProps() {
  for (size_t size = 0; size < sensorProps(1).size() - 3; size++) {
    std::vector<int32_t> truncated = sensorProps(1);
    truncated.resize(size);
    CHECK(getSensorProps(truncated) == truncated);
  }

  std::vector<int32_t> tooMany = sensorProps(1);
  tooMany[1] = 1 << 30;
  CHECK(getSensorProps(tooMany) == tooMany);

  std::vector<int32_t> exception = {-3, 0};
  CHECK(getSensorProps(exception) == exception);
}

static void testResults() {
  FakeBinder callback{AIBinder_Class_define(
      "android.hardware.biometrics.fingerprint.ISessionCallback", 0, 0, otherTransact)};
  FakeBinder other{motorola};

  // A result turns HBM off once, after the framework is told.
  for (int code : {4, 5, 6, 7, 8, 9, 11, 16}) {
    std::string expected = "+[18][" + std::to_string(code) + "]-";
    events = "";
    call(18);
    CHECK(AIBinder_transact(&callback, code, 0, 0, 1) == 0);
    CHECK(events == expected);
    call(19);
    CHECK(events == expected + "[19]");
  }

  // onAcquired and others do not.
  for (int code : {1, 2, 3, 10, 12, 15}) {
    events = "";
    call(18);
    AIBinder_transact(&callback, code, 0, 0, 1);
    CHECK(events == "+[18][" + std::to_string(code) + "]");
    call(19);
  }

  // Nor does another interface.
  events = "";
  call(18);
  AIBinder_transact(&other, 6, 0, 0, 1);
  CHECK(events == "+[18][6]");
  call(19);

  // During enrollment, each new touch turns it on again.
  events = "";
  call(18);
  AIBinder_transact(&callback, 5, 0, 0, 1);
  call(18);
  call(19);
  CHECK(events == "+[18][5]-+[18][19]-");
}

static void testTouches() {
  events = "";
  call(18);
  call(19);
  CHECK(events == "+[18][19]-");

  events = "";
  call(12);
  call(12);
  call(13);
  call(11);
  CHECK(events == "+[12][12][13]-[11]");

  AParcel out;
  events = "";
  call(15);
  mock_call(motorola, 12, &out);
  CHECK(events == "[15][12]");
}

static void testWatchdog() {
  events = "";
  call(18);
  usleep(500000);
  CHECK(events == "+[18]-");

  // It tries again when the panel refuses to turn HBM off.
  events = "";
  failuresToTurnOff = 1;
  call(18);
  call(19);
  usleep(500000);
  CHECK(events == "+[18][19]-");
}

int main() {
  fingerprint = AIBinder_Class_define("android.hardware.biometrics.fingerprint.IFingerprint", 0, 0,
                                      fingerprintTransact);
  session = AIBinder_Class_define("android.hardware.biometrics.fingerprint.ISession", 0, 0,
                                  otherTransact);
  motorola = AIBinder_Class_define("com.motorola.hardware.biometric.fingerprint.IMotoFingerPrint",
                                   0, 0, otherTransact);

  testSensorProps();
  testBrokenSensorProps();
  testResults();
  testTouches();
  testWatchdog();

  puts("ALL TESTS PASSED");
  fflush(stdout);
  _exit(0);
}
