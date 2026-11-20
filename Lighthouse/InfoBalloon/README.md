# Lighthouse.InfoBalloon

Popover for longer help text than a hover tooltip, typically shown from an info control.

- Opens and closes via `open()` / `close()` / `toggle()`.
- Closes on Escape or a press outside the anchor item.
- Places itself above the anchor when possible, otherwise below.
- Theme-agnostic colors and spacing via properties.

## Usage

```qml
import Lighthouse.InfoBalloon 1.0

ImageButton {
    id: infoButton
    onClicked: infoBalloon.toggle()
}

InfoBalloon {
    id: infoBalloon
    anchor: infoButton
    text: "Desktop keyring: …\n\nplaintext: …"
    backgroundColor: "#2c2e33"
    borderColor: "#555555"
    textColor: "#fcfcfc"
}
```

## API Reference

### Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `anchor` | `Item` | `null` | Item the balloon points at and uses for outside-press dismissal. |
| `text` | `string` | `""` | Body text (supports newlines; word-wrapped). |
| `maximumWidth` | `real` | `320` | Max width of the text area before wrapping. |
| `arrowSize` | `real` | `8` | Pointer triangle height. |
| `backgroundColor` | `color` | `#2c2e33` | Bubble and arrow fill. |
| `borderColor` | `color` | `#555555` | Bubble border and arrow outline. |
| `textColor` | `color` | `#fcfcfc` | Body text color. |
| `contentPadding` | `real` | `12` | Padding inside the bubble. |
| `edgeMargin` | `real` | `8` | Minimum gap from window edges when clamping. |
| `placementGap` | `real` | `4` | Gap between anchor and balloon. |
| `fontPointSize` | `int` | `10` | Body text point size. |

### Functions

#### `open()` / `close()`

Show or hide the balloon.

#### `toggle()`

Close if visible, otherwise open.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE) in this directory.
