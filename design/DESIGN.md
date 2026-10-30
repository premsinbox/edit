# Bulk Image design tokens

The user’s original green/teal theme is retained. The October 26 pass simplifies surfaces, borders, spacing and secondary actions across all workflow screens.

| Token | Light | Dark |
| --- | --- | --- |
| Primary action | #25D366 | #25D366 |
| Structural teal | #008069 | #00A884 |
| Primary surface | #FFFFFF | #172329 |
| Background | #FFFFFF | #111B21 |
| Text | #111B21 | #E9EDEF |
| Secondary text | #667781 | #A8B6BC |
| Input/pill surface | #F5F7F6 | #1B282E |
| Border | #DFE7E2 | #34454D |
| Error | #BA1A1A | #FFB4AB |

Inter is bundled locally. Use 12px corners for buttons, cards, fields and sheets, with 8px thumbnail/pill corners. Filled green buttons identify the primary step action; outlined/text buttons identify secondary actions. Cards have no elevation and use a subtle border. The circular add button has no decorative shadow. Selection pills use a subtle teal fill/border and no tick.

The dashboard alone keeps a 48px teal AppBar. Workflow pages use an in-content five-step progress header. Compact layouts scroll so controls remain reachable. Bottom sheets account for the keyboard once. Text/icons remain Flutter/vector rendering at device resolution. Muted foregrounds adapt to dark mode.

Export completion shows a compact success/attention state, Save and Share side by side, then a wrap of compatible installed Android app shortcuts with native icons. The system Share button remains available. Progress and failure states are scrollable; no output path is displayed.

Every canvas layer retains the existing purple selection border with eight white-centered circular handles, shadow halos, actions above and rotation below. Controls use viewport coordinates independently of canvas zoom. Locked elements show copy/unlock/more while hiding delete and resize. The editor toolbar uses the existing 250ms slide/fade transition.
