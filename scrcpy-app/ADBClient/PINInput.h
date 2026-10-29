#ifndef SCRCPY_PIN_INPUT_H
#define SCRCPY_PIN_INPUT_H

#import <Foundation/Foundation.h>

// The PIN itself never goes into an ADB command: adbd logs the command line of
// every `adb shell <command>` to logcat ("adbd service requested ..."). ADB only
// opens and inspects the keypad; the digits travel as scrcpy text events over
// its control socket.

// Keep validation shared by the dialog and the sender.
static inline BOOL ScrcpyIsValidPIN(NSString *pin) {
    if (pin.length < 4 || pin.length > 16) { return NO; }
    NSCharacterSet *nonDigits = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    return [pin rangeOfCharacterFromSet:nonDigits].location == NSNotFound;
}

// Wake the screen and bring up the PIN keypad. On Pixel (Android 17) MENU alone
// only raises the fingerprint prompt (alternate_bouncer); a swipe up from there
// opens the keypad. The swipe is sized from `wm size` (the last line wins, so an
// override size beats the physical one).
static inline NSArray<NSString *> *ScrcpyPINOpenPadArguments(NSString *serial) {
    if (!serial.length) { return nil; }
    NSString *command = @"input keyevent 224; input keyevent 82; sleep 0.7; "
        @"set -- $(wm size | sed -n 's/.*: *\\([0-9]*\\)x\\([0-9]*\\).*/\\1 \\2/p' | tail -n 1); "
        @"input swipe $(($1 / 2)) $(($2 * 4 / 5)) $(($1 / 2)) $(($2 / 4)) 300";
    return @[@"-s", serial, @"shell", command];
}

// Dump the current UI. The old dump is removed first because uiautomator can
// exit 0 without writing; /data/local/tmp works before the first unlock after a
// reboot, when /sdcard is not available yet.
static inline NSArray<NSString *> *ScrcpyPINPadProbeArguments(NSString *serial) {
    if (!serial.length) { return nil; }
    return @[@"-s", serial, @"shell",
             @"f=/data/local/tmp/scrcpy-pin.xml; rm -f $f && uiautomator dump $f >/dev/null && cat $f; rm -f $f"];
}

// The SIM PIN/PUK screens have the same digit keys; typing the device PIN there
// burns SIM attempts towards a PUK lock.
static inline BOOL ScrcpyIsDevicePINPad(NSString *uiDump) {
    if (!uiDump.length) { return NO; }
    return [uiDump containsString:@"com.android.systemui:id/keyguard_pin_view\""] &&
           [uiDump containsString:@"com.android.systemui:id/key0\""] &&
           ![uiDump containsString:@"com.android.systemui:id/keyguard_sim_pin_view"] &&
           ![uiDump containsString:@"com.android.systemui:id/keyguard_sim_puk_view"];
}

// One static string per digit for SDL text events: SDL does not own or free
// them, and no copy of the PIN is left on the heap.
static inline const char *ScrcpyPINDigitText(unichar c) {
    static const char *const digits[] = {"0", "1", "2", "3", "4", "5", "6", "7", "8", "9"};
    return (c >= '0' && c <= '9') ? digits[c - '0'] : NULL;
}

#endif
