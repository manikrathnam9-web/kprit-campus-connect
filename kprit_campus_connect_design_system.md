---
name: "KPRIT Campus Connect"
description: "A clean, authoritative university mobile design system pairing deep navy, royal blue, and vibrant orange accents for KPRIT students, faculty, and coordinators."
---

## Overview

KPRIT Campus Connect is built for clarity, speed, and institutional trust across a busy college campus. The interface replaces fragmented WhatsApp groups and physical notice boards with a single calm, structured mobile experience. Its visual language follows a **Corporate / Modern** mobile aesthetic: crisp off-white surfaces, high-contrast deep navy headers and primary actions, royal blue for interactive navigation and informational states, and energetic orange reserved for urgent alerts, deadlines, and key calls to action.

Designed for thousands of KPRIT students, faculty members, and student event coordinators, the system prioritizes scannability, minimal cognitive load, and instant recognition of event categories, priority levels, and academic schedules.

## Colors

The palette anchors on **Deep Navy Blue** (`#0F2647` / `#00112B`) for authority and primary structure, **Royal Blue** (`#1D4ED8`) for active navigation and secondary actions, and **Orange** (`#C45600` / `#F97316`) for high-visibility accents, registration CTAs, and urgent priority markers. Surfaces use cool off-white (`#F7F9FB`) with pure white (`#FFFFFF`) elevated cards.

- **Primary (Deep Navy Blue):** Brand headers, primary buttons, and active structural anchors.
- **Secondary (Royal Blue):** Active bottom-nav states, filter selections, and informational links.
- **Accent (Campus Orange):** Registration actions, urgent badges, unread indicators, and calendar highlights.
- **Semantic Status:** Success green, warning amber, and error crimson are reserved strictly for status feedback (registered, pending, urgent/error).

```yaml
colors:
  accent: "#B84D00"
  on-accent: "#FFFFFF"
  accent-container: "#FFEDE6"
  on-accent-container: "#552100"
  accent-bright: "#F97316"
  success: "#15803D"
  on-success: "#FFFFFF"
  success-container: "#DCFCE7"
  on-success-container: "#14532D"
  warning: "#B45309"
  on-warning: "#FFFFFF"
  warning-container: "#FEF3C7"
  on-warning-container: "#78350F"
  light:
    primary: "#0F2647"
    on-primary: "#FFFFFF"
    primary-container: "#D6E3FF"
    on-primary-container: "#021B3C"
    secondary: "#1D4ED8"
    on-secondary: "#FFFFFF"
    secondary-container: "#DCE1FF"
    on-secondary-container: "#001551"
    tertiary: "#B84D00"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#FFDBCA"
    on-tertiary-container: "#341100"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#410002"
    background: "#F7F9FB"
    on-background: "#191C1E"
    surface: "#F7F9FB"
    surface-dim: "#D8DADC"
    surface-bright: "#F7F9FB"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F2F4F6"
    surface-container: "#ECEEF0"
    surface-container-high: "#E6E8EA"
    surface-container-highest: "#E0E3E5"
    on-surface: "#191C1E"
    surface-variant: "#E1E2EB"
    on-surface-variant: "#44474E"
    outline: "#70727A"
    outline-variant: "#C4C6CF"
    inverse-surface: "#2D3133"
    inverse-on-surface: "#EFF1F3"
    inverse-primary: "#B2C7F1"
    shadow: "#000000"
    scrim: "#000000"
  dark:
    primary: "#B2C7F1"
    on-primary: "#1B3052"
    primary-container: "#0F2647"
    on-primary-container: "#D6E3FF"
    secondary: "#B7C4FF"
    on-secondary: "#002682"
    secondary-container: "#0039B5"
    on-secondary-container: "#DCE1FF"
    tertiary: "#FFB690"
    on-tertiary: "#552100"
    tertiary-container: "#783200"
    on-tertiary-container: "#FFDBCA"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#101415"
    on-background: "#E0E3E5"
    surface: "#101415"
    surface-dim: "#101415"
    surface-bright: "#363A3B"
    surface-container-lowest: "#0B0F10"
    surface-container-low: "#191C1E"
    surface-container: "#1D2022"
    surface-container-high: "#272A2C"
    surface-container-highest: "#323537"
    on-surface: "#E0E3E5"
    surface-variant: "#44474E"
    on-surface-variant: "#C4C6CF"
    outline: "#8E9099"
    outline-variant: "#44474E"
    inverse-surface: "#E0E3E5"
    inverse-on-surface: "#2D3133"
    inverse-primary: "#4A5F83"
    shadow: "#000000"
    scrim: "#000000"
```

## Typography

A dual-font pairing balances campus warmth with mobile legibility. **Poppins** is used for headlines, screen titles, and section headers to give KPRIT Campus Connect an approachable, modern identity. **Inter** handles all body copy, metadata, form inputs, and navigation labels with crisp tabular numerals for dates, times, and student IDs. **Spline Sans Mono** is used sparingly for student roll numbers and event pass codes.

```yaml
typography:
  display-lg:
    fontFamily: "Poppins"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Poppins"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Poppins"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Poppins"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.15px
  headline-sm:
    fontFamily: "Poppins"
    fontSize: 17px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  title-md:
    fontFamily: "Poppins"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 17px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.25px
  mono-sm:
    fontFamily: "Spline Sans Mono"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.2px
```

## Layout & Spacing

Mobile-first single-column **Fluid Grid** inside a 390px mobile viewport, built on a strict 4px/8px spacing rhythm. Horizontal page margins are 16px (`page-margin`), card internal padding is 16px (`gutter-md`), and vertical section gaps are 20px–24px (`gutter-lg`). A persistent 5-tab bottom navigation bar (`64px` height plus safe area) anchors the main destinations, requiring matching bottom scroll clearance (`88px`) on main content containers.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 24px
  page-margin: 16px
```

## Elevation & Depth

Cards and interactive surfaces rely on **tonal layering** (`surface` `#F7F9FB` canvas with `surface-container-lowest` `#FFFFFF` cards) paired with **subtle ambient shadows** (`0 2px 10px rgba(15, 38, 71, 0.06)`) and crisp `1px` `outline-variant` borders only where separation is needed (inputs, unselected chips). Floating bottom navigation bars and sticky headers use a clean white surface with a subtle top/bottom hairline (`outline-variant`) and soft elevation.

## Shapes

Generous, friendly corner radii unify the campus experience: `16px` (`lg`) for event and announcement cards, `12px` (`md`) for buttons, input fields, and quick-action tiles, and `9999px` (`full`) for category filter chips, priority pills, and avatars.

```yaml
rounded:
  sm: 6px
  DEFAULT: 10px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Interactions feel crisp, immediate, and purposeful. Tap states and filter chip selections respond in `120ms`, while bottom sheets, confirmation dialogs, and tab transitions settle smoothly in `220ms` with decelerating easing. Respect `prefers-reduced-motion` and animate only `transform`, `opacity`, and color.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone of voice:** Clear, encouraging, and campus-smart—never bureaucratic or overly casual.
- **Capitalisation:** Sentence case for headings, body copy, and list items; concise Title Case or short verb phrases for primary buttons (`Register Now`, `Save Event`, `View Schedule`).
- **Terminology:** Use consistent KPRIT terms: *Events*, *Announcements*, *Calendar*, *Notifications*, *Profile*, *Technical*, *Cultural*, *Sports*, *Workshops*, *Hackathons*, *Placement*, *Exam Updates*.
- **Priority labels:** *Urgent* (crimson/orange), *Important* (royal blue), *General* (neutral slate).
- **Dates & times:** `DD MMM YYYY` (e.g., `18 Dec 2026`) and `12-hour` time (`10:00 AM`).
- **Empty & error states:** Always state what is missing and offer one clear recovery action (e.g., "No events match this filter" + "Reset Filters").

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
