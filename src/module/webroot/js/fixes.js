// The ids are the same as in lib/common.sh.

export const FIXES = [
  {
    id: 'fingerprint',
    name: 'Fingerprint',
    icon: 'fingerprint',
    about: 'Enroll and unlock with the sensor',
    options: [
      {
        key: 'fingerprint.keep_mounts',
        name: 'Keep files mounted',
        about: 'Faster recovery if the fingerprint service restarts, but apps can detect it',
      },
    ],
  },
  {
    id: 'sms',
    name: 'SMS',
    icon: 'sms',
    about: 'Receive messages held by the modem',
    options: [{ key: 'sms.force', name: 'Run even if the ROM has its own fix' }],
  },
  {
    id: 'tap-wake',
    name: 'Tap to wake',
    icon: 'touch_app',
    about: 'Double tap to turn the screen on',
    options: [
      {
        key: 'tap-wake.finger_wake',
        name: 'Wake from the fingerprint area',
        about: 'Needed to unlock while the screen is off',
      },
      {
        key: 'tap-wake.double_tap_sleep',
        name: 'Double tap to sleep',
        about: 'On an empty area of the lock screen',
      },
    ],
  },
  {
    id: 'display',
    name: 'Display',
    icon: 'fit_screen',
    about: 'Cutout, status bar and corner sizes',
    options: [
      {
        key: 'display.fingerprint_text',
        name: 'Fingerprint text above the icon',
        about: 'So the navigation buttons do not cover it',
      },
    ],
  },
  {
    id: 'camera',
    name: 'Camera',
    icon: 'photo_camera',
    about: 'Ultra-wide lens and HD video',
    options: [],
  },
  {
    id: 'network',
    name: 'Mobile network',
    icon: 'signal_cellular_alt',
    about: 'Allow 4G and 5G once per SIM',
    options: [],
    action: { command: 'unlock-network', name: 'Allow 4G and 5G now', icon: 'lock_open' },
  },
  {
    id: 'volte',
    name: 'Force VoLTE',
    icon: 'call',
    about: 'Offer calls over 4G',
    options: [],
  },
  {
    id: 'charge-limit',
    name: 'Charge limit',
    icon: 'battery',
    about: 'Stop at 80%, start again at 75%',
    options: [],
  },
  {
    id: 'dc-dimming',
    name: 'DC dimming',
    icon: 'brightness',
    about: 'Less flicker at low brightness',
    options: [],
  },
  {
    id: 'refresh-rate',
    name: 'Refresh rate on touch',
    icon: 'speed',
    about: '144 Hz while you touch, 60 Hz when idle',
    options: [],
  },
  {
    id: 'streaming',
    name: 'Protected video',
    icon: 'movie',
    about: 'Play it in SD, because HD does not start',
    options: [],
  },
  {
    id: 'gestures',
    name: 'Moto gestures',
    icon: 'waving_hand',
    about: 'Use the motion sensors of the phone',
    options: [
      { key: 'gestures.chop', name: 'Chop twice for the flashlight', about: 'Do it again to turn it off' },
      { key: 'gestures.lift', name: 'Lift to wake', about: 'Pick up the phone to turn the screen on' },
      { key: 'gestures.flip', name: 'Flip for Do Not Disturb', about: 'While the screen faces down' },
      { key: 'gestures.silence', name: 'Lift to silence', about: 'Stops the ringtone of a call' },
      { key: 'gestures.back-tap', name: 'Tap the back for a screenshot', about: null },
    ],
  },
];
