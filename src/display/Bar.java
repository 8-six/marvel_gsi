import android.content.om.FabricatedOverlay;
import android.os.IBinder;
import android.os.SystemClock;
import android.util.TypedValue;

/**
 * Applies SystemUI dimensions, which "cmd overlay fabricate" cannot do: it only takes integers and
 * colors.
 *
 * <p>Usage, as root: app_process / Bar NAME DIMEN PX [NAME DIMEN PX ...]
 *
 * <p>Prints the time since boot, in hundredths of a second, like /proc/PID/stat.
 */
public class Bar {

    private static final String SYSTEM_UI = "com.android.systemui";
    private static final int WAIT_STEP_MS = 20;
    private static final int WAIT_STEPS = 6000;

    public static void main(String[] args) throws Exception {
        Class<?> builderClass =
                Class.forName("android.content.om.OverlayManagerTransaction$Builder");
        Object builder = builderClass.getConstructor().newInstance();

        for (int i = 0; i + 2 < args.length; i += 3) {
            FabricatedOverlay overlay =
                    createOverlay(args[i], args[i + 1], Float.parseFloat(args[i + 2]));

            builderClass
                    .getMethod("registerFabricatedOverlay", FabricatedOverlay.class)
                    .invoke(builder, overlay);
            builderClass
                    .getMethod(
                            "setEnabled",
                            Class.forName("android.content.om.OverlayIdentifier"),
                            boolean.class,
                            int.class)
                    .invoke(builder, overlay.getIdentifier(), true, 0);
        }

        commit(builderClass.getMethod("build").invoke(builder));
        System.out.println(SystemClock.elapsedRealtime() / 10);
    }

    private static FabricatedOverlay createOverlay(String name, String dimen, float px)
            throws Exception {
        Class<?> builderClass = Class.forName("android.content.om.FabricatedOverlay$Builder");
        Object builder =
                builderClass
                        .getConstructor(String.class, String.class, String.class)
                        .newInstance("com.android.shell", name, SYSTEM_UI);

        FabricatedOverlay overlay =
                (FabricatedOverlay) builderClass.getMethod("build").invoke(builder);
        overlay.setResourceValue(
                SYSTEM_UI + ":dimen/" + dimen, px, TypedValue.COMPLEX_UNIT_PX, null);
        return overlay;
    }

    private static void commit(Object transaction) throws Exception {
        Object manager =
                Class.forName("android.content.om.IOverlayManager$Stub")
                        .getMethod("asInterface", IBinder.class)
                        .invoke(null, waitForOverlayService());

        Class.forName("android.content.om.IOverlayManager")
                .getMethod("commit", transaction.getClass())
                .invoke(manager, transaction);
    }

    /** This runs before system_server is up, to finish before SystemUI starts. */
    private static Object waitForOverlayService() throws Exception {
        Object service = null;

        for (int i = 0; i < WAIT_STEPS && service == null; i++) {
            service =
                    Class.forName("android.os.ServiceManager")
                            .getMethod("checkService", String.class)
                            .invoke(null, "overlay");
            if (service == null) Thread.sleep(WAIT_STEP_MS);
        }

        return service;
    }
}
