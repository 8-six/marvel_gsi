// Wakes the screen on the gestures that the goodix panel reports while it is off, and turns it off
// on a double tap in an empty area of the lock screen.
//
// Motorola's "dt-gesture" sensor is of the special-trigger type, and the AOSP SystemUI only accepts
// one-shot sensors in Doze, so double tap does not work on a GSI. The sensor HAL holds the matching
// evdev node (EVIOCGRAB), so the gestures are read from SensorService.

#include <android/looper.h>
#include <android/sensor.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

// This sensor only reports 0 or 5.
#define FAR_CM 5

#define SENSOR_TYPE "com.motorola.sensor.double_tap"
#define PANEL_NAME "goodix_ts"

// Keeps the phone awake while the proximity sensor answers. The kernel releases it after 1 s.
#define WAKE_LOCK_PATH "/sys/power/wake_lock"
#define WAKE_LOCK "marvel_tapwake 1000000000"

enum {
  GESTURE_FINGER_ON_SENSOR = 2,
  GESTURE_DOUBLE_TAP = 4,
};

enum {
  LOOPER_SENSOR = 1,
  LOOPER_PANEL = 2,
  LOOPER_PROXIMITY = 3,
};

// In pixels, on the 1272x2772 screen. The fingerprint icon and the shortcuts are below
// FINGERPRINT_Y.
enum {
  PANEL_SCALE = 16,
  FINGERPRINT_Y = 2350,
  MAX_MOVE = 100,
};

enum {
  TAP_MAX_MS = 250,
  DOUBLE_TAP_MAX_MS = 300,
  // Double taps are common while unlocked, and dumpsys is slow.
  UNLOCKED_PAUSE_MS = 3000,
  // The sensor answers in about 10 ms. The rest is for a second, corrected value.
  PROXIMITY_WAIT_MS = 80,
  PROXIMITY_STEP_MS = 5,
};

enum {
  MAX_INPUT_DEVICES = 32,
  MAX_SLOTS = 10,
};

struct proximity {
  const ASensor *sensor;
  ASensorEventQueue *queue;
};

struct tap {
  int x, y, slot;
  long ms;
};

static long now_ms(void) {
  struct timespec now;
  clock_gettime(CLOCK_BOOTTIME, &now);
  return now.tv_sec * 1000L + now.tv_nsec / 1000000;
}

static int create_keyboard(void) {
  int fd = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
  if (fd < 0)
    return -1;

  struct uinput_setup setup = {.id = {.bustype = BUS_VIRTUAL}, .name = "tapwake"};
  if (ioctl(fd, UI_SET_EVBIT, EV_KEY) || ioctl(fd, UI_SET_KEYBIT, KEY_WAKEUP) ||
      ioctl(fd, UI_SET_KEYBIT, KEY_SLEEP) || ioctl(fd, UI_DEV_SETUP, &setup) ||
      ioctl(fd, UI_DEV_CREATE)) {
    return -1;
  }

  return fd;
}

static void send_event(int fd, int type, int code, int value) {
  struct input_event event = {.type = type, .code = code, .value = value};
  if (write(fd, &event, sizeof event) < 0)
    perror("write");
}

static void press_key(int fd, int key) {
  send_event(fd, EV_KEY, key, 1);
  send_event(fd, EV_SYN, SYN_REPORT, 0);
  send_event(fd, EV_KEY, key, 0);
  send_event(fd, EV_SYN, SYN_REPORT, 0);
}

// Lets only BTN_TOUCH through. Without this filter, every finger movement would wake this process.
static bool filter_panel_events(int fd) {
  // The kernel requires masks with a size multiple of 8 bytes.
  unsigned char types[8] = {1 << EV_SYN | 1 << EV_KEY};
  unsigned char keys[KEY_MAX / 8 + 1] = {0};
  keys[BTN_TOUCH / 8] = 1 << BTN_TOUCH % 8;

  struct input_mask type_mask = {EV_SYN, sizeof types, (uintptr_t)types};
  struct input_mask key_mask = {EV_KEY, sizeof keys, (uintptr_t)keys};
  int clock = CLOCK_MONOTONIC;

  return !ioctl(fd, EVIOCSMASK, &type_mask) && !ioctl(fd, EVIOCSMASK, &key_mask) &&
         !ioctl(fd, EVIOCSCLOCKID, &clock);
}

static int open_panel(void) {
  char path[32];
  char name[64];

  for (int i = 0; i < MAX_INPUT_DEVICES; i++) {
    snprintf(path, sizeof path, "/dev/input/event%d", i);

    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0)
      continue;

    if (ioctl(fd, EVIOCGNAME(sizeof name), name) > 0 && !strcmp(name, PANEL_NAME)) {
      if (filter_panel_events(fd))
        return fd;
      perror("panel");
    }

    close(fd);
  }

  return -1;
}

static int read_axis(int fd, int code, int slot) {
  struct {
    unsigned code;
    int values[16];
  } request = {.code = code};

  return ioctl(fd, EVIOCGMTSLOTS(sizeof request), &request) < 0 ? -1 : request.values[slot];
}

static int active_slot(int fd) {
  for (int i = 0; i < MAX_SLOTS; i++) {
    if (read_axis(fd, ABS_MT_TRACKING_ID, i) >= 0)
      return i;
  }

  return 0;
}

static struct tap read_position(int fd, int slot, long ms) {
  return (struct tap){
      .x = read_axis(fd, ABS_MT_POSITION_X, slot) / PANEL_SCALE,
      .y = read_axis(fd, ABS_MT_POSITION_Y, slot) / PANEL_SCALE,
      .slot = slot,
      .ms = ms,
  };
}

static bool is_near(struct tap a, struct tap b) {
  return abs(a.x - b.x) <= MAX_MOVE && abs(a.y - b.y) <= MAX_MOVE;
}

static char *run(const char *command) {
  static char output[256 * 1024];

  FILE *pipe = popen(command, "r");
  size_t size = pipe ? fread(output, 1, sizeof output - 1, pipe) : 0;
  if (pipe)
    pclose(pipe);

  output[size] = 0;
  return output;
}

// Any doubt counts as "no": turning the screen off while typing the PIN is worse than ignoring the
// gesture.
static bool is_empty_lock_screen_area(int y, long ms) {
  static long unlocked_until;

  if (y >= FINGERPRINT_Y || ms < unlocked_until)
    return false;

  char *policy = run("dumpsys window policy");
  if (!strstr(policy, " showing=true")) {
    unlocked_until = ms + UNLOCKED_PAUSE_MS;
    return false;
  }
  if (!strstr(policy, " occluded=false"))
    return false;

  // SystemUI only disables USER_ACTIVITY on the lock screen with the shade closed, and sets SECURE
  // on the PIN screen.
  char *shade = run("dumpsys window NotificationShade");
  if (!strstr(shade, "if=INPUT_FEATURE_DISABLE_USER_ACTIVITY userActivityTimeout="))
    return false;
  if (strstr(shade, " SECURE "))
    return false;

  char *stack =
      run("dumpsys activity service com.android.systemui/.SystemUIService "
          "NotificationStackScrollLayout");
  char *top = strstr(stack, " topPadding=");
  char *bottom = strstr(stack, " contentHeight=");
  if (!top || !bottom)
    return false;

  return y < atoi(top + strlen(" topPadding=")) || y > atoi(bottom + strlen(" contentHeight="));
}

static void read_panel(int fd, int keyboard) {
  static struct tap down;
  static struct tap previous;
  struct input_event event;

  while (read(fd, &event, sizeof event) == sizeof event) {
    if (event.type != EV_KEY || event.code != BTN_TOUCH)
      continue;

    long ms = event.time.tv_sec * 1000L + event.time.tv_usec / 1000;

    if (event.value) {
      down = read_position(fd, active_slot(fd), ms);
      continue;
    }

    struct tap up = read_position(fd, down.slot, ms);

    if (ms - down.ms > TAP_MAX_MS || !is_near(up, down)) {
      previous.ms = 0;
      continue;
    }

    bool is_double =
        previous.ms && down.ms - previous.ms <= DOUBLE_TAP_MAX_MS && is_near(up, previous);
    if (!is_double) {
      previous = up;
      continue;
    }

    previous.ms = 0;
    if (is_empty_lock_screen_area(up.y, ms))
      press_key(keyboard, KEY_SLEEP);
  }
}

static const ASensor *find_sensor(ASensorManager *manager) {
  ASensorList sensors;
  int count = manager ? ASensorManager_getSensorList(manager, &sensors) : 0;

  for (int i = 0; i < count; i++) {
    if (!strcmp(ASensor_getStringType(sensors[i]), SENSOR_TYPE))
      return sensors[i];
  }

  printf("gesture sensor not found (%d sensors)\n", count);
  return NULL;
}

static struct proximity open_proximity(ASensorManager *manager, ALooper *looper) {
  struct proximity proximity = {
      .sensor = ASensorManager_getDefaultSensorEx(manager, ASENSOR_TYPE_PROXIMITY, true),
  };

  if (proximity.sensor) {
    proximity.queue =
        ASensorManager_createEventQueue(manager, looper, LOOPER_PROXIMITY, NULL, NULL);
  }
  if (!proximity.queue)
    printf("proximity sensor not available: gestures also work in the pocket\n");

  return proximity;
}

static void hold_wake_lock(void) {
  int fd = open(WAKE_LOCK_PATH, O_WRONLY | O_CLOEXEC);
  if (fd < 0 || write(fd, WAKE_LOCK, strlen(WAKE_LOCK)) < 0)
    perror("wake lock");
  if (fd >= 0)
    close(fd);
}

// The sensor is on only during this check. Without an answer, the gesture counts.
static bool is_covered(struct proximity *proximity) {
  if (!proximity->queue)
    return false;

  ASensorEvent event;
  while (ASensorEventQueue_getEvents(proximity->queue, &event, 1) > 0)
    ;

  hold_wake_lock();
  if (ASensorEventQueue_enableSensor(proximity->queue, proximity->sensor) < 0)
    return false;

  bool covered = false;
  long end = now_ms() + PROXIMITY_WAIT_MS;

  while (!covered && now_ms() < end) {
    while (ASensorEventQueue_getEvents(proximity->queue, &event, 1) > 0) {
      if (event.type == ASENSOR_TYPE_PROXIMITY)
        covered = event.distance < FAR_CM;
    }
    usleep(PROXIMITY_STEP_MS * 1000);
  }

  ASensorEventQueue_disableSensor(proximity->queue, proximity->sensor);
  return covered;
}

static bool read_gestures(ASensorEventQueue *queue, int keyboard, bool finger_wake,
                          struct proximity *proximity) {
  ASensorEvent event;
  ssize_t count;

  while ((count = ASensorEventQueue_getEvents(queue, &event, 1)) > 0) {
    int gesture = (int)event.data[0];

    bool wakes =
        gesture == GESTURE_DOUBLE_TAP || (gesture == GESTURE_FINGER_ON_SENSOR && finger_wake);
    bool covered = wakes && is_covered(proximity);

    printf("[%ld] gesture=%d%s\n", now_ms() / 1000, gesture, covered ? ", ignored: covered" : "");
    fflush(stdout);

    if (wakes && !covered)
      press_key(keyboard, KEY_WAKEUP);
  }

  return count >= 0;
}

int main(int argc, char **argv) {
  bool finger_wake = true;
  bool sleep_on_double_tap = true;
  bool pocket_check = true;

  for (int i = 1; i < argc; i++) {
    if (!strcmp(argv[i], "--no-finger-wake"))
      finger_wake = false;
    if (!strcmp(argv[i], "--no-sleep"))
      sleep_on_double_tap = false;
    if (!strcmp(argv[i], "--no-pocket-check"))
      pocket_check = false;
  }

  ASensorManager *manager = ASensorManager_getInstanceForPackage("");
  const ASensor *sensor = find_sensor(manager);
  if (!sensor)
    return 2;

  int keyboard = create_keyboard();
  if (keyboard < 0) {
    perror("uinput");
    return 3;
  }

  ALooper *looper = ALooper_prepare(ALOOPER_PREPARE_ALLOW_NON_CALLBACKS);
  ASensorEventQueue *queue =
      ASensorManager_createEventQueue(manager, looper, LOOPER_SENSOR, NULL, NULL);
  int result = queue ? ASensorEventQueue_enableSensor(queue, sensor) : -1;
  if (result < 0) {
    printf("could not enable the sensor: %d\n", result);
    return 4;
  }

  struct proximity proximity = {0};
  if (pocket_check)
    proximity = open_proximity(manager, looper);

  int panel = -1;
  if (sleep_on_double_tap) {
    panel = open_panel();
    if (panel < 0 ||
        ALooper_addFd(looper, panel, LOOPER_PANEL, ALOOPER_EVENT_INPUT, NULL, NULL) != 1) {
      printf("touch panel not available: double tap will not turn the screen off\n");
    }
  }

  printf("listening\n");
  fflush(stdout);

  for (;;) {
    int events = 0;
    int id = ALooper_pollOnce(-1, NULL, &events, NULL);

    if (id == ALOOPER_POLL_ERROR || (events & (ALOOPER_EVENT_HANGUP | ALOOPER_EVENT_ERROR))) {
      return 5;
    }

    if (id == LOOPER_PANEL) {
      read_panel(panel, keyboard);
    } else if (id == LOOPER_PROXIMITY) {
      ASensorEvent late;
      while (ASensorEventQueue_getEvents(proximity.queue, &late, 1) > 0)
        ;
    } else if (!read_gestures(queue, keyboard, finger_wake, &proximity)) {
      return 6;
    }
  }
}
