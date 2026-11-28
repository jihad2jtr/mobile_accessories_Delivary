# Jumlani Design System
A complete visual and component reference for the current Flutter application.
**Design direction:** Balanced Vibrant and Eye-Friendly  
**Color model:** 60-30-10  
**Framework:** Flutter Material 3  
**Typography:** IBM Plex Sans Arabic  
**Default theme:** Light  
**Required support:** Dark mode and RTL
---
## Table of Contents
Design principles, source files, colors, typography, spacing, motion, cards, buttons, inputs, icons, chips, navigation, feedback states, media, component inventory, examples, rules, and transfer checklist.
---
## 1. Design Principles
### 1.1 60-30-10 color balance
- **60% backgrounds and surfaces:** quiet, low-contrast neutral areas.
- **30% structure:** Deep Slate Navy used for navigation, headers, and structural surfaces.
- **10% accents:** Coral-Orange gradients, active states, primary actions, and important highlights.
### 1.2 Visual character
- Calm, compact, and information-dense.
- Soft corners with restrained borders.
- Minimal elevation; borders do most of the separation work.
- Primary actions use the Coral-Orange gradient.
- Secondary information stays muted and does not compete with primary content.
- Icons are clean and recognizable, generally using Material outlined and rounded variants.
### 1.3 Non-negotiable rules
1. Do not hardcode colors in screens or widgets.
2. Use `AppColors` tokens and context-aware helpers.
3. Use `AppRadius`, `AppSpacing`, `AppHeights`, and `AppIconSizes`.
4. Use `AppTheme.light` and `AppTheme.dark`.
5. Support RTL from the beginning.
6. Do not rely on color alone to communicate status.
7. Reuse the shared components before creating a new visual pattern.
8. Keep new UI compatible with both light and dark mode.
---
## 2. Source of Truth
| File | Responsibility |
|---|---|
| `lib/core/theme/app_colors.dart` | All color literals, gradients, alpha values, adaptive helpers, and status utilities |
| `lib/core/theme/app_tokens.dart` | Radius, spacing, heights, icon sizes, typography tokens, motion, and shadows |
| `lib/core/theme/app_theme.dart` | Complete Material 3 light and dark `ThemeData` |
| `lib/core/theme/brand_logo.dart` | Brand logo widget and vector fallback |
| `lib/widgets/app_widgets.dart` | Main reusable design-system components |
| `lib/widgets/app_product_image.dart` | Product thumbnail, network image, Base64 image, and fallback |
| `lib/widgets/teardrop_product_card.dart` | Product card and full-screen image viewer |
| `lib/features/auth/auth_scaffold.dart` | Branded authentication layout |
| `lib/features/shell/app_shell.dart` | App bar, floating navigation dock, and dropdown menu |
| `lib/state/theme_controller.dart` | Light, dark, and system theme mode with local persistence |
### Color usage rule
Preferred:
```dart
color: AppColors.ofSurface(context)
border: Border.all(color: AppColors.ofBorder(context))
```
Avoid:
```dart
color: Colors.white
color: Color(0xFFFFFFFF)
```
---
## 3. Color System
## 3.1 Core light-mode palette
| Role | Token | Hex | Usage |
|---|---|---:|---|
| Primary | `AppColors.primary` | `#F97316` | Primary actions, active icons, progress, focus |
| Primary dark | `AppColors.primaryDark` | `#EA580C` | Primary text on soft surfaces |
| Primary light | `AppColors.primaryLight` | `#FB923C` | Primary content on dark surfaces |
| Primary soft | `AppColors.primarySoft` | `#FFF7ED` | Selected surfaces and soft highlights |
| Primary border | `AppColors.primaryBorder` | `#FED7AA` | Selected borders |
| Primary soft, dark | `AppColors.primarySoftDark` | `#431407` | Selected surfaces in dark mode |
| Primary border, dark | `AppColors.primaryBorderDark` | `#9A3412` | Selected borders in dark mode |
| Coral | `AppColors.coral` | `#F43F5E` | Gradient endpoint, FAB, active indicator |
| Coral dark | `AppColors.coralDark` | `#E11D48` | Strong coral content |
| Coral light | `AppColors.coralLight` | `#FB7185` | Coral content on dark surfaces |
| Coral soft | `AppColors.coralSoft` | `#FFF1F2` | Soft coral surface |
| Coral border | `AppColors.coralBorder` | `#FECDD3` | Soft coral border |
| Teal | `AppColors.teal` | `#14B8A6` | Secondary accent |
| Teal dark | `AppColors.tealDark` | `#0F766E` | Teal text on soft surfaces |
| Teal light | `AppColors.tealLight` | `#5EEAD4` | Teal content on dark surfaces |
| Teal soft | `AppColors.tealSoft` | `#F0FDFA` | Soft teal surface |
| Teal soft, dark | `AppColors.tealSoftDark` | `#134E4A` | Soft teal surface in dark mode |
| Teal border | `AppColors.tealBorder` | `#99F6E4` | Soft teal border |
| Sky | `AppColors.sky` | `#3B82F6` | Informational accent |
| Sky dark | `AppColors.skyDark` | `#1D4ED8` | Sky text on soft surfaces |
| Sky light | `AppColors.skyLight` | `#60A5FA` | Sky content on dark surfaces |
| Sky soft | `AppColors.skySoft` | `#EFF6FF` | Soft sky surface |
| Sky border | `AppColors.skyBorder` | `#BFDBFE` | Soft sky border |
| Structure | `AppColors.charcoal` | `#1E293B` | Drawer, bottom dock, snack bar |
| Structure elevated | `AppColors.darkSlate` | `#334155` | Borders and raised dark elements |
| Structure muted | `AppColors.darkSlateMuted` | `#475569` | Muted dark structure |
| Background | `AppColors.background` | `#F8FAFC` | Scaffold background |
| Surface | `AppColors.surface` | `#FFFFFF` | Cards, app bar, sheets |
| Surface subtle | `AppColors.surfaceSubtle` | `#F1F5F9` | Subtle filled areas |
| Surface muted | `AppColors.surfaceMuted` | `#E2E8F0` | Disabled and muted surfaces |
| Text primary | `AppColors.textPrimary` | `#1E293B` | Main text |
| Text secondary | `AppColors.textSecondary` | `#64748B` | Supporting text |
| Text muted | `AppColors.muted` | `#94A3B8` | Hints and disabled text |
| Border | `AppColors.border` | `#E2E8F0` | Default borders and dividers |
| Border subtle | `AppColors.borderSubtle` | `#F1F5F9` | Very light separators |
| Border strong | `AppColors.borderStrong` | `#CBD5E1` | Strong outlines |
| Divider | `AppColors.divider` | `#E2E8F0` | Divider lines |
| On dark | `AppColors.onDark` | `#FFFFFF` | Content on dark structure |
| On dark muted | `AppColors.onDarkMuted` | `#CBD5E1` | Secondary content on dark structure |
| On dark subtle | `AppColors.onDarkSubtle` | `#94A3B8` | Tertiary content on dark structure |
Compatibility aliases such as `gold`, `amber`, `navy`, `dockBlack`, `obsidian`, and `accent` exist for older code; new code should use the canonical tokens above.
---
## 3.2 Core dark-mode palette
| Role | Token | Hex | Usage |
|---|---|---:|---|
| Background | `AppColors.darkBackground` | `#0F172A` | Scaffold background |
| Background alternate | `AppColors.darkBackgroundAlt` | `#1E293B` | Alternate dark background |
| Surface | `AppColors.darkSurface` | `#1E293B` | Cards, app bar, sheets |
| Surface subtle | `AppColors.darkSurfaceSubtle` | `#334155` | Subtle filled areas |
| Surface muted | `AppColors.darkSurfaceMuted` | `#475569` | Disabled and muted surfaces |
| Border | `AppColors.darkBorder` | `#475569` | Borders and dividers |
| Text primary | `AppColors.darkTextPrimary` | `#F8FAFC` | Main text |
| Text secondary | `AppColors.darkTextSecondary` | `#CBD5E1` | Supporting text |
| Text muted | `AppColors.darkMuted` | `#94A3B8` | Hints and disabled text |
| Success | `AppColors.darkSuccess` | `#4ADE80` | Positive status |
| Warning | `AppColors.darkWarning` | `#FBBF24` | Warning status |
| Danger | `AppColors.darkDanger` | `#FB7185` | Error status |
| Info | `AppColors.darkInfo` | `#60A5FA` | Informational status |
---
## 3.3 Gradients
### Primary Coral-Orange gradient
Used for primary buttons, active navigation pills, primary FABs, and the product add button.
```text
Start: #F97316
End:   #F43F5E
Begin: topLeft
End:   bottomRight
```
Token: `AppColors.primaryGradient`
### Active navigation pill gradient
Horizontal directional gradient for selected navigation items.
```text
Start: #F97316
End:   #F43F5E
Direction: centerStart to centerEnd
```
Token: `AppColors.activePillGradient`
### Hero dark gradient
Used for prominent dark hero or KPI surfaces.
```text
Start: #1E293B
End:   #0F172A
Begin: topRight
End:   bottomLeft
```
Token: `AppColors.heroDarkGradient`
---
## 3.4 Semantic colors
| Status | Token | Light hex | Dark hex | Soft light surface | Soft dark surface |
|---|---|---:|---:|---:|---:|
| Success | `success` / `darkSuccess` | `#16A34A` | `#4ADE80` | `#F0FDF4` | Theme-aware |
| Warning | `warning` / `darkWarning` | `#F59E0B` | `#FBBF24` | 15% warning alpha | Theme-aware |
| Danger | `danger` / `darkDanger` | `#E11D48` | `#FB7185` | 15% danger alpha | `#4C0519` |
| Info | `info` / `darkInfo` | `#3B82F6` | `#60A5FA` | 12% info alpha | Theme-aware |
| Draft | `draft` | `#64748B` | — | 15% draft alpha | — |
| Partial return | `purple` | `#8B5CF6` | — | `#F5F3FF` | — |
### Semantic support tokens
| Token | Value |
|---|---:|
| `successCard` | `#F0FDF4` |
| `successSoft` | `#1F16A34A`, approximately 12% alpha |
| `successBorder` | `#4D16A34A`, approximately 30% alpha |
| `warningSoft` | `#26F59E0B`, approximately 15% alpha |
| `warningBorder` | `#59F59E0B`, approximately 35% alpha |
| `dangerLight` | `#FDA4AF` |
| `dangerSoft` | `#26E11D48`, approximately 15% alpha |
| `dangerSoftDark` | `#4C0519` |
| `dangerBorder` | `#59E11D48`, approximately 35% alpha |
| `draftSoft` | `#2664758B`, approximately 15% alpha |
| `infoSoft` | `#1F3B82F6`, approximately 12% alpha |
| `infoBorder` | `#593B82F6`, approximately 35% alpha |
| `purpleSoft` | `#F5F3FF` |
| `purpleBorder` | `#DDD6FE` |
### Status mapping used by the application
| Domain | Value | Foreground | Background treatment |
|---|---|---|---|
| Invoice | `reviewed` | Success | Success soft/card |
| Invoice | `approved` | Success | Success soft/card |
| Invoice | `sent_to_admin` | Info | Info soft or sky soft |
| Invoice | `draft` | Draft | Neutral background |
| Invoice | `printed` | Primary | Primary soft; badge may use warning soft |
| Invoice | `cancelled` | Danger | Danger soft or coral soft |
| Invoice | `partially_returned` | Purple | Purple soft |
| Payment | `paid` | Success | Success soft |
| Payment | `partial` | Warning | Warning soft |
| Payment | `unpaid` | Danger | Danger soft |
| Stock movement | Positive quantity | Success | Theme surface |
| Stock movement | Negative quantity | Danger | Theme surface |
| Stock movement | Zero quantity | Muted | Theme surface |
---
## 3.5 Adaptive color helpers
| Helper | Light result | Dark result |
|---|---|---|
| `AppColors.ofBg(context)` | `background` | `darkBackground` |
| `AppColors.ofSurface(context)` | `surface` | `darkSurface` |
| `AppColors.ofSurfaceSubtle(context)` | `surfaceSubtle` | `darkSurfaceSubtle` |
| `AppColors.ofBorder(context)` | `border` | `darkBorder` |
| `AppColors.ofTextPrimary(context)` | `textPrimary` | `darkTextPrimary` |
| `AppColors.ofTextSecondary(context)` | `textSecondary` | `darkTextSecondary` |
| `AppColors.ofMuted(context)` | `muted` | `darkMuted` |
| `AppColors.ofStructure(context)` | `charcoal` | `darkBackground` |
| `AppColors.ofSelectedTile(context)` | `primarySoft` | `primarySoftDark` |
| `AppColors.ofSelectedTileBorder(context)` | `primaryBorder` | `primaryBorderDark` |
| `AppColors.ofPrimaryText(context)` | `primaryDark` | `primaryLight` |
| `AppColors.ofSuccess(context)` | `success` | `darkSuccess` |
| `AppColors.ofWarning(context)` | `warning` | `darkWarning` |
| `AppColors.ofDanger(context)` | `danger` | `darkDanger` |
| `AppColors.ofInfo(context)` | `info` | `darkInfo` |
| `AppColors.ofDivider(context)` | `border` | `darkBorder` |
---
## 3.6 Overlay and shadow colors
| Token | Value | Approximate alpha |
|---|---:|---:|
| `white70` | `#B3FFFFFF` | 70% |
| `white54` | `#8AFFFFFF` | 54% |
| `white30` | `#4DFFFFFF` | 30% |
| `shadow` | `#0F172A` | 100% base |
| `shadowSubtle` | `#0A0F172A` | 4% |
| `shadowCard` | `#0D0F172A` | 5% |
| `shadowFloatingBar` | `#2E0F172A` | 18% |
| `shadowFabGlow` | `#4DF43F5E` | 30% coral |
| `shadowElevated` | `#140F172A` | 8% |
| `shadowModal` | `#1F0F172A` | 12% |
| `scrim` | `#0F172A` | Used with reduced alpha |
---
## 4. Typography
### 4.1 Font family
**Family:** `IBMPlexSansArabic`  
**Token:** `AppTypography.fontFamily`
| Asset | Weight |
|---|---:|
| `IBMPlexSansArabic-Regular.ttf` | 400 |
| `IBMPlexSansArabic-Medium.ttf` | 500 |
| `IBMPlexSansArabic-SemiBold.ttf` | 600 |
| `IBMPlexSansArabic-Bold.ttf` | 700 |
Use tabular figures for prices, quantities, invoice numbers, counters, and other numeric data:
```dart
fontFeatures: AppTypography.tabularFigures
```
### 4.2 Material text theme
| Style | Size | Weight | Line height | Typical usage |
|---|---:|---:|---:|---|
| `displayLarge` | 32 | 700 | 1.30 | Large hero numbers |
| `displayMedium` | 28 | 700 | 1.30 | Prominent metrics |
| `displaySmall` | 24 | 700 | 1.35 | Large headings |
| `headlineLarge` | 22 | 700 | 1.35 | Page-level emphasis |
| `headlineMedium` | 20 | 700 | 1.40 | Section emphasis |
| `headlineSmall` | 18 | 700 | 1.40 | Screen title |
| `titleLarge` | 17 | 700 | 1.40 | App bar and major titles |
| `titleMedium` | 15 | 600 | 1.45 | Card and section titles |
| `titleSmall` | 13.5 | 600 | 1.45 | Compact titles |
| `bodyLarge` | 15 | 400 | 1.55 | Comfortable body text |
| `bodyMedium` | 13.5 | 400 | 1.55 | Default body text |
| `bodySmall` | 12 | 400 | 1.50 | Supporting body text |
| `labelLarge` | 13.5 | 600 | 1.40 | Button labels |
| `labelMedium` | 12 | 600 | 1.40 | Chips and controls |
| `labelSmall` | 10.5 | 600 | 1.40 | Captions and metadata |
### 4.3 Application typography tokens
| Token | Size | Weight | Height |
|---|---:|---:|---:|
| `AppTypography.display` | 23 | 700 | 1.35 |
| `AppTypography.titleLarge` | 18 | 700 | 1.40 |
| `AppTypography.titleMedium` | 15 | 600 | 1.45 |
| `AppTypography.titleSmall` | 13.5 | 600 | 1.45 |
| `AppTypography.body` | 13 | 400 | 1.55 |
| `AppTypography.bodyBold` | 13 | 600 | 1.55 |
| `AppTypography.caption` | 11.5 | 500 | 1.45 |
| `AppTypography.micro` | 10 | 600 | 1.40 |
### 4.4 Text color hierarchy
1. Primary text: titles, values, important labels.
2. Secondary text: descriptions, metadata, helper text.
3. Muted text: hints, disabled content, low-priority information.
4. White text: content on Deep Slate surfaces or gradient buttons.
---
## 5. Spacing, Sizing, and Radius
## 5.1 Radius tokens
| Token | Value |
|---|---:|
| `AppRadius.xs` | 4 |
| `AppRadius.sm` | 8 |
| `AppRadius.md` | 16 |
| `AppRadius.lg` | 20 |
| `AppRadius.xl` | 24 |
| `AppRadius.xxl` | 32 |
| `AppRadius.full` | 999 |
BorderRadius helpers:
- `AppRadius.borderXs`
- `AppRadius.borderSm`
- `AppRadius.borderMd`
- `AppRadius.borderLg`
- `AppRadius.borderXl`
- `AppRadius.borderFull`
## 5.2 Spacing tokens
| Token | Value |
|---|---:|
| `AppSpacing.xxs` | 2 |
| `AppSpacing.xs` | 4 |
| `AppSpacing.sm` | 8 |
| `AppSpacing.md` | 12 |
| `AppSpacing.lg` | 16 |
| `AppSpacing.xl` | 20 |
| `AppSpacing.xxl` | 24 |
| `AppSpacing.xxxl` | 32 |
### Common padding presets
| Preset | Value |
|---|---|
| `AppSpacing.screenPadding` | `fromLTRB(16, 14, 16, 96)` |
| `AppSpacing.screenPaddingCompact` | `fromLTRB(14, 10, 14, 88)` |
| `AppSpacing.cardPadding` | `EdgeInsets.all(16)` |
| `AppSpacing.densePadding` | `horizontal 12, vertical 9` |
The large bottom padding reserves space for the floating navigation dock and FAB.
## 5.3 Heights
| Token | Value | Usage |
|---|---:|---|
| `AppHeights.button` | 46 | Standard button |
| `AppHeights.buttonSm` | 36 | Compact button |
| `AppHeights.input` | 48 | Standard input reference |
| `AppHeights.bottomBar` | 70 | Material navigation bar reference |
| `AppHeights.appBar` | 56 | App bar |
| `AppHeights.iconTile` | 40 | Icon tile |
| `AppHeights.chip` | 28 | Compact chip reference |
The custom floating dock uses a default height of **72**.
## 5.4 Icon sizes
| Token | Value |
|---|---:|
| `AppIconSizes.xs` | 15 |
| `AppIconSizes.sm` | 18 |
| `AppIconSizes.md` | 22 |
| `AppIconSizes.lg` | 25 |
| `AppIconSizes.xl` | 28 |
| `AppIconSizes.hero` | 36 |
---
## 6. Elevation and Motion
## 6.1 Shadow tokens
| Token | Color | Blur | Offset | Usage |
|---|---|---:|---|---|
| `AppShadows.subtle` | `#0F172A` at 4% | 10 | `(0, 2)` | Pressed cards, subtle depth |
| `AppShadows.card` | `#0F172A` at 5% | 14 | `(0, 3)` | Product cards and elevated containers |
| `AppShadows.floatingBar` | `#0F172A` at 18% | 22 | `(0, -4)` | Floating navigation dock |
| `AppShadows.fabGlow` | `#F43F5E` at 30% | 18 | `(0, 6)` | Gradient buttons and active pills |
| `AppShadows.elevated` | `#0F172A` at 8% | 12 | `(0, -2)` | Elevated elements |
| `AppShadows.modal` | `#0F172A` at 12% | 24 | `(0, 8)` | Modal surfaces |
### Elevation philosophy
- Standard `AppCard` has no persistent shadow.
- Borders and surface contrast define normal cards.
- Shadows appear on selected, pressed, floating, or prominent elements.
- Gradient actions use `fabGlow` as a soft accent halo.
## 6.2 Motion tokens
| Token | Value |
|---|---:|
| `AppMotion.fast` | 120 ms |
| `AppMotion.normal` | 180 ms |
| `AppMotion.slow` | 260 ms |
| `AppMotion.curve` | `Curves.easeOutCubic` |
### Interaction scales
| Component | Pressed scale |
|---|---:|
| `AppCard` | 0.995 |
| `AppButton` | 0.99 |
| `AppIconTile` | 0.96 |
| `StatTile` | 0.985 |
| `TeardropProductCard` | 0.97 |
| Elevated invoice button | 0.92 |
### Haptic feedback
- Selection feedback for cards, navigation, and icon tiles.
- Light impact for primary actions.
- Medium impact for the elevated invoice creation button.
---
## 7. Layout and RTL Rules
### 7.1 RTL-first construction
Use directional layout APIs:
- `EdgeInsetsDirectional`
- `AlignmentDirectional`
- `PositionedDirectional`
- `BorderRadiusDirectional`
- `TextDirection.rtl`
Avoid fixed left/right positioning for content that must mirror in RTL.
### 7.2 Screen structure
```text
Scaffold
├── AppBar, 56 high
├── Scrollable body with 16 horizontal screen padding
├── FloatingActionButton when required
└── AppFloatingDock
    ├── SafeArea bottom
    ├── 12 horizontal outer margin
    ├── 72 content height
    └── 24 radius, Deep Slate background
```
### 7.3 App bar
- Height: 56.
- Surface color.
- No elevation.
- Bottom radius: 16.
- Bottom border: 1.
- Title: 17.5 to 18, bold.
- Default leading item: 32 logo tile with 9 radius.
- Default action icons use primary color.
- System overlay style follows light/dark brightness.
### 7.4 Bottom spacing
Use `AppSpacing.screenPadding` or `screenPaddingCompact` so content is not hidden behind the floating dock.
---
## 8. Cards and Containers
## 8.1 `AppCard`
### Anatomy
```text
┌──────────────────────────────────────┐
│                                      │
│  Child content                       │
│                                      │
└──────────────────────────────────────┘
  1 px border · 16 radius · 16 padding
```
### Specifications
| Property | Default |
|---|---|
| Surface | `AppColors.ofSurface(context)` |
| Border | `AppColors.ofBorder(context)`, 1 px |
| Radius | `AppRadius.borderMd`, 16 |
| Padding | `AppSpacing.cardPadding`, 16 |
| Margin | None unless supplied |
| Shadow | None at rest; `AppShadows.subtle` while pressed |
| Tap feedback | Haptic selection and scale to 0.995 |
### Selected state
- Background: `AppColors.primarySoft` or `primarySoftDark`.
- Border: `AppColors.primary`.
- Border width: 1.4.
### Use for
- Grouped settings.
- Form sections.
- Information panels.
- Selectable list items.
- General content containers.
## 8.2 `StatTile`
A compact KPI card.
```text
┌────────────────────────┐
│  Icon                  │
│  128                   │
│  Total invoices        │
└────────────────────────┘
```
- Padding: horizontal 12, vertical 11.
- Radius: 16.
- Surface with 1 px border.
- Icon: 22.
- Value: 17.5, bold, tabular figures.
- Label: 11, secondary color.
- Pressed border uses the supplied accent color at 55% alpha.
- Pressed scale: 0.985.
## 8.3 `SectionGridCard`
Used for dashboard sections and large navigation actions.
```text
┌────────────────────────┐
│                        │
│        Icon 34         │
│                        │
│      Section title     │
│     Optional subtitle  │
│                        │
└────────────────────────┘
```
- Radius: 16.
- Surface background.
- 1 px adaptive border.
- Persistent `AppShadows.subtle`.
- Icon: 34, direct accent color, no colored icon background.
- Title: 13.5, bold, centered.
- Subtitle: 11, muted, centered.
- Optional circular badge: minimum 20, coral, `99+` maximum.
## 8.4 `UnifiedList`
A grouped list with one shared container.
- Surface background.
- Radius: 16.
- 1 px adaptive border.
- Clipped children.
- Dividers: 1 px, 14 indent and end indent.
- Optional header and footer with 14 horizontal padding.
### Use for
- Detail rows.
- Settings groups.
- Invoice summaries.
- Related records.
## 8.5 `TeardropProductCard`
A product-specific card with a larger visual area.
### Specifications
| Property | Value |
|---|---|
| Radius | 20 |
| Padding | 11 horizontal, 10 vertical |
| Border | 1 px adaptive |
| Shadow | `AppShadows.card` |
| Product visual height | 108 |
| Image radius | 12 |
| Placeholder circle | 84 |
| Placeholder icon | 44 |
| Product name | 14, bold |
| Quantity/category | 10.5 |
| Pressed scale | 0.97 |
### Price treatments
- Compact price pill: height 28, Deep Slate background, full radius, white text.
- Price with add button: height 38, Deep Slate pill, gradient circular add button 32.
- Add icon: `Icons.add_rounded`, size 20.
### Badge
- Top-start badge.
- Radius 4.
- Surface-subtle background.
- 0.8 px border.
- Text: 9.5, bold.
## 8.6 Authentication form card
`AuthScaffold` uses a special branded layout:
- Dark header: `AppColors.deepInk`.
- Header bottom radius: 24.
- Header bottom border: primary color, 3 px.
- Logo tile: 52, radius 14, white surface.
- Header title: 21, bold, white.
- Form card: 20 padding, radius 16, 1 px border, `AppShadows.card`.
- Form area horizontal padding: 20.
The header includes a subtle rotated three-bar brand pattern at 16% primary alpha.
---
## 9. Buttons and Actions
## 9.1 `AppButton`
### Base specifications
- Height: 46 by default.
- Radius: 16.
- Horizontal padding: 18; 12 for compact height.
- Label: 13.5.
- Icon: 18.
- Icon-to-label gap: 8.
- Pressed scale: 0.99.
- Loading state replaces the icon with a 17 spinner and disables tapping.
### Variants
| Variant | Background | Foreground | Border | Gradient |
|---|---|---|---|---|
| `primary` | Primary | White | None | Yes when enabled |
| `secondary` | Selected-tile soft surface | Primary or adaptive primary text | Selected-tile border, 1 px | No |
| `outline` | Transparent | Primary text | Adaptive border, 1.1 px | No |
| `ghost` | Transparent | Primary | None | No |
| `danger` | Danger soft surface | Adaptive danger | Danger border, 1 px | No |
### Disabled state
- Background: adaptive subtle surface.
- Foreground: adaptive muted color.
- No gradient or glow.
- No tap callback.
## 9.2 Material button themes
`FilledButton` and `ElevatedButton` use the primary gradient, 46 height, 16 radius, and 13.5 bold text. `OutlinedButton` uses a 1.1 px border and 600-weight text. `TextButton` uses adaptive primary foreground, 8 radius, compact padding, and 600-weight text.
## 9.3 `AppPrimaryFab`
A labeled gradient action.
- Horizontal padding: 16.
- Vertical padding: 12.
- Radius: 16.
- Icon: 20.
- Label: 13.5, bold.
- Gradient and `AppShadows.fabGlow` when enabled.
- Disabled state uses the adaptive subtle surface.
## 9.4 Material FAB theme
- Background: coral.
- Foreground: white.
- Radius: 16.
- Elevation: 2.
- Focus/hover elevation: 3.
- Highlight elevation: 1.
## 9.5 Elevated invoice creation button
Distributor-specific central navigation action:
- Circle: 56.
- Position: 14 above the dock.
- Coral-Orange gradient.
- Deep Slate border: 3 px.
- `AppShadows.fabGlow`.
- Add icon: 30.
- Pressed scale: 0.92.
- Haptic feedback: medium impact.
## 9.6 `BottomActionBar`
A fixed bottom bar for save or confirm actions.
- Surface background.
- Top border: adaptive, 0.9 px.
- Padding: 14 left/right, 10 top, 12 bottom.
- Bottom `SafeArea`.
- Children expand equally.
- Gap between children: 10.
---
## 10. Inputs and Selection Controls
## 10.1 Text input theme
| Property | Value |
|---|---|
| Filled | Yes |
| Fill color | Adaptive surface |
| Radius | 8 |
| Content padding | Horizontal 14, vertical 13 |
| Default border | Adaptive border, 1 px |
| Focused border | Primary, 1.5 px |
| Error border | Danger, 1.1 px |
| Focused error border | Danger, 1.5 px |
| Hint | 13, muted |
| Label | 13, secondary |
| Floating label | 12, semibold, adaptive primary |
| Helper/error | 11.5 |
## 10.2 `AppSearchField`
### Standard
- Text size: 13.5.
- Text weight: 500.
- Horizontal padding: 12.
- Vertical padding: 13.
- Prefix/suffix constraints: 42.
- Prefix icon: 22.
- Default icon: `Icons.search_rounded`.
- Clear icon: `Icons.close_rounded`, 18.
### Compact
- Text size: 12.5.
- Hint size: 12.
- Horizontal padding: 10.
- Vertical padding: 7.
- Prefix/suffix constraints: 34.
- Prefix icon: 17.
- Clear icon: 16.
## 10.3 `AppFilterChip`
- Radius: 8.
- Padding: horizontal 10, vertical 5.
- Icon: 15.
- Selected background: adaptive selected-tile surface.
- Selected border: primary, 1.2 px.
- Unselected border: adaptive, 0.9 px.
- Selected text: adaptive primary, semibold.
- Unselected text: secondary, medium.
- Checkmark hidden.
## 10.4 Switch, checkbox, and radio
### Switch
- Selected track: primary.
- Selected thumb: white.
- Unselected track: adaptive surface-muted.
- Unselected thumb: muted.
- Unselected outline: adaptive border.
### Checkbox
- Selected fill: primary.
- Check mark: white.
- Radius: 4.
- Border: adaptive, 1.2 px.
### Radio
- Selected fill: primary.
- Unselected fill: adaptive border.
---
## 11. Icon System
## 11.1 General rules
1. Prefer Material Icons.
2. Use `_outlined` for inactive navigation and `_rounded` for active navigation.
3. Use a consistent icon family within the same component group.
4. Do not mix filled, outlined, and sharp variants randomly.
5. Use accent colors sparingly.
6. For section grid cards, place the icon directly on the card surface without a colored background box.
7. Use soft icon containers only for dedicated feedback states such as empty and error views.
8. Pair important icons with text labels when meaning is not universally clear.
## 11.2 Icon sizing by context
| Context | Size |
|---|---:|
| Section title accent | 15 |
| App icon tile default | 20.8, derived from 40 × 0.52 |
| Button icon | 18 |
| Search field standard | 22 |
| Search field compact | 17 |
| Filter chip icon | 15 |
| Status chip icon | 11 compact / 13 standard |
| Info row icon | 18 |
| Stat tile icon | 22 |
| Compact stat chip icon | 15 |
| Section grid card icon | 34 |
| App bar icon | 24 to 25 |
| Bottom dock icon | 23 to 25 |
| Product placeholder | 44 |
| Empty state icon | 30 |
| Error state icon | 28 |
| Loading indicator | 26 |
## 11.3 Common icon choices
| Meaning | Inactive | Active or emphasized |
|---|---|---|
| Dashboard | `Icons.dashboard_outlined` | `Icons.dashboard_rounded` |
| Warehouse | `Icons.warehouse_outlined` | `Icons.warehouse_rounded` |
| Invoices | `Icons.receipt_long_outlined` | `Icons.receipt_long_rounded` |
| Fleet | `Icons.local_shipping_outlined` | `Icons.local_shipping_rounded` |
| Stock | `Icons.inventory_2_outlined` | `Icons.inventory_2_rounded` |
| Search | `Icons.search_rounded` | — |
| Add | — | `Icons.add_rounded` |
| Clear | — | `Icons.close_rounded` |
| Retry | — | `Icons.refresh_rounded` |
| Error | — | `Icons.error_outline_rounded` |
| Empty | `Icons.inbox_outlined` | — |
| Product fallback | `Icons.inventory_2_outlined` | `Icons.inventory_2_rounded` |
| Audio product | — | `Icons.headphones_rounded` |
| Charger product | — | `Icons.power_rounded` |
| Cable product | — | `Icons.cable_rounded` |
| Phone case product | — | `Icons.smartphone_rounded` |
## 11.4 `AppIconTile`
- Default tile: 40.
- Radius: 16.
- Transparent at rest.
- Pressed background: accent at 10% alpha.
- Icon color: supplied accent.
- Disabled icon: muted at 55% alpha.
- Optional label: 11, semibold, centered.
- Badge position: top-start, offset -5.
- Pressed scale: 0.96.
---
## 12. Badges, Chips, and Status
## 12.1 `AppBadge`
- Minimum size: 18.
- Horizontal padding: 5.
- Vertical padding: 1.5.
- Radius: 6.
- Default color: danger.
- Border: surface color, 1.5 px.
- Text: 10, bold, white, tabular figures.
- Maximum display: `99+`.
## 12.2 `StatusChip`
A compact semantic status label.
```text
[ icon  Label ]
  soft fill · 4 radius · subtle border
```
- Standard padding: horizontal 8.5, vertical 4.
- Compact padding: horizontal 6.5, vertical 2.5.
- Radius: 4.
- Background: supplied color at 9% alpha.
- Border: supplied color at 22% alpha, 0.9 px.
- Standard text: 11.5, semibold.
- Compact text: 10.5, semibold.
- Icon: 13 standard / 11 compact.
- Not a full pill; corners remain limited.
## 12.3 `CompactStatChip`
A compact stock/list metric.
- Radius: 10.
- Padding: horizontal 7, vertical 5.5.
- Icon: 15.
- Value: 12.5, weight 800, tabular figures.
- Label: 9.5, semibold.
- Active fill: accent at 12% alpha.
- Active border: accent, 1.4 px.
- Active shadow: accent at 15% alpha, blur 4, offset `(0, 1)`.
## 12.4 Material chip theme
Radius 8, padding 10 by 6, label 12 semibold, adaptive surface and border, and adaptive primary-soft selected surface.
---
## 13. Navigation
## 13.1 Floating dock
`AppFloatingDock` is the shared navigation container.
| Property | Value |
|---|---|
| Height | 72 |
| Outer margin | 12 horizontal |
| Top margin | 8 |
| Bottom margin | 10 |
| Background | `AppColors.charcoal`, `#1E293B` |
| Radius | 24 |
| Border | `AppColors.darkSlate`, 1 px |
| Shadow | `AppShadows.floatingBar` |
| Safe area | Bottom |
## 13.2 Admin bottom bar
- Four equal-width items.
- Icon: 23.
- Label: 10 unselected / 10.5 selected.
- Selected item: horizontal Coral-Orange gradient, radius 16, `fabGlow`.
- Selected icon/text: white.
- Unselected icon/text: `white70`.
- Item padding: horizontal 7, vertical 7.
- Optional unread dot: 8, coral light.
### Default admin destinations
1. Dashboard
2. Central stock
3. Invoices
4. Fleet
## 13.3 Distributor bottom bar
- Two side destinations with a central elevated create action.
- Side labels: 10.5, bold.
- Unselected icons/text: `white70`.
- Selected icons/text: white.
- Center space reserved for the 56 elevated invoice button.
### Default distributor destinations
- Invoices
- Stock
- Create invoice
## 13.4 Dropdown menu / drawer-style panel
The current shell uses a dropdown-style side menu.
- Width: 295.
- Maximum height: 80% of screen.
- Radius: 24.
- Background: `#1E293B`.
- Border: `#334155`, 1 px.
- Soft dark shadows.
- Opens below the app bar from the start side.
- Barrier: scrim at 35% alpha.
- Transition: 220 ms slide and fade with `easeOutCubic`.
### Menu item
- Icon: 16.
- Text: 11.5.
- Radius: 8.
- Selected background: `activePillGradient`.
- Selected content: white.
- Unselected content: white at 88%, icon `onDarkMuted`.
- Optional leading dot: 4.
- Optional badge: full-radius soft surface.
## 13.5 Material navigation bar theme
Charcoal background, 70 height, coral 16-radius indicator, labels always shown, 25 active icon, white active content, and `white70` inactive content.
---
## 14. Feedback and Empty States
## 14.1 `EmptyState`
```text
        ┌──────────────┐
        │     Icon     │
        └──────────────┘
          Message text
        Optional action
```
- Outer padding: horizontal 28, vertical 36.
- Icon container: 68.
- Radius: 20.
- Surface: adaptive selected-tile soft.
- Border: adaptive selected-tile border.
- Icon: 30, primary.
- Message: 13.5, secondary, line height 1.6.
- Default icon: `Icons.inbox_outlined`.
## 14.2 `LoadingView`
- Spinner: 26.
- Stroke width: 2.2.
- Optional message: 12.5, secondary.
- Message gap: 14.
## 14.3 `ErrorView`
- Outer padding: horizontal 28, vertical 36.
- Icon container: 62.
- Radius: 20.
- Danger soft background and border.
- Icon: 28, `Icons.error_outline_rounded`.
- Message: 13.5, primary text, line height 1.6.
- Retry action: `AppButton`, secondary variant, height 36.
## 14.4 Snack bar
- Floating behavior.
- Background: charcoal.
- Content: white, 13, line height 1.45.
- Action: primary light.
- Radius: 16.
- Elevation: 4.
## 14.5 Dialog
- Adaptive surface.
- No surface tint.
- Radius: 24.
- Border: adaptive, 0.9 px.
- Title: 17, bold.
- Content: 13.5, secondary, line height 1.55.
- Elevation: 10.
## 14.6 Bottom sheet
- Adaptive surface.
- Top radius: 24.
- Drag handle shown.
- Handle size: 36 × 4.
- No elevation.
## 14.7 Popup menu
- Adaptive surface.
- Radius: 16.
- Border: adaptive, 0.9 px.
- Elevation: 8.
- Text: 13.5, medium.
## 14.8 Tooltip
- Background: charcoal.
- Radius: 4.
- Text: white, 11.5.
- Wait duration: 500 ms.
## 14.9 Other Material theme details
- Material `Card`: adaptive surface, 16 radius, 1 px border, zero margin/elevation, anti-aliased clipping.
- `Divider`: adaptive color, 1 thickness, 1 spacing.
- `ListTile`: 14 semibold title, 12 subtitle, secondary icon, padding 14 by 2.
- Progress indicators: primary foreground with adaptive border-colored tracks.
- Scrollbar: 4 thickness, full radius, adaptive border-colored thumb.
- Segmented buttons: 8 radius, adaptive selected soft surface, 12.5 semibold text.
- Tab bar: primary indicator, adaptive primary/muted labels, 13.5 text.
- Text selection: primary cursor, 25% primary selection, primary handle.
- Page transitions: Zoom on Android and Cupertino on iOS.
- Visual density: horizontal and vertical -0.5; splash factory: `InkSparkle`.
---
## 15. Images and Branding
## 15.1 `BrandLogo`
- Default size: 56.
- Asset: `assets/images/logo.png`.
- Fit: contain.
- Optional tint color.
- Fallback: three rounded vertical bars rotated approximately -28.6 degrees.
- Fallback uses 55%, 78%, and 100% of the supplied color.
## 15.2 `AppProductThumbnail`
Supports:
- HTTP/HTTPS images with memory and disk caching.
- Base64 `data:image/...` images.
- Empty, invalid, or failed images through a styled placeholder.
### Specifications
| Property | Default |
|---|---|
| Size | 40 |
| Radius | 8 |
| Fit | Cover |
| Accent | Primary |
| Placeholder icon | `Icons.inventory_2_outlined` |
| Placeholder icon size | 50% of thumbnail size |
| Placeholder border | Accent at 25%, 0.8 px |
## 15.3 Full-screen product image
- Barrier: scrim at 85% alpha.
- Close icon: 28, white.
- Title: 16, bold, white.
- Metadata: 12, `white70`.
- Interactive zoom range: 0.8 to 4.5.
- Image fit: contain.
- Missing image placeholder uses a 24-radius translucent white surface.
---
## 16. Component Inventory
The shared library includes cards, buttons, search fields, icon tiles, badges, gauges, lists, info rows, status/filter chips, section titles, empty/loading/error states, KPI tiles, compact stats, section cards, bottom action bars, branding, product media, authentication layout, and app shell navigation.
---
## 17. Usage Examples
### Theme and RTL
```dart
MaterialApp(
  theme: AppTheme.light,
  darkTheme: AppTheme.dark,
  themeMode: themeMode,
  builder: (context, child) => Directionality(
    textDirection: TextDirection.rtl,
    child: child!,
  ),
)
```
### Card with primary action
```dart
AppCard(
  isSelected: true,
  onTap: () {},
  child: AppButton(
    label: 'Save',
    icon: Icons.check_rounded,
    onPressed: () {},
  ),
)
```
### Status and numeric content
```dart
StatusChip(
  label: 'Paid',
  color: AppColors.success,
  icon: Icons.check_circle_outline_rounded,
)

Text(
  '1,250.00',
  style: const TextStyle(
    fontFeatures: AppTypography.tabularFigures,
  ),
)
```
---
## 18. Do and Don't
## Do
- Use `AppColors.ofSurface(context)` and other adaptive helpers.
- Use `AppRadius.borderMd` for standard cards and buttons.
- Keep normal cards flat with a 1 px border.
- Use the Coral-Orange gradient for the most important action on a screen.
- Use outlined navigation icons when inactive and rounded icons when active.
- Keep section grid icons directly on the card surface.
- Use `AppSpacing.screenPadding` to avoid the floating dock.
- Use `AppTypography.tabularFigures` for numeric data.
- Support RTL and dark mode in every new component.
## Don't
- Do not write `Colors.white`, `Colors.black`, or inline hex values in UI files.
- Do not create one-off card radii such as 13, 17, or 22 without a design reason.
- Do not add heavy shadows to every card.
- Do not use full-pill shapes for every chip; status chips intentionally use 4-radius corners.
- Do not use saturated accent colors for large background areas.
- Do not mix icon styles inside the same navigation group.
- Do not communicate invoice or payment status using color alone.
- Do not place content underneath the floating navigation dock.
- Do not copy business logic when transferring only the design layer.
---
## 19. Design Transfer Checklist
- [ ] Copy `app_colors.dart`, `app_tokens.dart`, and `app_theme.dart`.
- [ ] Copy IBM Plex Sans Arabic fonts and declare assets in `pubspec.yaml`.
- [ ] Configure light/dark themes, theme mode, RTL, and localization.
- [ ] Copy `app_widgets.dart`; satisfy or remove its product-card export.
- [ ] Copy product media, logo, authentication layout, and shell navigation only when needed.
- [ ] Replace Supabase, Riverpod, routing, and business-model dependencies with target-project APIs.
- [ ] Test light mode, dark mode, RTL, long labels, large text, and bottom-safe spacing.
- [ ] Confirm that no UI file contains hardcoded color literals.
---
## Final Design Formula
Surface + restrained border + compact spacing + clear typography + selective Coral-Orange accent + adaptive dark-mode colors + consistent Material icons = the Jumlani visual identity.
