// Immutable palettes. Qt re-evaluates each colour binding when the root switches palette.
.pragma library

var day = {
    "surface": "#F3F5FA",
    "card": "#FFFFFF",
    "dialog": "#FCFDFF",
    "raised": "#E5E9F1",
    "line": "#DFE4ED",
    "text": "#121C30",
    "text2": "#4C5A70",
    "text3": "#677489",
    "scrim": "#65131F39",
    "primary": "#0667DC",
    "onPrimary": "#FFFFFF",
    "tonal": "#EAF2FF",
    "onTonal": "#0663D0",
    "good": "#138649",
    "onGood": "#FFFFFF",
    "danger": "#C02D32",
    "onDanger": "#FFFFFF",
    "red": "#FDECEF",
    "onRed": "#C82032",
    "errorCard": "#FFECEE",
    "onErrorCard": "#A61C2A",
    "warnCard": "#FFF2D9",
    "onWarnCard": "#885007",
    "infoCard": "#EBF3FF",
    "onInfoCard": "#193D70",
    "disabled": "#EEF1F6",
    "selection": "#FFFFFF",
    "switchTrack": "#CBD1DB"
}

var night = {
    "surface": "#0B101B",
    "card": "#171F2D",
    "dialog": "#1B2434",
    "raised": "#1B2536",
    "line": "#303C50",
    "text": "#F1F5FC",
    "text2": "#BCC8DA",
    "text3": "#99A9C0",
    "scrim": "#97010309",
    "primary": "#65B2FF",
    "onPrimary": "#031C37",
    "tonal": "#1D3654",
    "onTonal": "#82C2FF",
    "good": "#55D692",
    "onGood": "#072718",
    "danger": "#FF8589",
    "onDanger": "#390E12",
    "red": "#43242F",
    "onRed": "#FF9099",
    "errorCard": "#3C212A",
    "onErrorCard": "#FFADB1",
    "warnCard": "#392D1B",
    "onWarnCard": "#FFD38B",
    "infoCard": "#172D49",
    "onInfoCard": "#C9E2FF",
    "disabled": "#222E40",
    "selection": "#35445E",
    "switchTrack": "#4F6079"
}

var tones = [
    ["#50C8FC", "#0966E8"], ["#42D7BA", "#08887F"], ["#FFB458", "#EF612F"],
    ["#A798FF", "#6149D9"], ["#67B4FF", "#3356C8"], ["#FF8B99", "#DA3359"]
]
function tone(id) { return tones[(parseInt(id, 16) || 0) % tones.length] }
