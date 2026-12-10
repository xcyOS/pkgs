// RowControl -- one typed row of a settings page (protocol v1 `rows`):
// a choice as buttons, a toggle, a slider, a text field with Apply, or a
// button. `apply(value)` asks the page to run `xcy shell set PAGE ROW
// VALUE`; xcy checks the value against the row before anything runs.
import QtQuick
import qs.services
import qs.widgets

Row {
    id: ctl

    // {id, kind, label, options, min, max, step, …}
    required property var row
    property var value: null
    // [{id, label}] for a choice
    property var options: []

    signal apply(var value)

    spacing: Theme.gap

    Txt {
        width: 220
        height: 30
        text: ctl.row.label
    }

    // a long choice (time zones): type the id; xcy checks it
    readonly property bool longChoice: ctl.row.kind === "choice" && ctl.options.length > 12

    // choice: one button per option, the current one lit
    Flow {
        visible: ctl.row.kind === "choice" && !ctl.longChoice
        width: 480
        spacing: 4

        Repeater {
            model: ctl.row.kind === "choice" && !ctl.longChoice ? ctl.options : []

            Btn {
                required property var modelData

                label: modelData.label
                primary: ctl.value === modelData.id
                onClicked: ctl.apply(modelData.id)
            }
        }
    }

    Btn {
        visible: ctl.row.kind === "toggle"
        primary: ctl.value === "on"
        label: ctl.value === "on" ? "On" : "Off"
        onClicked: ctl.apply(ctl.value === "on" ? "off" : "on")
    }

    Row {
        visible: ctl.row.kind === "slider"
        spacing: Theme.gap

        Slider {
            id: slider

            width: 280
            from: ctl.row.min ?? 0
            to: ctl.row.max ?? 100
            step: ctl.row.step ?? 1
            value: Number(ctl.value ?? ctl.row.min ?? 0)
            onMoved: v => ctl.apply(String(v))
        }
        Txt {
            height: 30
            text: String(Math.round(slider.value))
        }
    }

    Row {
        visible: ctl.row.kind === "text" || ctl.longChoice
        spacing: Theme.gap

        Field {
            id: field

            width: 220
            text: ctl.value ?? ""
            onAccepted: ctl.apply(field.text)
        }
        Btn {
            label: "Apply"
            onClicked: ctl.apply(field.text)
        }
    }

    Btn {
        visible: ctl.row.kind === "button"
        label: ctl.row.label
        onClicked: ctl.apply(null)
    }
}
