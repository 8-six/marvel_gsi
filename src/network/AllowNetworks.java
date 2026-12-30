import android.os.IBinder;

/**
 * Adds the missing network types to the filter that Android keeps for the "Allow 2G" switch.
 *
 * <p>Android only uses the types that every filter allows. This one starts from the default network
 * of the ROM, which is 3G on a GSI, so changing the switch blocks 4G and 5G. "cmd phone" cannot
 * change this filter.
 *
 * <p>Usage, as root: app_process / AllowNetworks SLOT
 *
 * <p>Prints the old and the new filter, or "none" for an empty slot. 2G stays as it was.
 */
public class AllowNetworks {

    private static final String PHONE = "com.android.internal.telephony.ITelephony";
    private static final String SUBSCRIPTIONS = "com.android.internal.telephony.ISub";
    private static final int REASON_ENABLE_2G = 3;

    // One bit per TelephonyManager.NETWORK_TYPE_*, from GPRS (1) to NR (20).
    private static final long ALL_TYPES = (1L << 20) - 1;
    // GPRS, EDGE, CDMA, 1xRTT and GSM
    private static final long TYPES_2G = 1L | 1L << 1 | 1L << 3 | 1L << 6 | 1L << 15;

    public static void main(String[] args) throws Exception {
        int slot = Integer.parseInt(args[0]);
        int subscription =
                (int)
                        Class.forName(SUBSCRIPTIONS)
                                .getMethod("getSubId", int.class)
                                .invoke(service("isub", SUBSCRIPTIONS), slot);

        if (subscription < 0) {
            System.out.println("none");
            return;
        }

        long old = read(subscription);
        long fixed = old | (ALL_TYPES & ~TYPES_2G);

        if (fixed != old) {
            write(subscription, fixed);
            fixed = read(subscription);
        }

        System.out.println(old + " " + fixed);
    }

    private static Object service(String name, String type) throws Exception {
        IBinder binder =
                (IBinder)
                        Class.forName("android.os.ServiceManager")
                                .getMethod("getService", String.class)
                                .invoke(null, name);
        return Class.forName(type + "$Stub")
                .getMethod("asInterface", IBinder.class)
                .invoke(null, binder);
    }

    private static long read(int subscription) throws Exception {
        return (long)
                Class.forName(PHONE)
                        .getMethod("getAllowedNetworkTypesForReason", int.class, int.class)
                        .invoke(service("phone", PHONE), subscription, REASON_ENABLE_2G);
    }

    private static void write(int subscription, long types) throws Exception {
        String name = "setAllowedNetworkTypesForReason";
        Class<?> phone = Class.forName(PHONE);
        Object service = service("phone", PHONE);

        try {
            phone.getMethod(name, int.class, int.class, long.class, String.class)
                    .invoke(service, subscription, REASON_ENABLE_2G, types, "com.android.shell");
        } catch (NoSuchMethodException e) {
            // Before Android 17
            phone.getMethod(name, int.class, int.class, long.class)
                    .invoke(service, subscription, REASON_ENABLE_2G, types);
        }
    }
}
