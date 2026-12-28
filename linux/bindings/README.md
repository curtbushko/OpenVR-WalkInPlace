# Half-Life: Alyx movement-only binding

`half-life-alyx-ovrwip.json` is a native SteamVR Input binding for the
`ovrwip_controller` device. It uses the driver's `/user/treadmill/input/joystick`
source and returns the actions with the left hand, matching Alyx's default
movement-hand setup.

It maps joystick position to `/actions/move/in/teleportturn` and joystick
deflection to `/actions/move/in/walk`, following Alyx's own default movement
bindings. The action named `teleportturn` is also used for the movement vector
when Alyx is set to **Continuous** locomotion. Weapon, grab, menu and turning
actions are intentionally not bound here; physical-controller defaults remain
in place.

## Installed file configuration

In the Alyx installation's `game/hlvr/cfg/` directory:

1. Copy this JSON as `bindings_ovrwip_controller.json`.
2. Back up `actions.json`, then add this entry to its `default_bindings` array,
   leaving every existing entry unchanged:

```json
{
  "binding_url": "bindings_ovrwip_controller.json",
  "controller_type": "ovrwip_controller"
}
```

Load/restart Alyx after changing the manifest. An already-selected custom binding
for this controller type can override this default. Steam updates or Verify Files
may replace the manifest; reapply only the added entry if necessary. To undo,
remove the `ovrwip_controller` entry or restore the manifest backup made before
installation. Do not restore an old whole-manifest backup over a newer game update.

In the WalkInPlace profile INI, input type `gameType=4` means **thumbstick**.
Keep `wipEnabled=false` while configuring and testing. Do not overwrite the saved
foot serials or movement model. Inside Alyx, select **Continuous** movement; this
binding does not change the game's locomotion preference.

File/schema validation is not an in-game input test. With SteamVR, the headset
and the virtual controller available, check that Alyx loads this binding and that
movement stops when you stop walking before using it during play.
