import pathlib
p = pathlib.Path('/mnt/e/DSH-Fuxi/dump/sens17/als/fuxi-sensord17.m'); s = p.read_text()
def one(a, b):
    global s; assert s.count(a) == 1, (a[:60], s.count(a)); s = s.replace(a, b)
one('''        printf("[fuxi-sensord] %s = %.60s\\n", key.UTF8String, [v description].UTF8String ?: "none");
    }
}''', '''        printf("[fuxi-sensord] %s = %.60s\\n", key.UTF8String, [v description].UTF8String ?: "none");
    }
}
// Self-test images only (fuxisensors bit 512): what CoreBrightness makes of the light, every 5 s for 5 minutes.
static void watchBrightness(int left)
{
    static id c;
    static int gone;
    if (!c) c = [NSClassFromString(@"BrightnessSystemClient") new];
    SEL s = NSSelectorFromString(@"copyPropertyForKey:");
    if (!left || ![c respondsToSelector:s]) return;
    NSMutableString *line = [NSMutableString string];
    for (NSString *key in @[@"BLControlAlsSupported", @"DisplayBrightnessAuto", @"DisplayBrightness", @"DisplaySyncBrightnessTransactions"]) {
        CFTypeRef (*copy)(id, SEL, id) = (CFTypeRef (*)(id, SEL, id))[c methodForSelector:s];
        id v = CFBridgingRelease(copy(c, s, key));
        NSString *t = [[v description] stringByReplacingOccurrencesOfString:@"\\n" withString:@" "] ?: @"none";
        [line appendFormat:@" %@=%@", key, t.length > 150 ? [t substringToIndex:150] : t];
    }
    printf("[fuxi-sensord] watch %d lux %u%s\\n", gone++, gLight, line.UTF8String);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_global_queue(0, 0), ^{@autoreleasepool {watchBrightness(left - 1);}});
}''')
one('^{@autoreleasepool {askBrightness();}});', '^{@autoreleasepool {askBrightness(); if (gAls && gWatch) watchBrightness(60);}});')
one('static bool gAls;\n', 'static bool gAls, gWatch;\n')
one('gAls = bits & 0x100;', 'gAls = bits & 0x100; gWatch = bits & 0x200;')
p.write_text(s, newline='\n')
