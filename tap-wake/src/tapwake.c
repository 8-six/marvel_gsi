// Acorda a tela com os gestos que o painel goodix informa quando ela esta apagada, e apaga com
// toque duplo em area vazia da tela de bloqueio.
// O sensor "dt-gesture" da Motorola e do tipo special-trigger; o SystemUI do AOSP so aceita
// one-shot no Doze, por isso o toque duplo nao funciona na GSI. O evdev correspondente fica
// reservado (EVIOCGRAB) pelo HAL de sensores, entao a leitura e feita pelo SensorService.
#include <android/looper.h>
#include <android/sensor.h>
#include <fcntl.h>
#include <linux/uinput.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <time.h>
#include <unistd.h>

#define TIPO "com.motorola.sensor.double_tap"
enum { DEDO_NA_DIGITAL = 2, TOQUE_DUPLO = 4 };
enum { ID_SENSOR = 1, ID_PAINEL = 2 };
// Em pixels, na tela de 1272x2772. Abaixo de Y_DIGITAL ficam o icone da digital e os atalhos.
enum { ESCALA = 16, Y_DIGITAL = 2350, FOLGA = 100 };
enum { TOQUE_MAX_MS = 250, INTERVALO_MAX_MS = 300 };
#define SYSUI "dumpsys activity service com.android.systemui/.SystemUIService "

static void emit(int fd, int t, int c, int v) {
  struct input_event e = {.type = t, .code = c, .value = v};
  if (write(fd, &e, sizeof e) < 0) perror("write");
}
static int make_uinput(void) {
  int u = open("/dev/uinput", O_WRONLY | O_CLOEXEC);
  if (u < 0) return -1;
  struct uinput_setup s = {.id = {.bustype = BUS_VIRTUAL}, .name = "tapwake"};
  if (ioctl(u, UI_SET_EVBIT, EV_KEY) || ioctl(u, UI_SET_KEYBIT, KEY_WAKEUP) ||
      ioctl(u, UI_SET_KEYBIT, KEY_SLEEP) ||
      ioctl(u, UI_DEV_SETUP, &s) || ioctl(u, UI_DEV_CREATE)) return -1;
  return u;
}
static void tecla(int u, int k) {
  emit(u, EV_KEY, k, 1); emit(u, EV_SYN, SYN_REPORT, 0);
  emit(u, EV_KEY, k, 0); emit(u, EV_SYN, SYN_REPORT, 0);
}
static int abrir_painel(void) {
  char p[32], nome[64];
  for (int i = 0; i < 32; i++) {
    snprintf(p, sizeof p, "/dev/input/event%d", i);
    int fd = open(p, O_RDONLY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) continue;
    if (ioctl(fd, EVIOCGNAME(sizeof nome), nome) > 0 && !strcmp(nome, "goodix_ts")) {
      // So BTN_TOUCH: sem o filtro, cada movimento do dedo acordaria este processo.
      // O kernel exige mascaras com tamanho multiplo de 8 bytes.
      unsigned char tipos[8] = {1 << EV_SYN | 1 << EV_KEY}, teclas[KEY_MAX / 8 + 1] = {0};
      teclas[BTN_TOUCH / 8] = 1 << BTN_TOUCH % 8;
      struct input_mask t = {EV_SYN, sizeof tipos, (uintptr_t)tipos};
      struct input_mask k = {EV_KEY, sizeof teclas, (uintptr_t)teclas};
      int relogio = CLOCK_MONOTONIC;
      if (!ioctl(fd, EVIOCSMASK, &t) && !ioctl(fd, EVIOCSMASK, &k) && !ioctl(fd, EVIOCSCLOCKID, &relogio)) return fd;
      perror("painel");
    }
    close(fd);
  }
  return -1;
}
static int eixo(int fd, int codigo, int slot) {
  struct { unsigned codigo; int v[16]; } m = {.codigo = codigo};
  return ioctl(fd, EVIOCGMTSLOTS(sizeof m), &m) < 0 ? -1 : m.v[slot];
}
static int slot_ativo(int fd) {
  for (int i = 0; i < 10; i++) if (eixo(fd, ABS_MT_TRACKING_ID, i) >= 0) return i;
  return 0;
}
static char *saida(const char *cmd) {
  static char b[256 * 1024];
  FILE *f = popen(cmd, "r");
  size_t n = f ? fread(b, 1, sizeof b - 1, f) : 0;
  if (f) pclose(f);
  b[n] = 0;
  return b;
}
// Com a tela desbloqueada, toques duplos sao comuns: consulta o bloqueio no maximo a cada 3 s.
enum { PAUSA_DESBLOQUEADO_MS = 3000 };
static long desbloqueado_ate;
// Qualquer duvida conta como "nao": apagar no meio do PIN e pior do que ignorar o gesto.
static int area_vazia_do_bloqueio(int y, long ms) {
  if (y >= Y_DIGITAL || ms < desbloqueado_ate) return 0;
  char *s = saida("dumpsys window policy");
  if (!strstr(s, " showing=true")) { desbloqueado_ate = ms + PAUSA_DESBLOQUEADO_MS; return 0; }
  if (!strstr(s, " occluded=false")) return 0;
  // O SystemUI desliga USER_ACTIVITY so no bloqueio com o painel fechado, e poe SECURE no PIN.
  s = saida("dumpsys window NotificationShade");
  if (!strstr(s, "if=INPUT_FEATURE_DISABLE_USER_ACTIVITY userActivityTimeout=") || strstr(s, " SECURE ")) return 0;
  s = saida(SYSUI "NotificationStackScrollLayout");
  char *t = strstr(s, " topPadding="), *f = strstr(s, " contentHeight=");
  if (!t || !f) return 0;
  return y < atoi(t + 12) || y > atoi(f + 15);
}
static void ler_painel(int fd, int u) {
  static struct { int x, y, slot; long ms; } ini, ant;
  struct input_event e;
  while (read(fd, &e, sizeof e) == sizeof e) {
    if (e.type != EV_KEY || e.code != BTN_TOUCH) continue;
    long ms = e.time.tv_sec * 1000L + e.time.tv_usec / 1000;
    if (e.value) {
      ini.slot = slot_ativo(fd); ini.ms = ms;
      ini.x = eixo(fd, ABS_MT_POSITION_X, ini.slot) / ESCALA;
      ini.y = eixo(fd, ABS_MT_POSITION_Y, ini.slot) / ESCALA;
      continue;
    }
    int x = eixo(fd, ABS_MT_POSITION_X, ini.slot) / ESCALA, y = eixo(fd, ABS_MT_POSITION_Y, ini.slot) / ESCALA;
    if (ms - ini.ms > TOQUE_MAX_MS || abs(x - ini.x) > FOLGA || abs(y - ini.y) > FOLGA) { ant.ms = 0; continue; }
    if (ant.ms && ini.ms - ant.ms <= INTERVALO_MAX_MS && abs(x - ant.x) <= FOLGA && abs(y - ant.y) <= FOLGA) {
      ant.ms = 0;
      if (area_vazia_do_bloqueio(y, ms)) tecla(u, KEY_SLEEP);
    } else { ant.x = x; ant.y = y; ant.ms = ms; }
  }
}
int main(void) {
  ASensorManager *m = ASensorManager_getInstanceForPackage("");
  ASensorList l;
  const ASensor *s = 0;
  int n = m ? ASensorManager_getSensorList(m, &l) : 0;
  for (int i = 0; i < n; i++) if (!strcmp(ASensor_getStringType(l[i]), TIPO)) s = l[i];
  if (!s) { printf("sensor nao encontrado (%d sensores)\n", n); return 2; }
  int u = make_uinput();
  if (u < 0) { perror("uinput"); return 3; }
  ALooper *lp = ALooper_prepare(ALOOPER_PREPARE_ALLOW_NON_CALLBACKS);
  ASensorEventQueue *q = ASensorManager_createEventQueue(m, lp, ID_SENSOR, 0, 0);
  int r = q ? ASensorEventQueue_enableSensor(q, s) : -1;
  if (r < 0) { printf("falha ao registrar: %d\n", r); return 4; }
  int painel = abrir_painel();
  if (painel < 0 || ALooper_addFd(lp, painel, ID_PAINEL, ALOOPER_EVENT_INPUT, 0, 0) != 1) printf("sem toque duplo para apagar\n");
  printf("escutando\n"); fflush(stdout);
  for (;;) {
    int ev = 0, id = ALooper_pollOnce(-1, 0, &ev, 0);
    if (id == ALOOPER_POLL_ERROR || (ev & (ALOOPER_EVENT_HANGUP | ALOOPER_EVENT_ERROR))) return 5;
    if (id == ID_PAINEL) { ler_painel(painel, u); continue; }
    ASensorEvent e; ssize_t k;
    while ((k = ASensorEventQueue_getEvents(q, &e, 1)) > 0) {
      int g = (int)e.data[0];
      struct timespec t; clock_gettime(CLOCK_BOOTTIME, &t);
      printf("[%ld] gesto=%d\n", (long)t.tv_sec, g); fflush(stdout);
      if (g != DEDO_NA_DIGITAL && g != TOQUE_DUPLO) continue;
      tecla(u, KEY_WAKEUP);
    }
    if (k < 0) return 6;
  }
}
