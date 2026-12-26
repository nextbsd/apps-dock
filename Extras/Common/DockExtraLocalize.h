/* An extra's text comes from its own bundle's Localizable.strings, not
   the Dock's. Define DOCK_EXTRA_CLASS (the extra's class name, as a
   string) before importing this. */
#import <Foundation/Foundation.h>

#define DockExtraString(key) \
  [[NSBundle bundleForClass: NSClassFromString(DOCK_EXTRA_CLASS)] \
    localizedStringForKey: (key) value: @"" table: nil]
