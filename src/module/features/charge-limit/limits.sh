LIMITS=/sys/module/qpnp_adaptive_charge/parameters

# The kernel only accepts a lower limit below the upper one, so the order matters. -1 is off.
write_limits() {
  echo -1 > "$LIMITS/lower_limit"
  echo "$1" > "$LIMITS/upper_limit"
  echo "$2" > "$LIMITS/lower_limit"

  [ "$(cat "$LIMITS/upper_limit") $(cat "$LIMITS/lower_limit")" = "$1 $2" ]
}
