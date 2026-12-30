// Runs the panel at the high rate while a finger is on the screen, and at the low rate when the
// screen has no touch for a while.
//
// Usage, as root: touchrate LOW HIGH HOLD_MS. LOW and HIGH are mode ids of SurfaceFlinger.

#include <android/binder_ibinder.h>
#include <android/binder_parcel.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <poll.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <unistd.h>

#define PANEL_NAME "goodix_ts"

enum {
  MAX_INPUT_DEVICES = 32,
  // The debug code that the "Force FPS" option of the Treble app also uses.
  FORCE_DISPLAY_MODE = 1035,
};

static void *on_create(void *args) {
  return NULL;
}

static void on_destroy(void *data) {}

static binder_status_t on_transact(AIBinder *binder, transaction_code_t code, const AParcel *in,
                                   AParcel *out) {
  return STATUS_UNKNOWN_TRANSACTION;
}

// AServiceManager_checkService is not part of the NDK.
static AIBinder *find_surface_flinger(void) {
  void *library = dlopen("libbinder_ndk.so", RTLD_NOW);
  AIBinder *(*check_service)(const char *) =
      library ? (AIBinder * (*)(const char *)) dlsym(library, "AServiceManager_checkService")
              : NULL;
  AIBinder *binder = check_service ? check_service("SurfaceFlinger") : NULL;
  AIBinder_Class *class =
      AIBinder_Class_define("android.ui.ISurfaceComposer", on_create, on_destroy, on_transact);

  return binder && AIBinder_associateClass(binder, class) ? binder : NULL;
}

static bool set_mode(AIBinder *surface_flinger, int mode) {
  AParcel *in = NULL;
  AParcel *out = NULL;

  binder_status_t status = AIBinder_prepareTransaction(surface_flinger, &in);
  if (status == STATUS_OK)
    status = AParcel_writeInt32(in, mode);
  if (status == STATUS_OK)
    status = AIBinder_transact(surface_flinger, FORCE_DISPLAY_MODE, &in, &out, 0);

  AParcel_delete(in);
  AParcel_delete(out);

  if (status != STATUS_OK)
    printf("SurfaceFlinger refused mode %d: %d\n", mode, status);
  return status == STATUS_OK;
}

// Lets only BTN_TOUCH through. Without this filter, every finger movement would wake this process.
static bool filter_events(int fd) {
  // The kernel requires masks with a size multiple of 8 bytes.
  unsigned char types[8] = {1 << EV_SYN | 1 << EV_KEY};
  unsigned char keys[KEY_MAX / 8 + 1] = {0};
  keys[BTN_TOUCH / 8] = 1 << BTN_TOUCH % 8;

  struct input_mask type_mask = {EV_SYN, sizeof types, (uintptr_t)types};
  struct input_mask key_mask = {EV_KEY, sizeof keys, (uintptr_t)keys};

  return !ioctl(fd, EVIOCSMASK, &type_mask) && !ioctl(fd, EVIOCSMASK, &key_mask);
}

static int open_panel(void) {
  char path[32];
  char name[64];

  for (int i = 0; i < MAX_INPUT_DEVICES; i++) {
    snprintf(path, sizeof path, "/dev/input/event%d", i);

    int fd = open(path, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0)
      continue;
    if (ioctl(fd, EVIOCGNAME(sizeof name), name) > 0 && !strcmp(name, PANEL_NAME) &&
        filter_events(fd)) {
      return fd;
    }
    close(fd);
  }

  return -1;
}

int main(int argc, char **argv) {
  if (argc != 4)
    return 1;

  int low = atoi(argv[1]);
  int high = atoi(argv[2]);
  int hold_ms = atoi(argv[3]);

  AIBinder *surface_flinger = find_surface_flinger();
  if (!surface_flinger) {
    printf("SurfaceFlinger not available\n");
    return 2;
  }

  struct pollfd panel = {.fd = open_panel(), .events = POLLIN};
  if (panel.fd < 0) {
    printf("touch panel not available\n");
    return 3;
  }

  if (!set_mode(surface_flinger, low))
    return 4;
  printf("listening\n");
  fflush(stdout);

  bool is_high = false;
  bool is_touched = false;

  for (;;) {
    int mode = -1;
    int ready = poll(&panel, 1, is_high && !is_touched ? hold_ms : -1);
    if (ready < 0 && errno != EINTR)
      return 5;
    if (panel.revents & (POLLERR | POLLHUP | POLLNVAL))
      return 6;

    struct input_event event;
    while (ready > 0 && read(panel.fd, &event, sizeof event) == sizeof event) {
      if (event.type == EV_KEY && event.code == BTN_TOUCH)
        is_touched = event.value;
      if (is_touched && !is_high)
        mode = high;
    }

    if (ready == 0)
      mode = low;
    if (mode < 0)
      continue;

    // SurfaceFlinger can restart. The caller then starts this program again.
    if (!set_mode(surface_flinger, mode))
      return 4;
    is_high = mode == high;
  }
}
