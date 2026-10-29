// Run on macOS: xcrun clang -fobjc-arc -framework Foundation tests/pin-input.m -o /tmp/scrcpy-pin-tests && /tmp/scrcpy-pin-tests
#import <Foundation/Foundation.h>
#import "../scrcpy-app/ADBClient/PINInput.h"

static NSString *const kDevicePad = @"<node resource-id=\"com.android.systemui:id/keyguard_pin_view\" />"
    @"<node resource-id=\"com.android.systemui:id/key0\" />";

int main(void) {
    @autoreleasepool {
        for (NSString *invalid in @[@"", @"123", @"12345678901234567", @"１２３４", @"١٢٣٤", @"12 34", @"1234\n", @"1234;id"]) {
            NSCAssert(!ScrcpyIsValidPIN(invalid), @"Reject invalid input");
        }
        NSCAssert(!ScrcpyIsValidPIN(nil), @"Reject missing input");
        NSCAssert(ScrcpyIsValidPIN(@"0000"), @"Accept leading zeros");
        NSCAssert(ScrcpyIsValidPIN(@"1234567890123456"), @"Accept maximum length");

        // ADB only opens and inspects the keypad; adbd logs every `shell <command>` line to logcat.
        NSCAssert(ScrcpyPINOpenPadArguments(@"") == nil && ScrcpyPINPadProbeArguments(@"") == nil, @"Require an explicit target");
        for (NSArray *args in @[ScrcpyPINOpenPadArguments(@"device with spaces;ignored"),
                                ScrcpyPINPadProbeArguments(@"device with spaces;ignored")]) {
            NSCAssert(args.count == 4 && [args[0] isEqual:@"-s"] && [args[1] isEqual:@"device with spaces;ignored"] && [args[2] isEqual:@"shell"], @"Target stays a separate argument");
        }
        NSString *open = ScrcpyPINOpenPadArguments(@"t:5555")[3];
        NSCAssert([open containsString:@"input keyevent 82"] && [open containsString:@"input swipe"], @"MENU alone only raises the fingerprint prompt on Pixel; swipe up for the keypad");

        NSCAssert(ScrcpyIsDevicePINPad(kDevicePad), @"Recognize the device keypad");
        NSCAssert(!ScrcpyIsDevicePINPad(nil) && !ScrcpyIsDevicePINPad(@""), @"No dump, no keypad");
        NSCAssert(!ScrcpyIsDevicePINPad(@"<node resource-id=\"com.android.systemui:id/alternate_bouncer\" />"), @"Fingerprint prompt is not the keypad");
        NSCAssert(!ScrcpyIsDevicePINPad(@"<node resource-id=\"com.android.systemui:id/key0\" />"), @"Digit keys alone are not enough");
        NSCAssert(!ScrcpyIsDevicePINPad([kDevicePad stringByAppendingString:
            @"<node resource-id=\"com.android.systemui:id/keyguard_sim_pin_view\" />"]), @"Never type the device PIN into the SIM PIN screen");
        NSCAssert(!ScrcpyIsDevicePINPad([kDevicePad stringByAppendingString:
            @"<node resource-id=\"com.android.systemui:id/keyguard_sim_puk_view\" />"]), @"Nor the SIM PUK screen");

        // Digits go through the scrcpy control socket as text, one static string per digit.
        for (unichar c = '0'; c <= '9'; c++) {
            const char *text = ScrcpyPINDigitText(c);
            NSCAssert(text && text[0] == c && text[1] == '\0', @"One digit per text event");
            NSCAssert(text == ScrcpyPINDigitText(c), @"Static storage: nothing to free or wipe");
        }
        NSCAssert(ScrcpyPINDigitText('a') == NULL && ScrcpyPINDigitText(';') == NULL, @"Digits only");
        puts("PIN input checks passed");
    }
    return 0;
}
