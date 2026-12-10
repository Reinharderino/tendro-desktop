// (Caption y no Label: mismo choque con QtQuick.Controls que Fader.)
// Rótulo de sección del dashboard: mayúscula espaciada, color text_muted.
import QtQuick

Text {
    font.family: Tokens.fontFamily
    font.pixelSize: 12
    font.weight: Font.DemiBold
    font.capitalization: Font.AllUppercase
    font.letterSpacing: 2
    color: Tokens.textMuted
}
