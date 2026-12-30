// Runs a script for each gesture that the Motorola sensors report.
//
// Android ignores these sensors: they have types of Motorola, and all but "ftm" are of the
// special-trigger type, which SystemUI does not accept.
//
// Usage: motogestures <script> <gesture>...    The script receives the gesture and the value.

#include <android/looper.h>
#include <android/sensor.h>
#include <fcntl.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define WAKE_LOCK "marvel_gestures"

extern char **environ;

static const struct {
  const char *name;
  const char *type;
} GESTURES[] = {
    {"chop", "com.motorola.sensor.chopchop"}, {"lift", "com.motorola.sensor.ltv"},
    {"flip", "com.motorola.sensor.ftm"},      {"silence", "com.motorola.sensor.lts"},
    {"back-tap", "com.motorola.sensor.tap"},
};

enum {
  GESTURE_COUNT = sizeof GESTURES / sizeof *GESTURES,
};

static const ASensor *enabled[GESTURE_COUNT];

static int find_gesture(const char *name) {
  for (int i = 0; i < GESTURE_COUNT; i++) {
    if (!strcmp(GESTURES[i].name, name))
      return i;
  }

  return -1;
}

static const ASensor *find_sensor(ASensorManager *manager, const char *type) {
  ASensorList sensors;
  int count = manager ? ASensorManager_getSensorList(manager, &sensors) : 0;

  for (int i = 0; i < count; i++) {
    if (!strcmp(ASensor_getStringType(sensors[i]), type))
      return sensors[i];
  }

  return NULL;
}

static void write_power(const char *file) {
  int fd = open(file, O_WRONLY | O_CLOEXEC);
  if (fd < 0)
    return;

  if (write(fd, WAKE_LOCK, strlen(WAKE_LOCK)) < 0)
    perror(file);
  close(fd);
}

// The phone could sleep again before the script ends.
static void run_script(const char *script, const char *gesture, int value) {
  char number[16];
  snprintf(number, sizeof number, "%d", value);
  char *arguments[] = {"sh", (char *)script, (char *)gesture, number, NULL};

  write_power("/sys/power/wake_lock");

  pid_t pid;
  if (posix_spawn(&pid, "/system/bin/sh", NULL, NULL, arguments, environ) == 0)
    waitpid(pid, NULL, 0);
  else
    printf("could not run the script\n");

  write_power("/sys/power/wake_unlock");
}

static bool read_events(ASensorEventQueue *queue, const char *script) {
  ASensorEvent event;
  ssize_t count;

  while ((count = ASensorEventQueue_getEvents(queue, &event, 1)) > 0) {
    for (int i = 0; i < GESTURE_COUNT; i++) {
      if (!enabled[i] || ASensor_getType(enabled[i]) != event.type)
        continue;

      struct timespec now;
      clock_gettime(CLOCK_BOOTTIME, &now);
      printf("[%ld] %s=%g,%g,%g\n", (long)now.tv_sec, GESTURES[i].name, event.data[0],
             event.data[1], event.data[2]);
      fflush(stdout);

      run_script(script, GESTURES[i].name, (int)event.data[0]);
    }
  }

  return count >= 0;
}

int main(int argc, char **argv) {
  if (argc < 3) {
    printf("usage: motogestures <script> <gesture>...\n");
    return 1;
  }

  ASensorManager *manager = ASensorManager_getInstanceForPackage("");
  ALooper *looper = ALooper_prepare(ALOOPER_PREPARE_ALLOW_NON_CALLBACKS);
  ASensorEventQueue *queue =
      manager ? ASensorManager_createEventQueue(manager, looper, 1, NULL, NULL) : NULL;
  if (!queue) {
    printf("the sensor service does not answer\n");
    return 2;
  }

  int listening = 0;
  for (int i = 2; i < argc; i++) {
    int gesture = find_gesture(argv[i]);
    const ASensor *sensor = gesture < 0 ? NULL : find_sensor(manager, GESTURES[gesture].type);

    if (!sensor || ASensorEventQueue_enableSensor(queue, sensor) < 0) {
      printf("%s: sensor not available\n", argv[i]);
      continue;
    }

    enabled[gesture] = sensor;
    listening++;
  }

  if (listening == 0)
    return 3;

  printf("listening to %d sensors\n", listening);
  fflush(stdout);

  for (;;) {
    int events = 0;
    int id = ALooper_pollOnce(-1, NULL, &events, NULL);

    if (id == ALOOPER_POLL_ERROR || (events & (ALOOPER_EVENT_HANGUP | ALOOPER_EVENT_ERROR)))
      return 4;
    if (!read_events(queue, argv[1]))
      return 5;
  }
}
