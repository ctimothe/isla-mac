# One clip pins Apple's battery pulse

The pill of Apple's iOS 26 low-battery alert can be reproduced closely today, but the alert as a whole cannot yet be reproduced 1:1, and a Mac app cannot complete the gesture it advertises. One downloadable 60 fps clip (9to5Mac, 5 Aug 2025) yields the pulse frame by frame: a single red ring born as an outline of the battery's level bar, rounding into a circle 1.36 bar-heights in radius over about 1.5 s, repeating every 2.0 s while the bar flashes pink, then a half-second cross-fade of the whole pill from dark red to solid yellow when Low Power Mode comes on. Two stills give the layout and text ("20% Battery" / "Tap to turn on Low Power Mode"). Everything outside that pill is missing: how the island enters and leaves, how long it stays, what the text does after the tap, haptics, sound and Reduce Motion behaviour were not captured in any footage the research could obtain. Apple publishes exact numbers for springs in general and for Live Activity layout, but no number at all for the island's own morph, and no reverse engineer has published SpringBoard's spring values, so every island spring in circulation is a third-party choice. On the Mac, every route found to switch Low Power Mode on costs an administrator prompt, a one-time privileged install, or a shortcut the user builds first; a Developer ID app with only the Apple Events entitlement has no silent one-click setter on macOS 15. The remaining gaps close with one thing: a screen recording from an iPhone on iOS 26 or later as the battery passes 20%.

Every value below carries one of five labels. **[Measured]** means the researchers downloaded the footage or still and sampled its pixels. **[Apple-published]** means Apple's HIG, documentation or WWDC transcript states it. **[Third-party]** means a clone or guide chose it. **[Derived]** means arithmetic on measured values under a stated assumption. **[Unknown]** means no source was found.

## iOS 26 rebuilt the alert as two lines and a pulsing pill

The alert has two generations, and the one to copy is the second. From iOS 16 to iOS 18 the island only widened on one line: "Low Battery" in white on the left, a red "20%" and a red, nearly empty battery glyph on the right, and it "requires no action from the user" ([MacRumors, 2022](https://www.macrumors.com/2022/09/14/iphone-14-pro-low-battery-alerts-dynamic-island/)). An iOS 18-era screenshot shows that island spanning about 81% of the screen width at normal one-line height **[Measured, small lossy image]** ([TechWiser](https://techwiser.com/dynamic-island-icons-and-symbols-meaning-guide/)). No footage of that version animating was obtained, so its motion is **[Unknown]**.

iOS 26 beta 5 (5 Aug 2025) replaced it with a taller two-line island ([MacRumors beta 5](https://www.macrumors.com/2025/08/05/ios-26-beta-5-features/)). Real screenshots in the MacStories review show line one in white, **"20% Battery"** or **"10% Battery"**; line two in grey, **"Tap to turn on Low Power Mode"**, identical at both levels; text left-aligned below and left of the sensor housing; and at the right end a dark-red pill holding a red battery glyph with no percentage beside it **[Measured]** ([MacStories](https://www.macstories.net/stories/ios-and-ipados-26-the-macstories-review/17)). There is no button: the pill is a glyph container, and the instruction line is the whole affordance. MacRumors confirms the behaviour in words: "If you tap it, you can turn on Low Power Mode" ([MacRumors battery guide](https://www.macrumors.com/guide/ios-26-battery-improvements/)). No iOS 27 change to either battery alert was reported, so iOS 26 is the newest documented design, though nobody has documented the alert on iOS 27 specifically ([Apple Support 101604](https://support.apple.com/en-jo/101604)).

| Layout value | Figure | Label and source |
|---|---|---|
| Island width | 93.8% of screen width; 844 x 177 px in a 900 px-wide screenshot, aspect 4.77:1 | [Measured] [MacStories still](https://www.macstories.net/stories/ios-and-ipados-26-the-macstories-review/17) |
| Island size in points | about 377 x 79 pt, 12.5 pt side margins | [Derived], assumes a 402 pt-wide phone; height uncertain by about 10 pt because the MacRumors image gives about 90 pt |
| Pill | 176 x 118 px, vertically centred, 34 px from the island's right edge; about 78.6 x 52.7 pt, 15 pt inset | [Measured] px; [Derived] pt, same assumption |
| Text inset | 68 px from the island's left edge; about 30 pt | [Measured] px; [Derived] pt |
| Title | white #FFFFFF, digit height 25 px; about 16 pt, medium or semibold by eye | [Measured] colour and height; [Derived] size, assumes SF Pro; weight unverified |
| Subtitle | brightest pixel #7B797A, cap height 21 px; about 13 pt, regular by eye | [Measured] from a palette PNG, so the grey is quantised; [Derived] size |

The Charging alert is far less documented. One iOS 18-era screenshot shows the old one-line template: "Charging" in white on the left, "73%" in green and a green-filled battery glyph on the right, about 79% of the screen width **[Measured, small lossy image]** ([TechWiser](https://techwiser.com/dynamic-island-icons-and-symbols-meaning-guide/)). Its duration is described only as "briefly" ([iPhone Life](https://www.iphonelife.com/content/how-to-tell-if-your-iphone-charging-when-its-or)). A full-size screenshot of this layout was found later and is measured in "The Charging island" below. **No still or footage of the Charging alert on iOS 26 or 27 was found**, so whether it was restyled to match the new low-battery form is **[Unknown]**; the old layout should not be assumed current. No source shows any island alert for a full charge on iPhone, so a "fully charged" alert would be an invention, not a reproduction ([MacRumors battery guide](https://www.macrumors.com/guide/ios-26-battery-improvements/)).

## One ring every 2.0 seconds, then half a second to yellow

Everything in this section is **[Measured]** from the video embedded in 9to5Mac's article (1734 x 1138 px, 10.49 s, effectively 60 fps), unless marked otherwise ([9to5Mac](https://9to5mac.com/2025/08/05/ios-26-beta-adds-a-cute-new-low-battery-animation/?extended-comments=1)). Two cautions govern how far to trust it. The clip is an uncredited, hugely magnified close-up of the pill alone on black; the researchers could not tell whether it is a screen recording or a re-render, and its match to two independent stills is the only cross-check. And because it shows no island, text or finger, it says nothing about the island's own motion or about what triggered the yellow change.

At rest the pill is a stadium 1386 x 917 px (aspect 1.51). The battery body is 704 x 366 px (50.8% of the pill's width, 39.9% of its height), the terminal nub 41 px wide after a 34 px gap, and the vertical level bar 120 x 264 px, inset 60 px from the body's left edge and 52 px top and bottom. Colours: pill fill **#2D0F0F**, body #861F25 shading to #7B1D23 at the right, level bar **#FF4450**, nub #791B21. These fit one red drawn at three opacities over black, about 18% for the pill, 52% for the body and 100% for the bar **[Derived]**; that is a fit to pixels, not a documented recipe.

The pulse is one ring at a time, never two. Rings start at 0.092 s, 2.100 s and 4.108 s of clip time: a **2.0 s period**. Each ring is born as a thin outline hugging the level bar, the same rounded-bar shape 19 to 35 px outside it, grows with a mild ease-out (horizontal growth about 230 px/s early, about 150 px/s late), and becomes a **true circle by about 1.2 s**. It ends at a radius of about 360 px, which is **1.36 times the bar's height** and 79% of the pill's height in diameter, so the ring stays inside the pill, centred on the bar and drawn over the battery body. Its stroke thickens from 16–18 px to about 30 px. Its opacity rises to full in 0.32 s, **holds until 0.69 s**, then decays to nothing by 1.78 s. With each ring the bar flashes from #FF4450 to pink **#FE979F**, full at 0.28 s, held to 0.82 s, back to red by 1.84 s; the bar never changes size. About 0.2 s of stillness separates pulses, and nothing else in the pill moves.

The switch to Low Power Mode starts at 5.717 s, just after the third ring has faded, and no ring follows it. The pill fill runs dark red, brown, orange, yellow and settles at **#FDBD38**; the level bar runs red to orange to the same yellow (#FDBD3A); the body and nub fade to black by about 0.4 s in. The pill's red channel is half-way after about 0.09 s and 90% of the way after about 0.21 s **[Derived from the frame table]**, with the last traces settling by about 0.5 s: a fast start with a long ease-out. The final state, held for more than 4 s, is a solid yellow pill with a black battery silhouette and a yellow bar. The glyph itself changes slightly: the bar becomes 143 x 250 px (wider, a little shorter) and the body 378 px tall. No text, toggle or confirmation ever appears inside the pill.

Three things about this clip are easy to over-read. Three pulses before the change proves nothing about how many a real alert shows; that is simply when the person recording acted. That a tap causes the yellow change is the natural reading of the on-screen instruction plus MacRumors' sentence, but no single piece of footage shows a finger followed by the change, and iGeeksBlog's "(if enabled)" suggests the change also plays when Low Power Mode comes on by itself ([iGeeksBlog](https://www.igeeksblog.com/ios-26-beta-5-low-battery-animation-passcode-ui-tweaks/)). And the only dwell figure, "3 to 4 seconds" from a forum complaint, comes from a post whose description does not match the island alert, so it is weak evidence ([Apple Developer Forums](https://developer.apple.com/forums/thread/815790)).

## Apple publishes spring vocabulary and layout sizes, never the island's morph

Apple's own material is generous about springs in general and silent about the island in particular. The firm numbers are these, all **[Apple-published]**.

| Topic | Value | Source |
|---|---|---|
| SwiftUI default animation | spring, response 0.55, damping fraction 1.0 | [Animation.default](https://developer.apple.com/documentation/swiftui/animation/default) |
| Presets | `.smooth`, `.snappy`, `.bouncy`: duration 0.5, base bounce 0, 0.15, 0.3 | [smooth](https://developer.apple.com/documentation/swiftui/animation/smooth(duration:extrabounce:)), [snappy](https://developer.apple.com/documentation/swiftui/animation/snappy(duration:extrabounce:)), [bouncy](https://developer.apple.com/documentation/swiftui/animation/bouncy(duration:extrabounce:)) |
| Bounce guidance | range −1 to 1; 15% barely bouncy; 30% noticeable; "be cautious" above about 0.4; presets "based on spring values that are used in iOS" | [WWDC23 10158](https://developer.apple.com/videos/play/wwdc2023/10158/) |
| Damping guidance | start at 100% damping; 80% when the gesture has momentum | [WWDC18 803](https://developer.apple.com/videos/play/wwdc2018/803/) |
| Worked conversion | `Spring(duration: 0.5, bounce: 0.3)` = mass 1, stiffness 157.9, damping 17.6 | [Spring](https://developer.apple.com/documentation/swiftui/spring) |
| Animation cap | Live Activity animations last at most two seconds, separate from the system's "extending and contracting transitions" | [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) |
| Content defaults | text changes use blurred content transitions; added and removed views fade; numbers use `numericText` | [WidgetKit animation article](https://developer.apple.com/documentation/widgetkit/animating-data-updates-in-widgets-and-live-activities) |
| Presentation sizes (pt) | compact 52.33 or 62.33 x 36.67; minimal 36.67–45 x 36.67; expanded 371 or 408 x 84–160; limited width 28 x 28 | [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) |
| Lock Screen margin | 14 pt | [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) |
| Island surface | black opaque background; a key line appears on dark backgrounds, tintable with `keylineTint` | [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities), [keylineTint](https://developer.apple.com/documentation/widgetkit/dynamicisland/keylinetint(_:)) |
| Text | "medium weight or higher" | [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities) |
| System colours, dark | red 255,66,69; yellow 255,214,0; green 48,209,88 (values updated 9 June 2025) | [HIG Color](https://developer.apple.com/design/human-interface-guidelines/color.md) |

The conversion that reproduces Apple's worked example is stiffness = (2π / duration)² and damping = 4π(1 − bounce) / duration at mass 1 **[Derived, verified against Apple's example]**. The damping line printed on the WWDC23 session page does not reproduce it, and a developer-forum post gives the corrected form ([Apple Developer Forums 739811](https://developer.apple.com/forums/thread/739811)).

For the island's own motion Apple offers only words. Session 10194 calls it "a living organism, with a deliberate elasticity", says it can "grow horizontally" to compact and "bloom" to expanded, that people "press into" it to "zoom", and that an app "swoops up" into it ([WWDC23 10194](https://developer.apple.com/videos/play/wwdc2023/10194/)). The expanded presentation "appears briefly" for alerts, with no interval given ([ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)). **Not published anywhere in Apple's text:** the morph's spring, duration or overshoot; any blur radius or content scale; the alert dwell; the island's resting size; any corner radius (Apple says to use `ContainerRelativeShape` "instead of hard-coding a value"); default content margins; key line width; any text point size. Apple points to its Live Activities Template in Apple Design Resources for "default system margins and recommended text sizes", which the research could not open ([Apple Design Resources](https://developer.apple.com/design/resources/)). The system battery alerts are not Live Activities, and Apple documents them nowhere beyond saying the status-bar battery turns yellow in Low Power Mode ([Apple Support 101604](https://support.apple.com/en-jo/101604)).

One coincidence is worth holding loosely: the measured 2.0 s pulse period equals Apple's published two-second animation cap. That is an observation, not evidence that the cap governs system alerts.

For the Mac, Apple has no guidance for drawing an island at the camera housing. It gives the geometry APIs (`safeAreaInsets`, `auxiliaryTopLeftArea`, `auxiliaryTopRightArea`) and, for iPhone Live Activities mirrored into the menu bar, the instruction "Use the provided iOS dimensions" ([NSScreen.safeAreaInsets](https://developer.apple.com/documentation/appkit/nsscreen/safeareainsets), [HIG Live Activities](https://developer.apple.com/design/human-interface-guidelines/live-activities)).

## Nobody has extracted SpringBoard's springs; the clones agree with each other, not with Apple

Reverse engineering has produced structure, not numbers. Header dumps and one iOS 16.5.1 disassembly give class names (`SBSystemApertureViewController`, `SBChargingSystemApertureElementProvider`, which shows the charging alert is an ordinary island element) and the layout-mode ladder where 0 means hidden, but **no published dampingRatio, response or settings-class default was found** ([limneos headers](https://developer.limneos.net/?framework=SpringBoard&ios=16.3), [IslandSwipe Tweak.x](https://github.com/chxhua2k7/IslandSwipe/blob/main/Tweak.x)). No rigorous frame-by-frame teardown of the real island's expand and contract was found either. Apple's actual island springs are **[Unknown]**.

What exists is a consensus among recreations, every value **[Third-party]**. They open underdamped and close critically damped, at a perceptual duration of 0.35–0.5 s.

| Source | Open | Close | Reference |
|---|---|---|---|
| boring.notch | response 0.42, damping 0.8 (1.5% overshoot) | response 0.45, damping 1.0 | [ContentView.swift](https://github.com/TheBoredTeam/boring.notch/blob/main/boringNotch/ContentView.swift#L123-L124) |
| DynamicNotchKit | `.bouncy(duration: 0.4)` | `.smooth(duration: 0.4)` | [DynamicNotchStyle.swift](https://github.com/MrKai77/DynamicNotchKit/blob/main/Sources/DynamicNotchKit/DynamicNotch/DynamicNotchStyle.swift#L66-L80) |
| mew-notch | response 0.35, damping 0.8 | same | [NotchView.swift](https://github.com/monuk7735/mew-notch/blob/main/MewNotch/View/Notch/NotchView.swift#L177) |
| NotchDrop | `interactiveSpring(duration: 0.5, extraBounce: 0.25)` | same | [NotchViewModel.swift](https://github.com/Lakr233/NotchDrop/blob/main/NotchDrop/NotchViewModel.swift#L21-L26) |
| Benji Taylor's web demo | damping 0.7, ω 15, "about 4% overshoot, settled by 0.5s" | damping 0.98, ω 19, "no overshoot, 0.38s" | [index.tsx](https://github.com/benjitaylor/skills/blob/main/stageshow/examples/dynamic-island/index.tsx) |

The same sources supply the only dwell figures: boring.notch hides alert-style expansions such as battery after **3 s** and a sneak peek after 1.5 s; DynamicNotchKit's example shows an info notch for 2 s ([BoringViewCoordinator.swift](https://github.com/TheBoredTeam/boring.notch/blob/main/boringNotch/BoringViewCoordinator.swift#L209), [DynamicNotchInfo.swift](https://github.com/MrKai77/DynamicNotchKit/blob/main/Sources/DynamicNotchKit/DynamicNotchInfo/DynamicNotchInfo.swift#L38)). DynamicNotchKit's content transition, blur 10 with scale and opacity, is likewise its author's choice ([NotchView.swift](https://github.com/MrKai77/DynamicNotchKit/blob/main/Sources/DynamicNotchKit/Views/NotchView.swift#L112)). These agree with Apple's published bounds (bounce between 0 and 0.4, no overshoot by default) but they are independent readings of the look, not Apple values.

Geometry is in the same state. The widely repeated idle island of 126 x 37.33 pt with an 11 pt top offset comes from one 2022 article with no stated method **[Third-party]** ([Better Programming](https://medium.com/better-programming/dynamic-island-animation-5869fbce41e6)). Apple's table implies 11 pt side insets for the expanded island (393 − 371 and 430 − 408 both equal 22) **[Derived]**. The often-quoted 44 pt expanded radius was not confirmed by any source. On the Mac, the 14-inch MacBook Pro's housing measures 185 x 32 pt at default scaling, and the two vendor blogs that measured the 16-inch disagree about which display mode gives 220 x 38 pt, which is the practical argument for always computing it from `NSScreen` ([notchbay](https://notchbay.com/blog/macbook-notch-size/), [crestnotch](https://crestnotch.app/macbook-notch-dimensions)).

## On a Mac, one click cannot switch Low Power Mode on without an administrator

The answer for Isla is no, on the evidence found, and none of this was tested on hardware. `pmset` "must be run as root in order to modify any settings" ([pmset man page](https://keith.github.io/xcode-man-pages/pmset.1.html)); without `sudo` it prints "'pmset' must be run as root..." (reported in 2021, not re-confirmed on macOS 15–27) ([Alfred forum](https://www.alfredforum.com/topic/17460-low-power-mode-workflow/)). No public API that sets the mode was found, and every shipping tool examined pays for it with a prompt.

| App | What the user sees | Source |
|---|---|---|
| OnlySwitch | password "on every toggle" | [README](https://raw.githubusercontent.com/jacklandrin/OnlySwitch/main/README.md) |
| Cooldown | Touch ID "on every toggle", or a shortcut "approved once" | [README](https://github.com/jordibruin/cooldown) |
| Supercharge (macOS 27+) | password "almost each time" | [sindresorhus.com](https://sindresorhus.com/guides/low-power-mode-keyboard-shortcut-mac) |
| Raycast Power Management | administrator password, or `sudo` with Touch ID if the user enabled `pam_tid.so` | [Raycast Store](https://www.raycast.com/sasivarnan/power-management) |
| TurtleBar | "administrator permission once" | [TurtleBar](https://www.turtlebar.app/guides/mac-low-power-mode-guide) |

That a developer as API-literate as Sindre Sorhus still ships a password prompt on macOS 27 is strong indirect evidence that no unprivileged setter exists. The IOKit private headers were not read, so a private route is unverified rather than disproven.

Five routes remain, and each fails the brief in a different way. **Opening Battery settings** with `x-apple.systempreferences:com.apple.Battery-Settings.extension` costs no prompt and no entitlement, but the user finishes in Settings, no anchor targets the Low Power Mode control, and the string comes from binary scans through macOS 26.2, untested on 27 ([rmcdongit gist](https://gist.github.com/rmcdongit/f66ff91e0dad78d4d6346a75ded4b751)). **A user-made shortcut** is the only route that could be truly one click: a November 2026 guide tells Mac users to add a "Set Low Power Mode" action, while a May 2025 guide found "no official action as of Sequoia 15.4.1" ([sindresorhus.com](https://sindresorhus.com/guides/low-power-mode-keyboard-shortcut-mac), [note.com](https://note.com/toku_no_note/n/n566a9f0c7ff3?hl=en)). Which macOS added it and whether it prompts are unknown, an app cannot create the shortcut for the user, and on macOS 15 a shortcut can only wrap `pmset` with a password. **`osascript` with administrator privileges** needs no new entitlement but shows the password dialog every click ([MacScripter](https://macscripter.net/t/toggle-low-power-mode/76896)). **A root helper or sudoers rule** gives later one-click toggles after one admin grant, at the price of a privileged, always-installed component; a blanket `NOPASSWD` rule for `pmset` also lets any process of that user change sleep and wake settings. **UI scripting System Settings** was reported to need no authentication in 2021 on the old pane, but no working script for macOS 13 or later was found, and it would need Accessibility consent and visibly open Settings ([Alfred forum](https://www.alfredforum.com/topic/17460-low-power-mode-workflow/)).

Reading the state is free: `pmset -g` needs no privilege ([OSXDaily](https://osxdaily.com/2022/03/30/enable-low-power-mode-mac-command-line/)). So Isla can show the yellow state truthfully whenever the mode comes on, however it came on. macOS itself offers nothing like the iPhone alert: its one "Low Battery" notification says "Your Mac will sleep soon unless plugged into a power outlet", with no Low Power Mode button ([sindresorhus.com](https://sindresorhus.com/guides/low-battery-alert-mac)). Yellow is nonetheless the Mac's own Low Power Mode colour since macOS 15.1, when the menu bar battery began turning yellow "just like on iOS" ([9to5Mac](https://9to5mac.com/2024/09/23/apple-is-making-it-easier-for-mac-users-to-enable-low-power-mode-with-macos-15-1/)).

## The Charging island, measured from a full-size screenshot (added 2026-12-10)

A full-size iPhone screenshot of the Charging alert exists after all: iPhone Life publishes four 1179 × 2556 px screenshots (a 393 pt screen at 3×) with its article on how to tell whether an iPhone is charging ([article](https://www.iphonelife.com/content/how-to-tell-if-your-iphone-charging-when-its-or), [the island](https://www.iphonelife.com/sites/iphonelife.com/files/img_3409.png), [status bar, charging](https://www.iphonelife.com/sites/iphonelife.com/files/img_3407_0.png), [status bar with the percentage](https://www.iphonelife.com/sites/iphonelife.com/files/img_3408.png)). The iOS version is **[Unknown]**: the article was updated 2026-11-19, the screenshots are not dated, and the one-line layout is the one iOS 18 had. The files carry no colour profile; the status bar's green reads exactly 52 199 89, sRGB system green, so the values below are sRGB, and a channel at 255 may have been clipped. A red annotation covers the island's own edge, so its width, height and insets could not be measured.

| Detail | Value (px at 3×, then pt) | Status |
|---|---|---|
| "Charging" | cap height 31 px, x-height 23 px, stem 4.6 px: SF 15 pt medium; pure white | [Measured]; size and weight [Derived] from SF's proportions |
| Level, "24%" | digits 32 px tall, stem 5.4 px: SF 15 pt semibold; 85 255 171 | [Measured]; size and weight [Derived] |
| Gap, level to battery | 18 px, 6 pt | [Measured] |
| Battery body | 99 × 52 px, 33 × 17.33 pt; corner about 19 px, 6.33 pt | [Measured]; the radius is a fit to the corner's rows |
| Level in the body | 27 px wide at 24%; 95 254 150 at its left to 99 254 64 at its right | [Measured] at one level only; whether the gradient spans the level or the body is [Unknown] |
| Rest of the body, and the cap | 61 106 77 | [Measured] |
| Cap | 6 × 19 px, 2 × 6.33 pt, rounded ends; 5 px, 1.67 pt, from the body | [Measured] |
| Bolt in the island | none | [Measured] |
| Vertical placement | text and battery share one centre line | [Measured] |

The status bar's battery on the same phone is where Apple draws the bolt while charging: body 40 px tall (13.3 pt), level 52 199 89, rest 77 85 107; a white bolt 25 px wide and as tall as the body (41 px), centred on the body, cut out of the battery all round by 4 px, a tenth of the body's height **[Measured]**. With the percentage shown, the bolt moves right of the digits, inside the body.

Isla's canvas draws the island's battery with the status bar's bolt scaled to it (as tall as the 17.33 pt body, a 1.73 pt cut). That pairing is Isla's, not Apple's.

## What is still unknown, and the recording that settles most of it

Most gaps close with one artefact: a screen recording from an iPhone on iOS 26 or later, started above 20% and left running through 20% and 10%, once untouched and once with a tap, then stepped frame by frame. The YouTube clips that might have served were refused for download; candidates a person with a browser can check are `THHglGJz1Bw` (the iOS 16 alert, 19 s), `kxELrD0hN_k`, `B6N7azq-Jf4` and `h8GDsYHSJUw` (iOS 27 island animations).

| Unknown | How to obtain it |
|---|---|
| Island entrance and exit for the alert: spring, overshoot, how the two text lines appear | iPhone screen recording through 20%, untouched; count frames |
| Dwell time and number of pulses before the alert leaves | Same recording |
| What the text does after the tap; whether the tap must land on the pill; touch-and-hold and swipe | Second recording with a tap, touches visible |
| Whether the yellow change plays without a tap when Adaptive Power turns the mode on | Recording with Adaptive Power on |
| Reduce Motion behaviour of the pulse | Recording with Reduce Motion on |
| Haptic and sound | Observation on the device |
| Exact colours (current values come from compressed video and a palette PNG) | A lossless screenshot from the device at each state |
| Exact point sizes, fonts and weights (current values assume a 402 pt screen and SF Pro) | Native-resolution screenshot from a known model; overlay SF Pro |
| Charging alert on iOS 26/27: layout, motion, duration | Recording while plugging in, cable and MagSafe |
| The 10% alert in iOS 16–18 | Recording on an older device; low priority |
| SpringBoard's island springs | Class-dump an IPSW and read the settings classes' default values, or fit a spring to recorded frames |
| Expanded corner radius, default margins, recommended text sizes | Open Apple's Live Activities Template (Figma or Sketch) and measure |
| Provenance of the 9to5Mac clip | Compare against the recording above |
| `pmset` error on current macOS; the Shortcuts action's first macOS version and whether it prompts; the Battery URL on macOS 27 | Try each on a Mac running macOS 15, 26 and 27 |

## Conclusion

The research inverts the expected difficulty. The part that looked hardest, the "radar" pulse, is the part with the best evidence: a full keyframe table from 60 fps footage, cross-checked against two stills. The parts that looked routine are the open ones. The island's entrance, the alert's dwell and the text's behaviour after the tap have no evidence at all, and Apple's own springs for the island have never been published by Apple or extracted by anyone, so any claim of "1:1" for those today is really "consistent with the clones". The honest status is: pill 1:1 from footage of uncertain provenance, layout approximate to within an assumed device width, everything else provisional until the recording exists.

The Mac side changes what the alert can promise. On iPhone the line "Tap to turn on Low Power Mode" is true in one touch; on a Mac under Isla's entitlement it is not, so a faithful copy of the text would be an unfaithful copy of the behaviour. The yellow change itself is safe to reproduce, because it can follow the real system state, which is readable without privilege. What the click does (open Battery settings, run a shortcut the user has made, or go through an opt-in privileged helper) is a product decision the evidence can inform but not make.

## Build sheet: the pulse and the Low Power Mode colour change

All lengths are given in clip pixels and as multiples of the level bar's height (H = 264 px) so they scale to any pill size. Point values assume a 402 pt-wide iPhone and are **[Derived]**. Source for every **[Measured]** row: the [9to5Mac clip](https://9to5mac.com/2025/08/05/ios-26-beta-adds-a-cute-new-low-battery-animation/?extended-comments=1).

### Pill and glyph at rest

| Element | Value | Label |
|---|---|---|
| Pill shape | stadium, aspect 1.51 (1386 x 917 px); about 78.6 x 52.7 pt | [Measured]; pt [Derived] |
| Battery body | 50.8% of pill width x 39.9% of pill height (704 x 366 px); body plus nub centred in the pill | [Measured] |
| Nub | 41 px wide (3.0% of pill width), 34 px gap from the body | [Measured] |
| Level bar | 120 x 264 px (8.7% x 28.8% of the pill); inset 60 px from the body's left edge, 52 px top and bottom; about 6.8 x 15 pt | [Measured]; pt [Derived] |
| Pill fill | #2D0F0F (bar red at about 18% over black) | [Measured]; opacity [Derived] |
| Battery body | #861F25 at left to #7B1D23 at right (about 52%) | [Measured]; opacity [Derived] |
| Nub | #791B21 | [Measured] |
| Level bar | #FF4450 | [Measured]; Apple's published dark system red is #FF4245 ([HIG Color](https://developer.apple.com/design/human-interface-guidelines/color.md)) |

### Pulse

| Parameter | Value | Label |
|---|---|---|
| Period | 2.0 s, one ring per period, about 0.2 s idle at the end | [Measured] |
| Centre and layering | centred on the level bar; drawn above the battery body; stays inside the pill | [Measured] |
| Ring colour | bar red; reads #FF3B49–#FF4250 at full opacity | [Measured] |
| Shape at birth (0–0.05 s) | outline of the bar, half-width 79–95 px, half-height 144–161 px (0.30–0.36 H by 0.55–0.61 H) | [Measured] |
| Half-width / half-height by time | 0.12 s 0.41/0.67 H; 0.26 s 0.53/0.77 H; 0.44 s 0.69/0.88 H; 0.66 s 0.88/1.00 H; 0.91 s 1.07/1.13 H; 1.18 s 1.24/1.24 H (circle); 1.33 s 1.31/1.29 H; 1.5 s 1.36 H | [Measured] px, normalised here |
| Final radius | 360 px = 1.36 H; diameter 79% of pill height; about 20.5 pt | [Measured]; pt [Derived] |
| Easing of growth | mild ease-out: horizontal about 230 px/s early to 150 px/s late; vertical about 180 to 105 px/s | [Measured] |
| Stroke width | 16–18 px growing to about 30 px (0.064 H to 0.114 H); about 0.9 to 1.7 pt | [Measured]; pt [Derived] |
| Ring opacity | 0 at 0 s; 100% at 0.32 s; hold to 0.69 s; 65% at 0.83 s; 50% at 0.92 s; 30% at 1.08 s; 15% at 1.33 s; 5% at 1.5 s; 0 by 1.78 s | [Measured] as peak brightness over the background |
| Bar flash | #FF4450 to #FE979F by 0.28 s; hold to 0.82 s; #FF848C at 1.03 s; #FF666E at 1.33 s; #FF535D at 1.56 s; #FF4450 at 1.84 s; size unchanged | [Measured] |
| Number of pulses before dismissal | not known; the clip shows three before the change | [Unknown] |
| Reduce Motion variant | not known | [Unknown] |

### Low Power Mode colour change

| Parameter | Value | Label |
|---|---|---|
| Start condition | begins with no ring on screen; no ring during or after | [Measured] in one clip |
| Total time | about 0.5 s to fully settle | [Measured] |
| Progress | half-way at about 0.09 s; 90% at about 0.21 s; fast start, long ease-out | [Derived] from the pill's red channel |
| Pill fill keyframes (seconds from start) | 0 #2D0F0F; 0.03 #4E1916; 0.07 #792C21; 0.11 #AD4E2B; 0.16 #D37234; 0.21 #E98F38; 0.28 #F5A639; 0.35 #FEB53B; settled #FDBD38 | [Measured] |
| Level bar keyframes | 0 #FF4450; 0.07 #FF5F52; 0.11 #FE6F4C; 0.16 #FE8445; 0.21 #FF9742; 0.26 #FEA33D; 0.32 #FEB03E; 0.44 #FFB93A; settled #FDBD3A | [Measured] |
| Body and nub | #861F25 to #5F181D (0.07 s), #360E11 (0.14 s), #1B0608 (0.22 s), #000000 by about 0.4 s | [Measured] |
| Final glyph | bar 143 x 250 px (1.19 times wider, 0.95 times as tall); body 378 px tall (1.03 times); black silhouette on yellow | [Measured] |
| Yellow to use | #FDBD38 for a match to the footage; Apple's published dark system yellow is #FFD600, noticeably less orange, and Apple advises against hard-coding system colours | [Measured] vs [Apple-published] ([HIG Color](https://developer.apple.com/design/human-interface-guidelines/color.md)); confirm with a lossless device screenshot |
| Hold in yellow before leaving | more than 4 s in the clip; the alert's real exit is not shown | [Unknown] |

### Around the pill

| Parameter | Value | Label |
|---|---|---|
| Text | "20% Battery" / "10% Battery"; "Tap to turn on Low Power Mode" | [Measured] ([MacStories](https://www.macstories.net/stories/ios-and-ipados-26-the-macstories-review/17)) |
| Title | white, about 16 pt, medium or semibold | colour [Measured]; size [Derived]; weight by eye |
| Subtitle | grey about #7B797A, about 13 pt, regular | [Measured, quantised]; size [Derived] |
| Island | about 377 x 79 pt on a 402 pt screen; pill 15 pt from the right edge; text 30 pt from the left | [Derived] |
| Island entrance and exit spring | not known for Apple; clone consensus is duration 0.4–0.5 s with damping 0.7–0.8 opening and 1.0 closing | [Unknown]; fallback [Third-party] |
| Dwell | not known; boring.notch uses 3 s for battery; one weak forum remark says 3–4 s | [Unknown]; fallback [Third-party] |
| Text after the tap; haptic; sound | not known | [Unknown] |
| What the click does on a Mac | no silent setter under Isla's entitlement; see the routes above | [Third-party evidence], untested on hardware |
