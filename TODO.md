# GreywireiPhone - To Do

Things to address later, gathered while building the app. When something here gets done, remove it, and match the change in GreywireAndroid.

## Accounts and auth

(No items.)

## Greywire features

- **Setlists**: let members create setlists that group sounds for different songs/sections. Will sync to Switchyard once hardware is ready.
- **Switchyard integration**: Bluetooth/Wi-Fi connection to the Switchyard pedal to sync sounds and setlists. Currently the sounds feature stores presets in the cloud; hardware integration is future work.
- **Sounds - Android parity**: implement the sounds feature in GreywireAndroid to match the iOS implementation.

## Billing

- **In-app purchase (StoreKit).** The paywall currently directs users to the website. Add StoreKit integration to allow subscribing directly in the app. This requires backend work to verify App Store receipts.

## Backend

(No items.)

## Release and infrastructure

- **App Store listing**: app name, icon assets, screenshots, privacy policy.
- **Version bumps**: `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in `project.yml` (currently 1.0.0 / 1).

## Testing

- **E2E tests in BreakTest.** No Appium tests cover Greywire yet. The accessibility identifiers are already in place (see `CLAUDE.md`).
- **A Greywire member in the test seed data.** `breakroom_test` has no user who is a Greywire member or holds a claimed pedal, so the home screen's "Member" state has only been checked in code, not on screen. Add a seeded member to `BreakTest/database/setup.ts`.

## Polish

- **Font fallbacks.** If custom fonts fail to load, the app falls back to system fonts. Consider adding explicit fallbacks.
