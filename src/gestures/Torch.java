import android.content.Context;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraManager;
import android.os.Handler;
import android.os.Looper;
import android.system.Os;

/**
 * Turns the flashlight on, or off if it is already on.
 *
 * <p>Usage, as root: app_process / Torch
 *
 * <p>Android turns the light off when the process that turned it on ends. Thus this process stays
 * until something turns the light off.
 */
public class Torch extends CameraManager.TorchCallback {

    private static final int SHELL_UID = 2000;
    private static final int TIMEOUT_MS = 5000;

    private final CameraManager manager;
    private final String camera;
    private boolean started;

    private Torch(CameraManager manager, String camera) {
        this.manager = manager;
        this.camera = camera;
    }

    public static void main(String[] args) throws Exception {
        // The camera service only accepts a package that belongs to the user of the process.
        Os.setgid(SHELL_UID);
        Os.setuid(SHELL_UID);
        Looper.prepareMainLooper();

        Class<?> activityThread = Class.forName("android.app.ActivityThread");
        Object thread = activityThread.getMethod("systemMain").invoke(null);
        Context system =
                (Context) activityThread.getMethod("getSystemContext").invoke(thread);
        CameraManager manager =
                system.createPackageContext("com.android.shell", 0)
                        .getSystemService(CameraManager.class);

        Torch torch = new Torch(manager, findCamera(manager));
        Handler handler = new Handler(Looper.getMainLooper());
        manager.registerTorchCallback(torch, handler);
        handler.postDelayed(torch::checkStarted, TIMEOUT_MS);
        Looper.loop();
    }

    private static String findCamera(CameraManager manager) throws Exception {
        for (String id : manager.getCameraIdList()) {
            Boolean hasFlash =
                    manager.getCameraCharacteristics(id)
                            .get(CameraCharacteristics.FLASH_INFO_AVAILABLE);
            if (Boolean.TRUE.equals(hasFlash)) return id;
        }

        throw new IllegalStateException("no camera has a flash");
    }

    /** Android calls this one time with the current state, and then after each change. */
    @Override
    public void onTorchModeChanged(String id, boolean enabled) {
        if (!id.equals(camera)) return;

        if (started) {
            if (!enabled) System.exit(0);
            return;
        }

        started = true;
        try {
            manager.setTorchMode(camera, !enabled);
        } catch (Exception e) {
            fail(e.toString());
        }
        System.out.println(enabled ? "light off" : "light on");
        if (enabled) System.exit(0);
    }

    /** Another app uses the camera. */
    @Override
    public void onTorchModeUnavailable(String id) {
        if (id.equals(camera)) fail("the camera is in use");
    }

    private void checkStarted() {
        if (!started) fail("the camera service does not answer");
    }

    private static void fail(String reason) {
        System.out.println(reason);
        System.exit(1);
    }
}
