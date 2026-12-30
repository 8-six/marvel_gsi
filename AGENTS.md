# Instructions for agents

This repository contains one KernelSU module, `marvel_gsi_fix`, for GSIs on the Motorola Edge 70 Fusion (`marvel`, XT2605-3). `README.md` gives the folders. `docs/SCOPE.md` gives the measured data and the reason for each decision. Read the applicable section of `docs/SCOPE.md` before you change a fix.

## Write text

These rules apply to documents, comments, log messages, commit messages and the settings screen.

- Write in English. Obey ASD-STE100 Simplified Technical English.
- Use a maximum of 20 words in an instruction and 25 words in a description.
- Obey the [anti-slop skill](https://github.com/8-six/toolbox/tree/main/.agents/skills/anti-slop).

## Write code

- Write scripts for the busybox `ash` shell of KernelSU. Use the functions of `src/module/lib/common.sh`.
- Keep each fix in its folder in `src/module/features`. A failure of one fix must not stop the other fixes.
- Do not use `setprop` in `post-fs-data.sh`, because it can stop the boot. Use `resetprop -n`.
- Remove all changes of the fix in `off.sh`. The uninstall script also runs this file early in the boot.
- Set a new fix to off by default until a test on the phone is satisfactory.
- Put all options in the settings screen. Do not add an app or an icon to the launcher.
- Do not change the `id` in `module.prop`. KernelSU uses it to find the installed module.

## Do the tests

1. Set `NDK` to the folder of `android-ndk-r27c`.
2. Run `make all lint test`. Do not use root, because the module tests refuse it.
3. If you changed the settings screen, run `make test-webui`.
4. Do a test of mounts, SELinux and hardware on the phone. The PC tests cannot do this.

## Use the phone

- Get approval from the owner before you connect to the phone or restart it.
- Record the initial values before a test. Set them again after the test.
- Do not read messages, photos or accounts.

## Change the version

1. Increase `version` and `versionCode` in `src/module/module.prop` for each change to the module.
2. Add the change to `CHANGELOG.md`. The release uses this file as its notes.
3. Change the zip name in `docs/INSTALL.md`.

## Make a commit

- Write one line, without a description: `git commit -S -m "Correct the black screen after the first boot"`.
- Start with a verb in the imperative. Tell the effect of the change.
- Use a maximum of 72 characters, without a period at the end.
- Do not use prefixes, for example `feat:` or `fix(display):`.
- Do not add `Co-Authored-By`, links to sessions or names of AI tools.
- Use the name, the email address and the signing key of the owner. If the key is not available, tell the owner.

Work on `develop`. Get approval from the owner before you push to `main`, force a push or publish a release.

## Publish a release

1. Merge `develop` into `main` with a fast-forward, to keep the signatures.
2. Push a tag with the date, for example `2026.12.31`. The `Release` workflow builds, does the tests and publishes.

## Keep data private

The repository is public. Do not add phone logs, serial numbers, IMEI, telephone numbers, account data, keyboxes or firmware files.
