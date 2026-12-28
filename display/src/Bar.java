import android.content.om.FabricatedOverlay;
import android.os.IBinder;
import android.os.SystemClock;
import android.util.TypedValue;

// "cmd overlay fabricate" so aceita inteiros e cores; dimensao exige a API.
// Uso (root): app_process / Bar NOME dimen PX [NOME dimen PX ...]
public class Bar {
    public static void main(String[] a) throws Exception {
        Class<?> fb = Class.forName("android.content.om.FabricatedOverlay$Builder");
        Class<?> tb = Class.forName("android.content.om.OverlayManagerTransaction$Builder");
        Object t = tb.getConstructor().newInstance();
        for (int i = 0; i + 2 < a.length; i += 3) {
            FabricatedOverlay o = (FabricatedOverlay) fb.getMethod("build").invoke(
                    fb.getConstructor(String.class, String.class, String.class)
                            .newInstance("com.android.shell", a[i], "com.android.systemui"));
            o.setResourceValue("com.android.systemui:dimen/" + a[i + 1],
                    Float.parseFloat(a[i + 2]), TypedValue.COMPLEX_UNIT_PX, null);
            tb.getMethod("registerFabricatedOverlay", FabricatedOverlay.class).invoke(t, o);
            tb.getMethod("setEnabled", Class.forName("android.content.om.OverlayIdentifier"),
                    boolean.class, int.class).invoke(t, o.getIdentifier(), true, 0);
        }
        Object tx = tb.getMethod("build").invoke(t);
        // Iniciado antes do system_server: espera o servico para chegar antes do SystemUI
        Object b = null;
        for (int i = 0; i < 6000 && b == null; i++) {
            b = Class.forName("android.os.ServiceManager")
                    .getMethod("checkService", String.class).invoke(null, "overlay");
            if (b == null) Thread.sleep(20);
        }
        Object om = Class.forName("android.content.om.IOverlayManager$Stub")
                .getMethod("asInterface", IBinder.class).invoke(null, b);
        Class.forName("android.content.om.IOverlayManager")
                .getMethod("commit", tx.getClass()).invoke(om, tx);
        System.out.println(SystemClock.elapsedRealtime() / 10); // centesimos, como /proc/PID/stat
    }
}
